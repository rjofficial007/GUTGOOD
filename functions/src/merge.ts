/**
 * mergeAnonymousAccount — atomic, idempotent anonymous→permanent account merge.
 *
 * Why server-side (per auth/firestore audit §1.2): after the conflict branch of
 * `_linkOrMerge`, the client's Auth session has ALREADY switched to the permanent
 * account, so the client can no longer read its own anonymous subtree under the
 * security rules (request.auth.uid != anonymousUid) → every client-side merge
 * attempt fails with PERMISSION_DENIED. The Admin SDK bypasses rules, performs
 * the whole migration atomically, and is idempotent via merge markers.
 */
import * as functions from 'firebase-functions/v1';
import * as admin from 'firebase-admin';
import { REGION } from './config';

const BATCH_LIMIT = 400;
const READ_LIMIT = 500;

const ID_COLLECTIONS = ['chat_history', 'journal_logs', 'health_alerts'];
const SCAN_COLLECTIONS = ['scan_history', 'saved_foods'];
const INSIGHT_COLLECTION = 'insights';
const GUT_SCORES_COLLECTION = 'gut_scores';
const PATTERN_COLLECTION = 'pattern_data';
const USAGE_COLLECTION = 'daily_usage';
const EXPERIMENTS_COLLECTION = 'experiments';
const FOOD_IMAGES_COLLECTION = 'food_images';

const URL_FIELDS = new Set(['imageUrl', 'userImageUrl', 'photoUrl', 'downloadUrl', 'thumbUrl']);
const URL_LIST_FIELDS = new Set(['imageUrls']);
const STORAGE_PATH_FIELDS = new Set(['storagePath', 'thumbPath']);

function encodedUserPrefix(uid: string): string {
  return `users%2F${uid}%2F`;
}

/** Recursively rewrites Storage download URLs from the old uid to the new uid. */
function rewriteUrls(value: unknown, fromUid: string, toUid: string, depth = 0): unknown {
  if (depth > 6 || value == null) return value;
  if (typeof value === 'string') {
    return value
      .split(encodedUserPrefix(fromUid)).join(encodedUserPrefix(toUid))
      .split(`users/${fromUid}/`).join(`users/${toUid}/`);
  }
  if (Array.isArray(value)) {
    return value.map((v) => rewriteUrls(v, fromUid, toUid, depth + 1));
  }
  if (typeof value === 'object') {
    const out: Record<string, unknown> = {};
    for (const [k, v] of Object.entries(value as Record<string, unknown>)) {
      out[k] = rewriteUrls(v, fromUid, toUid, depth + 1);
    }
    return out;
  }
  return value;
}

function stringList(value: unknown): string[] {
  return Array.isArray(value) ? value.filter((item): item is string => typeof item === 'string' && item.length > 0) : [];
}

function mergeFoodImageLinks(source: unknown, target: unknown): Record<string, string[]> {
  const sourceLinks = source && typeof source === 'object' ? source as Record<string, unknown> : {};
  const targetLinks = target && typeof target === 'object' ? target as Record<string, unknown> : {};
  const merged: Record<string, string[]> = {};
  for (const bucket of ['chat', 'scans', 'meals', 'symptoms']) {
    merged[bucket] = [...new Set([...stringList(sourceLinks[bucket]), ...stringList(targetLinks[bucket])])];
  }
  return merged;
}

/**
 * Moves guest image-registry documents after Storage objects have been copied.
 * Same-hash records are merged by unioning their links so the destination
 * sweeper cannot treat an image still used by migrated history as unlinked.
 */
