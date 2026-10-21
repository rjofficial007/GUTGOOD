part of 'history_firestore_service.dart';

/// Firestore-backed history persistence implementation.

class HistoryFirestoreServiceImpl implements HistoryFirestoreService {
  HistoryFirestoreServiceImpl({
    required FirebaseAuth auth,
    required FirebaseFirestore db,
    required FoodImageService foodImages,
    GutScoreFirestoreService? gutScoreService,
  }) : _auth = auth,
       _db = db,
       _foodImages = foodImages,
       _injectedGutScoreService = gutScoreService;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FoodImageService _foodImages;
  final GutScoreFirestoreService? _injectedGutScoreService;
  GutScoreFirestoreService? _legacyGutScoreService;
  Future<void> _scoreRefresh = Future<void>.value();

  // Keep the old constructor contract usable for compatibility callers while
  // allowing the composition root to inject the existing abstraction.
  GutScoreFirestoreService get _gutScoreService =>
      _injectedGutScoreService ??
      (_legacyGutScoreService ??= GutScoreFirestoreServiceImpl(
        auth: _auth,
        db: _db,
      ));

  String? get _uid => _auth.currentUser?.uid;
  DocumentReference? get _userDoc {
    final uid = _uid;
    if (uid == null) return null;
    return _db.collection('user_profiles').doc(uid);
  }

  @override
  Future<void> saveToScanHistory(
    ScanResult scanData, {
    String? userImageUrl,
    String? scanId,
  }) async {
    await trySaveToScanHistory(
      scanData,
      userImageUrl: userImageUrl,
      scanId: scanId,
    );
  }

  @override
  Future<bool> trySaveToScanHistory(
    ScanResult scanData, {
    String? userImageUrl,
    String? scanId,
  }) async {
    try {
      final doc = _userDoc;
      final uid = _uid;
      if (doc == null || uid == null) return false;

      final finalScanId = scanId ?? scanData.scanId ?? const Uuid().v4();

      // P2-6: no isSaved lookup on the save path. Saved state lives in the
      // `saved_foods` collection now; the per-doc flag below is just the
      // in-memory value (a legacy vestige that the lazy migration reads).

      var bestImageUrl = userImageUrl;
      if (bestImageUrl == null || bestImageUrl.isEmpty) {
        bestImageUrl = scanData.userImageUrl;
      }
      if (bestImageUrl != null && bestImageUrl.isEmpty) bestImageUrl = null;

      AppLogger.firestore(
        'Saving scan history for ${scanData.productName}. Image URL present: ${bestImageUrl != null}',
      );

      // P0-2: persist via toPersistenceMap (rawData blob stripped, hash kept).
      final data = {
        ...scanData.toPersistenceMap(),
        'scanId': finalScanId,
        'userId': uid,
        'userImageUrl': bestImageUrl,
      };

      final scanRef = doc.collection('scan_history').doc(finalScanId);
      if (!scanData.scoreAvailable) {
        final existing = await scanRef.get();
        final existingData = existing.data();
        if (existingData != null) {
          final existingScan = ScanResult.fromMap(existingData);
          final hasPreviouslyValidScore =
              existingScan.scoreAvailable &&
              (existingData['scoreAvailable'] == true ||
                  existingScan.score > 0);
          if (hasPreviouslyValidScore) {
            // A failed re-analysis must not erase a score that was already
            // calculated. Explicitly persisted zeroes remain valid; a legacy
            // unmarked zero is treated as the old missing-value fallback.
            data['score'] = existingScan.score;
            data['scoreAvailable'] = true;
            if (existingData['impact'] != null) {
              data['impact'] = existingData['impact'];
            }
            if (existingData['impactType'] != null) {
              data['impactType'] = existingData['impactType'];
            }
          }
        }
      }

      await scanRef.set(data, SetOptions(merge: true));
      AppLogger.firestore('Saved scan history doc: $finalScanId');
      await refreshGutScore();
      // §E: link the user photo to this scan doc (no-op for OFF catalog
      // images and legacy timestamp uploads, which carry no hash).
      final hash = bestImageUrl == null
          ? null
          : imageHashFromFoodUrl(bestImageUrl);
      if (hash != null) {
        await _foodImages.addLink(
          hash: hash,
          kind: FoodImageLinks.kindScan,
          id: finalScanId,
        );
      }

      return true;
    } catch (e) {
      AppLogger.firestore('Critical error saving to scan history', error: e);
      return false;
    }
  }