async function mergeFoodImages(
  db: admin.firestore.Firestore,
  anonRef: admin.firestore.DocumentReference,
  permRef: admin.firestore.DocumentReference,
  fromUid: string,
  toUid: string,
): Promise<number> {
  let moved = 0;
  let cursor: admin.firestore.QueryDocumentSnapshot | null = null;

  while (true) {
    let query = anonRef.collection(FOOD_IMAGES_COLLECTION)
      .orderBy(admin.firestore.FieldPath.documentId())
      .limit(READ_LIMIT);
    if (cursor) query = query.startAfter(cursor);

    const source = await query.get();
    if (source.empty) break;

    for (const sourceDoc of source.docs) {
      const sourceData = sourceDoc.data();
      const targetRef = permRef.collection(FOOD_IMAGES_COLLECTION).doc(sourceDoc.id);
      await db.runTransaction(async (tx) => {
        const targetSnapshot = await tx.get(targetRef);
        const targetData = targetSnapshot.data() ?? {};
        const links = mergeFoodImageLinks(sourceData.links, targetData.links);
        const linkCount = Object.values(links).reduce((sum, ids) => sum + ids.length, 0);
        const downloadUrl = sourceData.downloadUrl == null
          ? targetData.downloadUrl
          : rewriteUrls(sourceData.downloadUrl, fromUid, toUid);
        const thumbUrl = sourceData.thumbUrl == null
          ? targetData.thumbUrl
          : rewriteUrls(sourceData.thumbUrl, fromUid, toUid);
        const thumbPath = sourceData.thumbPath == null
          ? targetData.thumbPath
          : rewriteUrls(sourceData.thumbPath, fromUid, toUid);

        tx.set(targetRef, {
          ...sourceData,
          ...targetData,
          hash: sourceDoc.id,
          storagePath: `users/${toUid}/food_images/${sourceDoc.id}.jpg`,
          ...(downloadUrl == null ? {} : { downloadUrl }),
          ...(thumbUrl == null ? {} : { thumbUrl }),
          ...(thumbPath == null ? {} : { thumbPath }),
          links,
          linkCount,
          foods: [...new Set([...stringList(sourceData.foods), ...stringList(targetData.foods)])],
          migratedFrom: fromUid,
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
          ...(linkCount > 0 ? { lastUnlinkedAt: admin.firestore.FieldValue.delete() } : {}),
        }, { merge: true });
      });
      moved++;
    }

    cursor = source.docs[source.docs.length - 1];
    if (source.size < READ_LIMIT) break;
  }

  return moved;
}

/** Stable key used to dedupe a source document against the destination. */
function naturalKey(collection: string, data: admin.firestore.DocumentData, documentId?: string): string {
  if (collection === 'journal_logs') {
    return `journal:${documentId ?? data.firestoreId ?? ''}`;
  }
  if (ID_COLLECTIONS.includes(collection)) {
    return `${collection}:${documentId ?? data.firestoreId ?? ''}`;
  }
  if (collection === 'scan_history') {
    const scanId = documentId || (data.scanId ?? '').toString().trim();
    return `scan:${scanId}`;
  }
  if (collection === 'saved_foods') {
    const barcode = (data.barcode ?? '').toString().trim();
    if (barcode) return `bc:${barcode}`;
    const productName = (data.productName ?? '').toString().trim().toLowerCase();
    return productName ? `pn:${productName}` : `id:${documentId ?? data.firestoreId ?? ''}`;
  }
  if (collection === INSIGHT_COLLECTION) {
    return `insight:${documentId ?? data.firestoreId ?? ''}`;
  }
  return `id:${documentId ?? data.firestoreId ?? ''}`;
}

async function migrateStorage(fromUid: string, toUid: string): Promise<number> {
  const bucket = admin.storage().bucket();
  const [files] = await bucket.getFiles({ prefix: `users/${fromUid}/` });
  let copied = 0;
  for (const file of files) {
    const destination = file.name.replace(`users/${fromUid}/`, `users/${toUid}/`);
    try {
      await file.copy(destination);
      copied++;
    } catch (e) {
      functions.logger.error(`merge: failed to copy ${file.name}`, e);
      throw e;
    }
  }
  return copied;
}

async function mergeSubcollection(
  db: admin.firestore.Firestore,
  anonRef: admin.firestore.DocumentReference,
  permRef: admin.firestore.DocumentReference,
  sourceCollection: string,
  targetCollection: string,
  fromUid: string,
  toUid: string,
  extraFields: Record<string, unknown> = {},
): Promise<number> {
  // ponytail: holds all target natural keys in memory (O(n)); use a dedicated key index if merge sizes outgrow this.
  const targetRef = permRef.collection(targetCollection);
  const existingKeys = new Set<string>();
  const existingIds = new Set<string>();
  let targetCursor: admin.firestore.QueryDocumentSnapshot | null = null;
  while (true) {
    let targetQuery = targetRef.orderBy(admin.firestore.FieldPath.documentId()).limit(READ_LIMIT);
    if (targetCursor) targetQuery = targetQuery.startAfter(targetCursor);

    const target = await targetQuery.get();
    for (const doc of target.docs) {
      existingKeys.add(naturalKey(targetCollection, doc.data(), doc.id));
      existingIds.add(doc.id);
    }
    if (target.size < READ_LIMIT) break;
    targetCursor = target.docs[target.docs.length - 1];
  }

  let moved = 0;
  let lastDoc: admin.firestore.QueryDocumentSnapshot | null = null;

  while (true) {
    let query = anonRef.collection(sourceCollection).orderBy(admin.firestore.FieldPath.documentId()).limit(READ_LIMIT);
    if (lastDoc) query = query.startAfter(lastDoc);

    const source = await query.get();
    if (source.empty) break;

    let batch = db.batch();
    let pending = 0;

    for (const doc of source.docs) {
      const raw = doc.data();
      const key = naturalKey(targetCollection, { ...raw, ...extraFields }, doc.id);
      if (existingIds.has(doc.id)) {
        if (existingKeys.has(key)) continue;
        throw new functions.https.HttpsError(
          'failed-precondition',
          `Cannot merge ${sourceCollection}: destination ${targetCollection}/${doc.id} already contains different data.`,
        );
      }
      if (existingKeys.has(key)) continue;
      existingKeys.add(key);
      existingIds.add(doc.id);

      let data: admin.firestore.DocumentData = { ...raw, ...extraFields, migratedFrom: fromUid };
      for (const field of Object.keys(data)) {
        if (URL_FIELDS.has(field) || URL_LIST_FIELDS.has(field) || STORAGE_PATH_FIELDS.has(field)) {
          data[field] = rewriteUrls(data[field], fromUid, toUid);
        }
      }

      // 🚀 Professional Data Linkage: Preserve the document ID during merge.
      // This ensures that cross-document references (e.g. ChatMessage.mealLogs[0].firestoreId)
      // remain valid in the new user's subtree.
      // create() closes the race between the target-ID snapshot above and a
      // concurrent write by the signed-in destination account.
      batch.create(permRef.collection(targetCollection).doc(doc.id), data);
      pending++;
      moved++;

      if (pending >= BATCH_LIMIT) {
        await batch.commit();
        batch = db.batch();
        pending = 0;
      }
    }

    if (pending > 0) await batch.commit();
    lastDoc = source.docs[source.docs.length - 1];

    if (source.size < READ_LIMIT) break;
  }

  return moved;
}

/** Idempotent daily_usage merge: each source uid is folded in at most once. */
async function mergeDailyUsage(
  db: admin.firestore.Firestore,
  anonRef: admin.firestore.DocumentReference,
  permRef: admin.firestore.DocumentReference,
  fromUid: string,
): Promise<number> {
  const source = await anonRef.collection(USAGE_COLLECTION).get();
  if (source.empty) return 0;
  let merged = 0;

  for (const doc of source.docs) {
    const data = doc.data();
    const targetRef = permRef.collection(USAGE_COLLECTION).doc(doc.id);
    const folded = await db.runTransaction(async (tx) => {
      const snap = await tx.get(targetRef);
      const target = snap.data() ?? {};
      const mergedFrom: string[] = Array.isArray(target.mergedFrom) ? target.mergedFrom : [];
      if (mergedFrom.includes(fromUid)) return false;
      tx.set(
        targetRef,
        {
          chat_count: admin.firestore.FieldValue.increment((data.chat_count as number) ?? 0),
          scan_count: admin.firestore.FieldValue.increment((data.scan_count as number) ?? 0),
          system_count: admin.firestore.FieldValue.increment((data.system_count as number) ?? 0),
          mergedFrom: [...mergedFrom, fromUid],
        },
        { merge: true },
      );
      return true;
    });
    if (folded) merged++;
  }
  return merged;
}