  @override
  Future<void> refreshGutScore() {
    final uid = _uid;
    // ponytail: serialize refreshes within this service instance; timestamp
    // checks in saveGutScore guard writes from other instances/devices.
    return _scoreRefresh = _scoreRefresh
        .then((_) async {
          if (uid == null || uid != _uid) return;
          final userDoc = _db.collection('user_profiles').doc(uid);
          final now = DateTime.now();
          final since = DateTimeUtils.toTimestamp(
            GutScoreCalculatorService.startOfLocalWeek(now),
          );
          // Read directly so a failed query cannot masquerade as an empty week
          // and erase a valid score. Both queries fail before any score write.
          // ponytail: reread this week's logs per refresh; use daily aggregates
          // if high journal volumes make these bounded reads too costly.
          final snapshots = await Future.wait([
            userDoc
                .collection('scan_history')
                .where('createdAt', isGreaterThanOrEqualTo: since)
                .get(),
            userDoc
                .collection('journal_logs')
                .where('createdAt', isGreaterThanOrEqualTo: since)
                .get(),
          ]);
          if (uid != _uid) return;
          var scans = snapshots[0].docs
              .map((doc) => ScanResult.fromMap({...doc.data(), 'id': doc.id}))
              .toList();
          final journal = snapshots[1].docs;
          final meals = journal
              .where((doc) => doc.data()['type'] == 'meal')
              .map((doc) => MealLog.fromMap({...doc.data(), 'id': doc.id}))
              .toList();
          final symptoms = journal
              .where((doc) => doc.data()['type'] == 'symptom')
              .map((doc) => SymptomLog.fromMap({...doc.data(), 'id': doc.id}))
              .toList();
          // A product may have been scanned in an earlier week, then eaten
          // now. Resolve its source rating through the confirmed meal link.
          final missingIds = meals
              .where(
                (meal) =>
                    meal.consumptionConfirmed == true &&
                    !meal.eventTime.isBefore(
                      GutScoreCalculatorService.startOfLocalWeek(now),
                    ),
              )
              .map((meal) => meal.scanId)
              .whereType<String>()
              .where(
                (id) =>
                    id.isNotEmpty && !scans.any((scan) => scan.scanId == id),
              )
              .toSet();
          final missingSources = await Future.wait(
            missingIds.map(
              (id) => userDoc.collection('scan_history').doc(id).get(),
            ),
          );
          if (uid != _uid) return;
          scans = [
            ...scans,
            for (final source in missingSources)
              if (source.exists)
                ScanResult.fromMap({...source.data()!, 'id': source.id}),
          ];
          final record = const GutScoreCalculatorService()
              .calculateWeeklyRecord(
                uid: uid,
                scans: scans,
                meals: meals,
                symptoms: symptoms,
                asOf: now,
              );
          await _gutScoreService.saveGutScore(record);
        })
        .catchError((Object error) {
          AppLogger.firestore(
            'Error refreshing gut score; keeping the previous score',
            error: error,
          );
        });
  }