/** Unions personalization arrays and carries over onboarding state. */
async function mergeProfileRoot(
  db: admin.firestore.Firestore,
  anonRef: admin.firestore.DocumentReference,
  permRef: admin.firestore.DocumentReference,
): Promise<void> {
  await db.runTransaction(async (tx) => {
    const [anonSnap, permSnap] = await Promise.all([tx.get(anonRef), tx.get(permRef)]);
    const anon = anonSnap.data() ?? {};
    const perm = permSnap.data() ?? {};

    const union = (field: string): string[] => {
      const a = Array.isArray(anon[field]) ? (anon[field] as string[]) : [];
      const b = Array.isArray(perm[field]) ? (perm[field] as string[]) : [];
      return [...new Set([...b, ...a])];
    };

    const update: Record<string, unknown> = {
      goals: union('goals'),
      sensitivities: union('sensitivities'),
      lifestyle: union('lifestyle'),
      ...(!permSnap.exists
        ? {
            uid: permRef.id,
            onboarded: false,
            isAnonymous: false,
            isPremium: false,
            subscriptionStatus: 'free',
            gutScore: 0,
            streak: 0,
            longestStreak: 0,
            notificationPreferences: {},
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
          }
        : {}),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };
    if (!permSnap.exists || perm.onboarded !== true) {
      if (anon.onboarded === true) update.onboarded = true;
    }
    if (!perm.cycleSyncEnabled && anon.cycleSyncEnabled === true) {
      update.cycleSyncEnabled = true;
      if (anon.cyclePhase) update.cyclePhase = anon.cyclePhase;
    }
    if (anon.notificationPreferences && !perm.notificationPreferences) {
      update.notificationPreferences = anon.notificationPreferences;
    }
    if (anon.timezoneOffset !== undefined && perm.timezoneOffset === undefined) {
      update.timezoneOffset = anon.timezoneOffset;
    }

    // Keep the better streak and its matching activity date.
    const streakValue = (value: unknown): number => {
      const parsed = Number(value ?? 0);
      return Number.isFinite(parsed) ? Math.max(0, Math.trunc(parsed)) : 0;
    };
    const anonStreak = streakValue(anon.streak);
    const permStreak = streakValue(perm.streak);
    if (anonStreak > permStreak) {
      update.streak = anonStreak;
      if (anon.lastActivityDate) update.lastActivityDate = anon.lastActivityDate;
    } else if (anonStreak === permStreak && anonStreak > 0) {
      const anonDate = (anon.lastActivityDate ?? '').toString();
      const permDate = (perm.lastActivityDate ?? '').toString();
      if (anonDate > permDate) {
        update.lastActivityDate = anon.lastActivityDate;
      }
    }

    // Preserve the best historical streak from either profile, including the
    // current streak selected above as a lower bound.
    const anonLongestStreak = Math.max(anonStreak, streakValue(anon.longestStreak));
    const permLongestStreak = Math.max(permStreak, streakValue(perm.longestStreak));
    update.longestStreak = Math.max(anonLongestStreak, permLongestStreak, streakValue(update.streak));

    // Never copy isPremium, subscriptionStatus, gutScore, or authProvider.
    // Premium is re-derived from RevenueCat on next launch.

    tx.set(permRef, update, { merge: true });
  });
}

export const mergeAnonymousAccount = functions
  .region(REGION)
  .runWith({ timeoutSeconds: 300, memory: '512MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'Sign-in required.');
    }

    const permanentUid = context.auth.uid;
    // Accepted risk R8 (docs/ACCEPTED_RISKS.md): no possession proof for the
    // anonymous account — anyone who learns a guest's uid could absorb/delete
    // it. UIDs are high-entropy and not enumerable, so exposure is low.
    const anonymousUid = (data?.anonymousUid ?? '').toString();

    if (!anonymousUid || anonymousUid === permanentUid) {
      throw new functions.https.HttpsError('invalid-argument', 'Invalid anonymousUid.');
    }

    // The caller must be the PERMANENT account (post-session-switch).
    const caller = await admin.auth().getUser(permanentUid).catch(() => null);
    if (!caller || caller.providerData.length === 0) {
      throw new functions.https.HttpsError('failed-precondition', 'Caller must be a non-anonymous account.');
    }

    const db = admin.firestore();
    const permRef = db.doc(`user_profiles/${permanentUid}`);
    const anonRef = db.doc(`user_profiles/${anonymousUid}`);
    const markerRef = permRef.collection('merges').doc(anonymousUid);

    // Idempotency: a retried merge is a no-op.
    const marker = await markerRef.get();
    if (marker.exists) {
      return { alreadyMerged: true, moved: {} };
    }

    // Verify the source really is (was) an anonymous account.
    const anonUser = await admin.auth().getUser(anonymousUid).catch((error: unknown) => {
      if ((error as { code?: string }).code === 'auth/user-not-found') return null;
      throw error;
    });
    if (anonUser && anonUser.providerData.length > 0) {
      throw new functions.https.HttpsError('failed-precondition', 'Source account is not anonymous.');
    }

    // Create the destination root before any subcollection copy. Firestore
    // otherwise permits child docs under a missing parent, leaving an
    // italicized, data-less user_profiles entry if a later merge step fails.
    await mergeProfileRoot(db, anonRef, permRef);

    functions.logger.info(`merge: ${anonymousUid} -> ${permanentUid}`);
    const moved: Record<string, number> = {};

    // 1. Copy Storage files first so rewritten URLs resolve.
    moved.files = await migrateStorage(anonymousUid, permanentUid);

    // 2. Merge subcollections with mapping support
    const collectionsToMerge = [
      ...ID_COLLECTIONS,
      ...SCAN_COLLECTIONS,
      INSIGHT_COLLECTION,
      GUT_SCORES_COLLECTION,
      EXPERIMENTS_COLLECTION,
    ];

    for (const collection of collectionsToMerge) {
      moved[collection] = await mergeSubcollection(db, anonRef, permRef, collection, collection, anonymousUid, permanentUid);
    }

    // Image objects were copied before references; merge their registry records
    // and link buckets so later orphan cleanup sees the destination links.
    moved[FOOD_IMAGES_COLLECTION] = await mergeFoodImages(db, anonRef, permRef, anonymousUid, permanentUid);

    // 🚀 Consolidated Merge: Migrate legacy collections into new unified homes
    moved.meal_logs_migrated = await mergeSubcollection(db, anonRef, permRef, 'meal_logs', 'journal_logs', anonymousUid, permanentUid, { type: 'meal' });
    moved.symptom_logs_migrated = await mergeSubcollection(db, anonRef, permRef, 'symptom_logs', 'journal_logs', anonymousUid, permanentUid, { type: 'symptom' });
    moved.label_scans_migrated = await mergeSubcollection(db, anonRef, permRef, 'label_scans', 'scan_history', anonymousUid, permanentUid, { source: 'label', category: 'label' });
    moved.restaurant_menu_scans_migrated = await mergeSubcollection(db, anonRef, permRef, 'restaurant_menu_scans', 'scan_history', anonymousUid, permanentUid, { source: 'menu', category: 'menu' });

    // 3. Pattern data: single 'latest' document, safe to overwrite.
    const pattern = await anonRef.collection(PATTERN_COLLECTION).doc('latest').get();
    if (pattern.exists) {
      await permRef.collection(PATTERN_COLLECTION).doc('latest').set(pattern.data() ?? {}, { merge: true });
      moved.pattern_data = 1;
    }

    // 4. Daily usage (idempotent per-source fold).
    moved.daily_usage = await mergeDailyUsage(db, anonRef, permRef, anonymousUid);

    // 5. Marker LAST: everything before this is naturally idempotent or deduped.
    await markerRef.set({ mergedAt: admin.firestore.FieldValue.serverTimestamp() });

    // 7. Cleanup: wipe the anonymous subtree + reclaim the identity.
    //    The onUserDeleted trigger is the guaranteed backstop for any residue.
    try {
      await db.recursiveDelete(anonRef);
    } catch (e) {
      functions.logger.error('merge: recursiveDelete failed (trigger will retry via onDelete)', e);
    }
    if (anonUser) {
      await admin.auth().deleteUser(anonymousUid).catch((e) => {
        functions.logger.error('merge: deleteUser failed', e);
      });
    }

    functions.logger.info(`merge complete`, moved);
    return { alreadyMerged: false, moved };
  });