  @override
  Future<ScanResult?> getScanById(
    String scanId, {
    bool throwOnError = false,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null) return null;

      final snap = await doc.collection('scan_history').doc(scanId).get();
      if (!snap.exists) return null;

      return ScanResult.fromMap({...snap.data()!, 'id': snap.id});
    } catch (e) {
      AppLogger.firestore('Error getting scan by ID: $scanId', error: e);
      if (throwOnError) rethrow;
      return null;
    }
  }

  @override
  Future<bool> appendScanSwaps({
    required String scanId,
    required List<ProductSwap> swaps,
  }) async {
    final userDoc = _userDoc;
    if (userDoc == null || scanId.trim().isEmpty || swaps.isEmpty) return false;

    try {
      final scanRef = userDoc.collection('scan_history').doc(scanId);
      return await _db.runTransaction<bool>((transaction) async {
        final snapshot = await transaction.get(scanRef);
        final data = snapshot.data();
        if (!snapshot.exists || data == null) return false;

        final scan = ScanResult.fromMap({...data, 'scanId': scanId});
        final existing = scan.effectiveFoodSwap;
        final alternatives = [...?existing?.alternatives];
        final names = alternatives
            .map((item) => item.name.trim().toLowerCase())
            .where((name) => name.isNotEmpty)
            .toSet();
        final barcodes = alternatives
            .map((item) => item.barcode?.trim())
            .whereType<String>()
            .where((barcode) => barcode.isNotEmpty)
            .toSet();

        for (final swap in swaps) {
          final alternative = swap.toAlternative();
          final name = alternative.name.trim().toLowerCase();
          final barcode = alternative.barcode?.trim();
          if (name.isEmpty ||
              names.contains(name) ||
              (barcode?.isNotEmpty == true && barcodes.contains(barcode))) {
            continue;
          }
          alternatives.add(alternative);
          names.add(name);
          if (barcode?.isNotEmpty == true) barcodes.add(barcode!);
        }

        final updated = FoodSwap(
          id: existing?.id.isNotEmpty == true ? existing!.id : scanId,
          source:
              existing?.source ??
              SwapSource(
                foodId: scan.barcode ?? scanId,
                name: scan.productName,
                imageUrl: scan.imageUrl ?? scan.userImageUrl,
              ),
          alternatives: alternatives,
        );
        transaction.update(scanRef, {
          'foodSwap': updated.toMap(),
          'swaps': alternatives
              .map(
                (alternative) =>
                    ProductSwap.fromMap(alternative.toMap()).toMap(),
              )
              .toList(),
        });
        return true;
      });
    } catch (e) {
      AppLogger.firestore(
        'Error appending swaps to scan history: $scanId',
        error: e,
      );
      return false;
    }
  }

  @override
  Future<bool> patchScanUserImageUrl({
    required String scanId,
    required String imageUrl,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null || imageUrl.trim().isEmpty) return false;
      await doc.collection('scan_history').doc(scanId).update({
        'userImageUrl': imageUrl,
      });
      final hash = imageHashFromFoodUrl(imageUrl);
      if (hash != null) {
        await _foodImages.addLink(
          hash: hash,
          kind: FoodImageLinks.kindScan,
          id: scanId,
        );
      }
      return true;
    } catch (e) {
      AppLogger.firestore('Error patching scan photo: $scanId', error: e);
      return false;
    }
  }

  @override
  Future<ScanResult?> getLatestScanByBarcode(String barcode) async {
    try {
      final doc = _userDoc;
      if (doc == null) return null;

      final snap = await doc
          .collection('scan_history')
          .where('barcode', isEqualTo: barcode)
          .orderBy('createdAt', descending: true)
          .limit(1)
          .get();
      if (snap.docs.isEmpty) return null;
      return ScanResult.fromMap({
        ...snap.docs.first.data(),
        'id': snap.docs.first.id,
      });
    } catch (e) {
      AppLogger.firestore('Error getting latest scan for barcode', error: e);
      return null;
    }
  }

  @override
  Future<List<ScanResult>> getScansByProductNames(
    List<String> productNames, {
    int limit = 100,
  }) async {
    final names = productNames
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .take(30)
        .toList();
    if (names.isEmpty || limit <= 0) return const [];

    try {
      final doc = _userDoc;
      if (doc == null) return const [];
      final snapshot = await doc
          .collection('scan_history')
          .where('productName', whereIn: names)
          .limit(limit)
          .get();
      return snapshot.docs
          .map((scan) => ScanResult.fromMap({...scan.data(), 'id': scan.id}))
          .toList();
    } catch (error) {
      AppLogger.firestore('Error finding scans by product name', error: error);
      return const [];
    }
  }

  // Document cursors retain records sharing a timestamp at page boundaries.
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _historyDocuments(
    Query<Map<String, dynamic>> query, {
    required bool allPages,
  }) async {
    if (!allPages) return (await query.get()).docs;
    final documents = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
    var page = query.limit(150);
    while (true) {
      // A complete analysis requires server data; an incomplete offline cache
      // must never overwrite the saved insight snapshot.
      final snapshot = await page.get(const GetOptions(source: Source.server));
      documents.addAll(snapshot.docs);
      if (snapshot.docs.length < 150) return documents;
      page = query.startAfterDocument(snapshot.docs.last).limit(150);
    }
  }

  @override
  Future<List<ScanResult>> getScanHistory({
    int? limit,
    DateTime? since,
    DateTime? before,
    bool throwOnError = false,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];

      // 🚀 Robust Query: Fetch all scans and filter in-memory to support legacy data (where 'source' might be missing)
      // and ensure consistent behavior with ScanResult.isLoggableProduct.
      var query = doc
          .collection('scan_history')
          .orderBy('createdAt', descending: true);

      if (since != null) {
        query = query.where(
          'createdAt',
          isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
        );
      }

      if (before != null) {
        query = query.where(
          'createdAt',
          isLessThan: DateTimeUtils.toTimestamp(before),
        );
      }

      // If we have a limit, we fetch a bit more to account for filtered items,
      // though for most users the filter won't remove many items.
      if (limit != null) {
        query = query.limit(limit * 2);
      }

      final documents = await _historyDocuments(
        query,
        allPages: throwOnError && limit == null,
      );

      final results = <ScanResult>[];
      for (final doc in documents) {
        try {
          final data = doc.data();
          final scan = ScanResult.fromMap({...data, 'id': doc.id});

          // Only show legitimate products in the main Scan History (filters out menus/labels)
          if (scan.isLoggableProduct) {
            results.add(scan);
          }

          if (limit != null && results.length >= limit) break;
        } catch (e) {
          AppLogger.error(
            'Failed to parse scan history document ${doc.id}',
            error: e,
          );
          if (throwOnError) rethrow;
        }
      }

      return results;
    } catch (e) {
      AppLogger.firestore('Error getting scan history', error: e);
      if (throwOnError) rethrow;
      return [];
    }
  }

  @override
  Future<List<ScanResult>> getLabelScans({
    int? limit,
    DateTime? since,
    DateTime? before,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];

      // 🚀 Consolidated: Query scan_history with source='label'
      var query = doc
          .collection('scan_history')
          .where('source', isEqualTo: 'label')
          .orderBy('createdAt', descending: true);

      if (since != null) {
        query = query.where(
          'createdAt',
          isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
        );
      }

      if (before != null) {
        query = query.where(
          'createdAt',
          isLessThan: DateTimeUtils.toTimestamp(before),
        );
      }

      if (limit != null) {
        query = query.limit(limit);
      }

      final snapshot = await query.get();

      final results = <ScanResult>[];
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          results.add(
            ScanResult.fromMap({
              ...data,
              'id': doc.id,
              'brand': data['brandName'] ?? data['brand'] ?? 'Unknown',
              'userImageUrl': data['userImageUrl'] ?? data['scanImage'],
              'category': 'label',
              'source': 'label',
            }),
          );
        } catch (e) {
          AppLogger.error(
            'Failed to parse label scan document ${doc.id}',
            error: e,
          );
        }
      }

      return results;
    } catch (e) {
      AppLogger.firestore('Error getting label scans', error: e);
      return [];
    }
  }

  @override
  Future<List<ScanResult>> getMenuScans({
    int? limit,
    DateTime? since,
    DateTime? before,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];

      // 🚀 Consolidated: Query scan_history with source='menu'
      var query = doc
          .collection('scan_history')
          .where('source', isEqualTo: 'menu')
          .orderBy('createdAt', descending: true);

      if (since != null) {
        query = query.where(
          'createdAt',
          isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
        );
      }

      if (before != null) {
        query = query.where(
          'createdAt',
          isLessThan: DateTimeUtils.toTimestamp(before),
        );
      }

      if (limit != null) {
        query = query.limit(limit);
      }

      final snapshot = await query.get();

      final results = <ScanResult>[];
      for (final doc in snapshot.docs) {
        try {
          final data = doc.data();
          // For menus, productName is restaurantName
          final restaurantName = data['restaurantName'] ?? 'Unknown Restaurant';
          results.add(
            ScanResult.fromMap({
              ...data,
              'id': doc.id,
              'productName': restaurantName,
              'userImageUrl': data['userImageUrl'] ?? data['menuImage'],
              'category': 'menu',
              'source': 'menu',
            }),
          );
        } catch (e) {
          AppLogger.error(
            'Failed to parse menu scan document ${doc.id}',
            error: e,
          );
        }
      }

      return results;
    } catch (e) {
      AppLogger.firestore('Error getting menu scans', error: e);
      return [];
    }
  }

  @override
  Future<List<ScanResult>> getRecentScans({
    int? limit,
    DateTime? since,
    DateTime? before,
    bool throwOnError = false,
  }) async => getScanHistory(
    limit: limit,
    since: since,
    before: before,
    throwOnError: throwOnError,
  );

  @override
  Future<void> toggleSaveFood(ScanResult scanData) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;

      // P2-6: one doc per product in `saved_foods` — no more batch-updating
      // every history instance. The full scan map is embedded so saved items
      // render offline and survive scan_history deletion (chat-delete cascade).
      final key = savedFoodKey(
        barcode: scanData.barcode,
        productName: scanData.productName,
      );
      final ref = doc.collection('saved_foods').doc(key);
      final isCurrentlySaved = await isFoodSaved(
        scanData.productName,
        barcode: scanData.barcode,
      );

      if (isCurrentlySaved) {
        await ref.delete();
        // Required for correctness: a stale legacy flag would resurrect the
        // item via the isFoodSaved fallback below.
        await _clearLegacySavedFlags(doc, scanData);
      } else {
        await ref.set({
          ...scanData.toPersistenceMap(),
          'scanRef': scanData.scanId,
          'savedAt': FieldValue.serverTimestamp(),
          'isSaved': true,
        });
      }

      AppLogger.firestore(
        'Toggled saved_foods/$key to ${!isCurrentlySaved} for ${scanData.productName}',
      );
    } catch (e) {
      AppLogger.firestore('Error toggling saved food', error: e);
    }
  }

  /// One-way legacy cleanup: clears pre-P2-6 `isSaved` flags for a product.
  /// Runs only on unsave, so the old batch behavior can't recur on save.
  Future<void> _clearLegacySavedFlags(
    DocumentReference doc,
    ScanResult scanData,
  ) async {
    try {
      final collection = doc.collection('scan_history');
      final Query query =
          (scanData.barcode != null && scanData.barcode!.isNotEmpty)
          ? collection.where('barcode', isEqualTo: scanData.barcode)
          : collection.where('productName', isEqualTo: scanData.productName);
      final snapshot = await query.where('isSaved', isEqualTo: true).get();
      if (snapshot.docs.isEmpty) return;
      final batch = _db.batch();
      for (final d in snapshot.docs) {
        batch.update(d.reference, {'isSaved': false});
      }
      await batch.commit();
    } catch (e) {
      AppLogger.firestore('Error clearing legacy saved flags', error: e);
    }
  }

  @override
  Future<bool> isFoodSaved(String? productName, {String? barcode}) async {
    try {
      final doc = _userDoc;
      if (doc == null) return false;

      // P2-6: single doc get. The legacy flag query below only runs when no
      // saved_foods doc exists (pre-migration users), and the migration in
      // getSavedFoods steadily empties that fallback.
      final ref = doc
          .collection('saved_foods')
          .doc(savedFoodKey(barcode: barcode, productName: productName ?? ''));
      if ((await ref.get()).exists) return true;

      final collection = doc.collection('scan_history');
      final Query query = (barcode != null && barcode.isNotEmpty)
          ? collection.where('barcode', isEqualTo: barcode)
          : collection.where('productName', isEqualTo: productName);

      final snapshot = await query
          .where('isSaved', isEqualTo: true)
          .limit(1)
          .get();
      return snapshot.docs.isNotEmpty;
    } catch (e) {
      return false;
    }
  }

  @override
  Future<List<ScanResult>> getSavedFoods() async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];

      // P2-6: the collection IS the deduped list (one doc per product).
      // Small N, so ordering happens client-side — no composite index needed.
      final snapshot = await doc.collection('saved_foods').get();
      final items = <String, ScanResult>{};
      for (final d in snapshot.docs) {
        final scan = ScanResult.fromMap({...d.data(), 'id': d.id});
        items[savedFoodKey(
              barcode: scan.barcode,
              productName: scan.productName,
            )] =
            scan;
      }

      // Lazy migration: union pre-P2-6 flagged scans, backfill them into
      // saved_foods, and clear their flags so this query empties over time.
      final legacy = await doc
          .collection('scan_history')
          .where('isSaved', isEqualTo: true)
          .get();
      if (legacy.docs.isNotEmpty) {
        final batch = _db.batch();
        for (final d in legacy.docs) {
          final scan = ScanResult.fromMap({...d.data(), 'id': d.id});
          final key = savedFoodKey(
            barcode: scan.barcode,
            productName: scan.productName,
          );
          // Backfill only when no doc exists: a newer toggle-save must never
          // be overwritten by stale legacy data. The flag clears regardless.
          if (!items.containsKey(key)) {
            items[key] = scan;
            batch.set(doc.collection('saved_foods').doc(key), {
              ...d.data(),
              'scanRef': scan.scanId,
              'savedAt': d.data()['createdAt'],
              'isSaved': true,
            });
          }
          batch.update(d.reference, {'isSaved': false});
        }
        await batch.commit();
      }

      final list = items.values.toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (e) {
      AppLogger.firestore('Error getting saved foods', error: e);
      return [];
    }
  }

  @override
  Future<String?> logMeal(MealLog log, {String? docId}) async {
    try {
      final doc = _userDoc;
      if (doc == null) return null;
      // 🚀 PRD §13 & §14: Support deterministic IDs for idempotency.
      final docRef = doc.collection('journal_logs').doc(docId);
      final journalEntryId = log.journalEntryId ?? docRef.id;
      final data = {
        ...log.toMap(),
        if (log.occurredAtProvenance == null)
          'occurredAtProvenance': FieldValue.delete(),
        'firestoreId': docRef.id,
        'journalEntryId': journalEntryId,
        'type': 'meal',
        'source': log.source ?? 'chat',
        'createdAt': log
            .createdAt, // Log time (ordering clock); AI estimates live in occurredAt
        'loggedAt': FieldValue.serverTimestamp(),
      };
      await docRef.set(data, SetOptions(merge: true));
      await refreshGutScore();
      // §E: link the meal photo (the turn's image, via photoUrl).
      final hash = log.photoUrl == null
          ? null
          : imageHashFromFoodUrl(log.photoUrl!);
      if (hash != null) {
        await _foodImages.addLink(
          hash: hash,
          kind: FoodImageLinks.kindMeal,
          id: docRef.id,
        );
      }
      return docRef.id;
    } catch (e) {
      AppLogger.firestore('Error logging meal to journal_logs', error: e);
      return null;
    }
  }

  @override
  Future<void> deleteScanMealProjections({
    required String chatMessageId,
    required String scanId,
    String? keepMealId,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null || scanId.isEmpty) return;

      final mealIds = {'${chatMessageId}_meal', '${scanId}_meal'}
        ..remove(keepMealId);
      final refs = mealIds
          .map((id) => doc.collection('journal_logs').doc(id))
          .toList();
      final snapshots = await Future.wait(refs.map((ref) => ref.get()));
      final existing = <DocumentReference>[];
      for (var i = 0; i < snapshots.length; i++) {
        if (!snapshots[i].exists) continue;
        final photoUrl = snapshots[i].data()?['photoUrl'] as String?;
        final hash = photoUrl == null ? null : imageHashFromFoodUrl(photoUrl);
        if (hash != null) {
          await _foodImages.removeLink(
            hash: hash,
            kind: FoodImageLinks.kindMeal,
            id: refs[i].id,
          );
        }
        existing.add(refs[i]);
      }
      if (existing.isEmpty) return;

      final batch = _db.batch();
      for (final ref in existing) {
        batch.delete(ref);
      }
      await batch.commit();
      await refreshGutScore();
    } catch (e) {
      AppLogger.firestore(
        'Error removing unconfirmed scan meal projections',
        error: e,
      );
    }
  }

  @override
  Future<List<MealLog>> getRecentMealLogs({
    int? limit,
    DateTime? since,
    DateTime? before,
    bool throwOnError = false,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];

      // 🚀 Consolidated: Query journal_logs with type='meal'
      var query = doc
          .collection('journal_logs')
          .where('type', isEqualTo: 'meal')
          .orderBy('createdAt', descending: true);

      if (since != null) {
        query = query.where(
          'createdAt',
          isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
        );
      }

      if (before != null) {
        query = query.where(
          'createdAt',
          isLessThan: DateTimeUtils.toTimestamp(before),
        );
      }

      if (limit != null) {
        query = query.limit(limit);
      }

      final documents = await _historyDocuments(
        query,
        allPages: throwOnError && limit == null,
      );
      final results = documents
          .map((doc) => MealLog.fromMap({...doc.data(), 'id': doc.id}))
          .toList();
      return results;
    } catch (e) {
      AppLogger.firestore('Error getting recent meal logs', error: e);
      if (throwOnError) rethrow;
      return [];
    }
  }

  @override
  Future<MealLog?> getMealLogById(String mealId) async {
    final normalizedId = mealId.trim();
    if (normalizedId.isEmpty) return null;

    try {
      final doc = _userDoc;
      if (doc == null) return null;
      final snapshot = await doc
          .collection('journal_logs')
          .doc(normalizedId)
          .get();
      final data = snapshot.data();
      if (!snapshot.exists || data == null || data['type'] != 'meal') {
        return null;
      }
      return MealLog.fromMap({...data, 'id': snapshot.id});
    } catch (e) {
      AppLogger.firestore('Error getting meal log by ID', error: e);
      return null;
    }
  }

  /// Finds the nearest earlier meal in the same four-hour window used by the
  /// insight correlation engine. This is the persistence-boundary fallback for
  /// manually entered symptoms that do not carry an explicit meal reference.
  Future<String?> _nearestMealJournalEntryId(DateTime symptomTime) async {
    final meals = await getRecentMealLogs(
      limit: 50,
      since: symptomTime.subtract(journalSymptomMealLinkWindow),
      before: symptomTime.add(const Duration(seconds: 1)),
    );
    return nearestMealJournalEntryId(
      symptomTime: symptomTime,
      meals: meals.where(
        (meal) =>
            meal.occurredAt != null &&
            meal.occurredAtProvenance == OccurrenceProvenance.user,
      ),
    );
  }

  @override
  Future<String?> logSymptom(SymptomLog log, {String? docId}) async {
    try {
      final doc = _userDoc;
      if (doc == null) return null;
      // Keep the typed meal and symptom documents queryable independently, but
      // stamp the same journalEntryId so they form one journal event. Existing
      // callers may still provide the legacy lastMealFirestoreId field.
      final canUseClockForLink =
          log.occurredAt != null &&
          log.occurredAtProvenance == OccurrenceProvenance.user;
      final journalEntryId =
          log.journalEntryId ??
          log.lastMealFirestoreId ??
          (canUseClockForLink
              ? await _nearestMealJournalEntryId(log.eventTime)
              : null);
      // 🚀 PRD §13 & §14: Support deterministic IDs for idempotency.
      final docRef = doc.collection('journal_logs').doc(docId);
      final data = {
        ...log.toMap(),
        if (log.severity == null) 'severity': FieldValue.delete(),
        if (log.mood == null) 'mood': FieldValue.delete(),
        if (log.sleep == null) 'sleep': FieldValue.delete(),
        if (log.notes == null) 'notes': FieldValue.delete(),
        if (log.provenance == null || log.provenance!.trim().isEmpty)
          'provenance': FieldValue.delete(),
        if (log.occurredAtProvenance == null)
          'occurredAtProvenance': FieldValue.delete(),
        'firestoreId': docRef.id,
        'journalEntryId': journalEntryId,
        'lastMealFirestoreId': journalEntryId ?? log.lastMealFirestoreId,
        'type': 'symptom',
        'source': log.source ?? 'manual',
        'createdAt': log.createdAt,
        'loggedAt': FieldValue.serverTimestamp(),
      };
      await docRef.set(data, SetOptions(merge: true));
      await refreshGutScore();
      return docRef.id;
    } catch (e) {
      AppLogger.firestore('Error logging symptom to journal_logs', error: e);
      return null;
    }
  }

  @override
  Future<List<SymptomLog>> getRecentSymptomLogs({
    int? limit,
    DateTime? since,
    DateTime? before,
    bool throwOnError = false,
  }) async {
    try {
      final doc = _userDoc;
      if (doc == null) return [];

      // 🚀 Consolidated: Query journal_logs with type='symptom'
      var query = doc
          .collection('journal_logs')
          .where('type', isEqualTo: 'symptom')
          .orderBy('createdAt', descending: true);

      if (since != null) {
        query = query.where(
          'createdAt',
          isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
        );
      }

      if (before != null) {
        query = query.where(
          'createdAt',
          isLessThan: DateTimeUtils.toTimestamp(before),
        );
      }

      if (limit != null) {
        query = query.limit(limit);
      }

      final documents = await _historyDocuments(
        query,
        allPages: throwOnError && limit == null,
      );
      final results = documents
          .map((doc) => SymptomLog.fromMap({...doc.data(), 'id': doc.id}))
          .toList();
      return results;
    } catch (e) {
      AppLogger.firestore('Error getting recent symptom logs', error: e);
      if (throwOnError) rethrow;
      return [];
    }
  }

  /// Runs a server-side `count()` aggregation instead of downloading documents.
  /// Bills ~1 read per 1000 index entries (vs 1 read per document) and never
  /// throws — failures (e.g. offline) resolve to 0.
  Future<int> _countQuery(
    Query<Map<String, dynamic>> query,
    String label, {
    int onError = 0,
  }) async {
    try {
      final snapshot = await query.count().get();
      return snapshot.count ?? 0;
    } catch (e) {
      AppLogger.firestore('Count query failed ($label)', error: e);
      return onError;
    }
  }

  @override
  Future<int> getMealLogsCountSince(DateTime since) async {
    final doc = _userDoc;
    // No user resolved yet → "unknown", not "no meals".
    if (doc == null) return -1;
    return _countQuery(
      doc
          .collection('journal_logs')
          .where('type', isEqualTo: 'meal')
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
          ),
      'meals-since',
      onError: -1,
    );
  }

  @override
  Future<int> getSymptomLogsCountSince(DateTime since) async {
    final doc = _userDoc;
    if (doc == null) return -1;
    return _countQuery(
      doc
          .collection('journal_logs')
          .where('type', isEqualTo: 'symptom')
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
          ),
      'symptoms-since',
      onError: -1,
    );
  }

  @override
  Future<int> getScansCountSince(DateTime since) async {
    final doc = _userDoc;
    if (doc == null) return -1;
    return _countQuery(
      doc
          .collection('scan_history')
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: DateTimeUtils.toTimestamp(since),
          ),
      'scans-since',
      onError: -1,
    );
  }

  @override
  Stream<HistoryCounts> watchHistoryCounts() {
    final doc = _userDoc;
    if (doc == null) return Stream.value(HistoryCounts.zero);
    final countersRef = doc.collection('counters').doc('totals');
    return countersRef
        .snapshots()
        .asyncMap((snap) async {
          try {
            final data = snap.data();
            if (snap.exists && data != null) return HistoryCounts.fromMap(data);
            // Transitional fallback: the counters doc is seeded lazily by the
            // first trigger run. Until then, answer with cheap count()
            // aggregations so existing users never see zeroed stats or have
            // insight generation wrongly gated off.
            final results = await Future.wait([
              _countQuery(doc.collection('scan_history'), 'scans-total'),
              _countQuery(
                doc.collection('journal_logs').where('type', isEqualTo: 'meal'),
                'meals-total',
              ),
              _countQuery(
                doc
                    .collection('journal_logs')
                    .where('type', isEqualTo: 'symptom'),
                'symptoms-total',
              ),
            ]);
            return HistoryCounts(
              scans: results[0],
              meals: results[1],
              symptoms: results[2],
            );
          } catch (e) {
            AppLogger.firestore('Error watching history counts', error: e);
            return HistoryCounts.zero;
          }
        })
        .handleError((e) {
          if (e.toString().contains('permission-denied')) {
            AppLogger.firestore(
              'History counts permission denied (signed out?)',
            );
          } else {
            throw e;
          }
        });
  }

  @override
  Stream<int> getAverageFoodScoreStream() {
    final doc = _userDoc;
    if (doc == null) return Stream.value(0);

    return doc.collection('counters').doc('totals').snapshots().asyncMap((
      snap,
    ) async {
      try {
        final data = snap.data();
        if (snap.exists && data != null) {
          return HistoryCounts.fromMap(data).averageFoodScore;
        }
        return await _legacyAverageFoodScore();
      } catch (e) {
        AppLogger.firestore('Error watching average food score', error: e);
        return 0;
      }
    });
  }

  /// Pre-counters full-read average. Only runs while `counters/totals` is
  /// missing (accounts created before the counters rollout, before their next
  /// logged scan or meal). Never called once counters exist.
  Future<int> _legacyAverageFoodScore() async {
    final doc = _userDoc;
    if (doc == null) return 0;
    final snapshot = await doc.collection('scan_history').get();
    return _calculateAverage(snapshot.docs);
  }

  int _calculateAverage(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    if (docs.isEmpty) return 0;

    final scores = docs
        .map((doc) => ScanResult.fromMap(doc.data()))
        .where((s) => s.isLoggableProduct && s.scoreAvailable)
        .map((s) => s.score)
        .toList();

    if (scores.isEmpty) return 0;

    final sum = scores.reduce((a, b) => a + b);
    return (sum / scores.length).round();
  }

  @override
  Future<void> deleteLogsForMessage(String chatMessageId) async {
    try {
      final doc = _userDoc;
      if (doc == null) return;

      final batch = _db.batch();

      // Find and delete associated logs from journal_logs. §E: unlink meal
      // photos BEFORE the batch deletes the docs that name them.
      final journalSnaps = await doc
          .collection('journal_logs')
          .where('chatMessageId', isEqualTo: chatMessageId)
          .get();
      for (final d in journalSnaps.docs) {
        final photoUrl = d.data()['photoUrl'] as String?;
        final hash = photoUrl == null ? null : imageHashFromFoodUrl(photoUrl);
        if (hash != null) {
          await _foodImages.removeLink(
            hash: hash,
            kind: FoodImageLinks.kindMeal,
            id: d.id,
          );
        }
        batch.delete(d.reference);
      }

      // 🚀 Also delete the associated scan analysis if it was linked to this message
      for (final scanId in [chatMessageId, '${chatMessageId}_scan']) {
        final scanDoc = await doc.collection('scan_history').doc(scanId).get();
        final userImageUrl = scanDoc.data()?['userImageUrl'] as String?;
        final hash = userImageUrl == null
            ? null
            : imageHashFromFoodUrl(userImageUrl);
        if (hash != null) {
          await _foodImages.removeLink(
            hash: hash,
            kind: FoodImageLinks.kindScan,
            id: scanId,
          );
        }
        batch.delete(doc.collection('scan_history').doc(scanId));
      }

      await batch.commit();
      await refreshGutScore();
      AppLogger.firestore(
        'Deleted journal logs associated with chatMessageId: $chatMessageId',
      );
    } catch (e) {
      AppLogger.firestore('Error deleting journal logs for message', error: e);
    }
  }
}
