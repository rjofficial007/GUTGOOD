import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/history/domain/repositories/history_repository.dart';
import 'package:material_ui/material_ui.dart';

enum HistoryFilter { all, scans, barcode, label, menu, meals, body }

class HistoryNotifier with ChangeNotifier {
  HistoryNotifier({required HistoryRepository repository, required AppStateService appStateService, required FirebaseAuth auth})
    : _repository = repository,
      _appStateService = appStateService,
      _auth = auth {
    _appStateService.chatUpdated.addListener(refreshAll);
    _appStateService.sessionReset.addListener(_onSessionReset);

    _authSub = _auth.authStateChanges().listen((user) {
      if (user != null) {
        if (_activeUid != null && _activeUid != user.uid) clearAll();
        _activeUid = user.uid;
        refreshAll();
      } else {
        _activeUid = null;
        clearAll();
      }
    });

    refreshAll();
  }

  final HistoryRepository _repository;
  final AppStateService _appStateService;
  final FirebaseAuth _auth;
  StreamSubscription<User?>? _authSub;
  String? _activeUid;

  HistoryFilter _currentFilter = HistoryFilter.all;
  HistoryFilter get currentFilter => _currentFilter;

  void setFilter(HistoryFilter filter) {
    if (filter == HistoryFilter.barcode && !ScannerFeatureFlags.barcodeScanningEnabled) {
      return;
    }
    if (_currentFilter == filter) return;
    _currentFilter = filter;
    notifyListeners();
  }

  // Product Scans
  final List<ScanResult> _scans = [];
  bool _scansLoading = true;
  bool _scansLoadingMore = false;
  bool _scansHasMore = true;

  // Label Scans
  final List<ScanResult> _labelScans = [];
  bool _labelScansLoading = true;
  bool _labelScansLoadingMore = false;
  bool _labelScansHasMore = true;

  // Menu Scans
  final List<ScanResult> _menuScans = [];
  bool _menuScansLoading = true;
  bool _menuScansLoadingMore = false;
  bool _menuScansHasMore = true;
  int _menuRequestGeneration = 0;
  int _labelRequestGeneration = 0;
  int _mealRequestGeneration = 0;

  // Meals
  final List<MealLog> _meals = [];
  bool _mealsLoading = true;
  bool _mealsLoadingMore = false;
  bool _mealsHasMore = true;

  // Symptoms
  final List<SymptomLog> _symptoms = [];
  bool _symptomsLoading = true;
  bool _symptomsLoadingMore = false;
  bool _symptomsHasMore = true;
  bool _symptomsLoadFailed = false;
  int _symptomRequestGeneration = 0;
  int _scanRequestGeneration = 0;

  static const int _pageSize = 20;

  List<ScanResult> get scans => List.unmodifiable(_scans);

  /// Combined list of all scans (Product, Label, and Menu) sorted by date.
  List<ScanResult> get allScans {
    final scanMap = <String, ScanResult>{};
    for (final s in _scans) {
      final key = s.scanId ?? 'scan_${s.createdAt.millisecondsSinceEpoch}';
      scanMap[key] = s;
    }
    for (final s in _labelScans) {
      final key = s.scanId ?? 'label_${s.createdAt.millisecondsSinceEpoch}';
      scanMap[key] = s;
    }
    for (final s in _menuScans) {
      final key = s.scanId ?? 'menu_${s.createdAt.millisecondsSinceEpoch}';
      scanMap[key] = s;
    }

    final combined = scanMap.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return combined;
  }

  /// Scans shown in the scan-history UI. Keep [allScans] complete for
  /// internal links and saved meal matching, while hiding the disabled
  /// barcode-scanning feature from user-facing history.
  List<ScanResult> get visibleScans => ScannerFeatureFlags.barcodeScanningEnabled ? allScans : allScans.where((scan) => !_isBarcodeScannerRecord(scan)).toList(growable: false);

  bool get scansLoading => _scansLoading || _labelScansLoading || _menuScansLoading;

  bool get scansLoadingMore => _scansLoadingMore || _labelScansLoadingMore || _menuScansLoadingMore;

  bool get scansHasMore => _scansHasMore || _labelScansHasMore || _menuScansHasMore;

  List<MealLog> get meals => List.unmodifiable(_meals);
  bool get mealsLoadingMore => _mealsLoadingMore;
  bool get mealsHasMore => _mealsHasMore;

  List<SymptomLog> get symptoms => List.unmodifiable(_symptoms);

  /// Loads the complete confirmed scan set for a score window without relying
  /// on History's paginated UI lists. Recent meals can reference a scan saved
  /// before the window, so fetch those source scans by ID as well.
  Future<List<ScanResult>> loadConfirmedFoodScansForPeriod({required DateTime from, required DateTime through}) async {
    final exclusiveEnd = through.add(const Duration(microseconds: 1));
    final results = await Future.wait([
      _repository.getScanHistory(since: from, before: exclusiveEnd, throwOnError: true),
      _repository.getRecentMealLogs(since: from, before: exclusiveEnd, throwOnError: true),
    ]);
    final scans = results[0] as List<ScanResult>;
    final meals = results[1] as List<MealLog>;
    final foundIds = scans.map((scan) => scan.scanId).whereType<String>().toSet();
    final missingSourceIds = meals
        .where((meal) => meal.consumptionConfirmed == true && !meal.eventTime.isBefore(from) && !meal.eventTime.isAfter(through))
        .map((meal) => meal.scanId?.trim())
        .whereType<String>()
        .where((id) => id.isNotEmpty && !foundIds.contains(id))
        .toSet();
    final sourceScans = await Future.wait(missingSourceIds.map(_repository.getScanById));
    final allScans = [...scans, ...sourceScans.whereType<ScanResult>()];

    return confirmedFoodScans(meals: meals, scans: allScans).where((scan) => !scan.createdAt.isBefore(from) && !scan.createdAt.isAfter(through)).toList();
  }

  bool get symptomsLoadFailed => _symptomsLoadFailed;
  bool get symptomsLoadingMore => _symptomsLoadingMore;
  bool get symptomsHasMore => _symptomsHasMore;

  bool get isLoadingMore => scansLoadingMore || _mealsLoadingMore || _symptomsLoadingMore;

  bool get hasMoreForCurrentFilter {
    switch (_currentFilter) {
      case HistoryFilter.all:
        return scansHasMore || _mealsHasMore || _symptomsHasMore;
      case HistoryFilter.scans:
        return _scansHasMore;
      case HistoryFilter.barcode:
        return _scansHasMore;
      case HistoryFilter.label:
        return _labelScansHasMore;
      case HistoryFilter.menu:
        return _menuScansHasMore;
      case HistoryFilter.meals:
        return _mealsHasMore;
      case HistoryFilter.body:
        return _symptomsHasMore;
    }
  }

  List<JournalEntry> get filteredEntries {
    final entriesMap = <String, JournalEntry>{};
    final scansForMatching = allScans;
    final confirmedMeals = _currentFilter == HistoryFilter.all ? confirmedFoodMeals(meals: _meals, scans: scansForMatching) : const <MealLog>[];

    if (_currentFilter == HistoryFilter.all) {
      for (final s in _scans) {
        if (!ScannerFeatureFlags.barcodeScanningEnabled && _isBarcodeScannerRecord(s)) {
          continue;
        }
        final id = s.scanId ?? 'scan_${s.createdAt.millisecondsSinceEpoch}';
        entriesMap['scan:$id'] = JournalEntry(id: id, type: JournalEntryType.scan, createdAt: s.createdAt, scan: s);
      }
      for (final s in _labelScans) {
        final id = s.scanId ?? 'label_${s.createdAt.millisecondsSinceEpoch}';
        entriesMap['scan:$id'] = JournalEntry(id: id, type: JournalEntryType.scan, createdAt: s.createdAt, scan: s);
      }
      for (final s in _menuScans) {
        final id = s.scanId ?? 'menu_${s.createdAt.millisecondsSinceEpoch}';
        entriesMap['scan:$id'] = JournalEntry(id: id, type: JournalEntryType.scan, createdAt: s.createdAt, scan: s);
      }
    } else if (_currentFilter == HistoryFilter.scans) {
      for (final scan in allScans.where(_isFoodPhotoScan)) {
        final id = scan.scanId ?? 'food_${scan.createdAt.millisecondsSinceEpoch}';
        entriesMap['scan:$id'] = JournalEntry(id: id, type: JournalEntryType.scan, createdAt: scan.createdAt, scan: scan);
      }
    } else if (_currentFilter == HistoryFilter.barcode) {
      for (final scan in allScans.where((scan) => !_isLabelScan(scan) && scan.isBarcodeScan)) {
        final id = scan.scanId ?? 'barcode_${scan.createdAt.millisecondsSinceEpoch}';
        entriesMap['scan:$id'] = JournalEntry(id: id, type: JournalEntryType.scan, createdAt: scan.createdAt, scan: scan);
      }
    } else if (_currentFilter == HistoryFilter.label) {
      for (final scan in allScans.where(_isLabelScan)) {
        final id = scan.scanId ?? 'label_${scan.createdAt.millisecondsSinceEpoch}';
        entriesMap['scan:$id'] = JournalEntry(id: id, type: JournalEntryType.scan, createdAt: scan.createdAt, scan: scan);
      }
    } else if (_currentFilter == HistoryFilter.menu) {
      for (final scan in allScans.where(_isMenuScan)) {
        final id = scan.scanId ?? 'menu_${scan.createdAt.millisecondsSinceEpoch}';
        entriesMap['scan:$id'] = JournalEntry(id: id, type: JournalEntryType.scan, createdAt: scan.createdAt, scan: scan);
      }
    }

    if (_currentFilter == HistoryFilter.all) {
      for (final m in confirmedMeals) {
        final id = m.firestoreId ?? m.id?.toString() ?? 'meal_${m.createdAt.millisecondsSinceEpoch}';
        entriesMap['meal:$id'] = JournalEntry(id: id, type: JournalEntryType.meal, createdAt: m.eventTime, meal: m);
      }
    } else if (_currentFilter == HistoryFilter.meals) {
      for (final meal in _meals) {
        final id = meal.firestoreId ?? meal.id?.toString() ?? 'meal_${meal.createdAt.millisecondsSinceEpoch}';
        entriesMap['meal:$id'] = JournalEntry(id: id, type: JournalEntryType.meal, createdAt: meal.eventTime, meal: meal);
      }
    }

    if (_currentFilter == HistoryFilter.all || _currentFilter == HistoryFilter.body) {
      for (final s in _symptoms) {
        final id = s.firestoreId ?? s.id?.toString() ?? 'symptom_${s.createdAt.millisecondsSinceEpoch}';
        entriesMap['symptom:$id'] = JournalEntry(id: id, type: JournalEntryType.symptom, createdAt: s.eventTime, symptom: s);
      }
    }

    final allEntries = entriesMap.values.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return allEntries;
  }

  bool get isLoading => _scansLoading || _labelScansLoading || _menuScansLoading || _mealsLoading || _symptomsLoading;

  bool _isLabelScan(ScanResult scan) => (scan.category?.toLowerCase().contains('label') ?? false) || (scan.source?.toLowerCase().contains('label') ?? false);

  bool _isMenuScan(ScanResult scan) => (scan.category?.toLowerCase().contains('menu') ?? false) || (scan.source?.toLowerCase().contains('menu') ?? false);

  bool _isBarcodeScannerRecord(ScanResult scan) => !_isLabelScan(scan) && !_isMenuScan(scan) && scan.isBarcodeScan;

  bool _isFoodPhotoScan(ScanResult scan) {
    final category = (scan.category ?? '').trim().toLowerCase();
    final source = (scan.source ?? '').trim().toLowerCase();
    if (_isLabelScan(scan) || category.contains('menu') || source.contains('menu') || scan.isBarcodeScan) {
      return false;
    }

    if ({'food', 'meal', 'product', 'packaging'}.contains(category) || {'food', 'meal', 'vision', 'chat', 'photo', 'food_recipe', 'packaged_product'}.contains(source)) {
      return true;
    }

    // Older photo scans may not have stored either discriminator.
    return category.isEmpty && source.isEmpty && scan.isLoggableProduct;
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _appStateService.chatUpdated.removeListener(refreshAll);
    _appStateService.sessionReset.removeListener(_onSessionReset);
    super.dispose();
  }

  void clearAll() {
    _symptomRequestGeneration++;
    _scanRequestGeneration++;
    _menuRequestGeneration++;
    _labelRequestGeneration++;
    _mealRequestGeneration++;
    _activeUid = null;
    _scans.clear();
    _labelScans.clear();
    _menuScans.clear();
    _meals.clear();
    _symptoms.clear();
    _scansLoading = false;
    _labelScansLoading = false;
    _menuScansLoading = false;
    _mealsLoading = false;
    _symptomsLoading = false;
    _scansLoadingMore = false;
    _labelScansLoadingMore = false;
    _menuScansLoadingMore = false;
    _mealsLoadingMore = false;
    _symptomsLoadingMore = false;
    _symptomsLoadFailed = false;
    _scansHasMore = true;
    _labelScansHasMore = true;
    _menuScansHasMore = true;
    _mealsHasMore = true;
    _symptomsHasMore = true;
    notifyListeners();
  }

  void _onSessionReset() {
    clearAll();
    final currentUser = _auth.currentUser;
    if (currentUser != null && !_appStateService.isLoggingOut.value) {
      _activeUid = currentUser.uid;
      refreshAll();
    }
  }

  Future<void> refreshAll() async {
    await Future.wait([refreshScans(), refreshLabelScans(), refreshMenuScans(), refreshMeals(), refreshSymptoms()]);
  }

  Future<void> loadMoreForCurrentFilter() async {
    switch (_currentFilter) {
      case HistoryFilter.all:
        await Future.wait([loadMoreScans(), loadMoreMeals(), loadMoreSymptoms()]);
      case HistoryFilter.scans:
        await loadMoreScans();
      case HistoryFilter.barcode:
        await _loadMoreProductScans();
      case HistoryFilter.label:
        await _loadMoreLabelScans();
      case HistoryFilter.menu:
        await _loadMoreMenuScans();
      case HistoryFilter.meals:
        await loadMoreMeals();
      case HistoryFilter.body:
        await loadMoreSymptoms();
    }
  }

  Future<void> refreshScans() async {
    final requestGeneration = ++_scanRequestGeneration;
    _scansLoading = true;
    _scansLoadingMore = false;
    _scansHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getScanHistory(limit: _pageSize);
      if (requestGeneration != _scanRequestGeneration) return;
      _scans
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _scansHasMore = false;
    } catch (e) {
      if (requestGeneration != _scanRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to refresh scans', error: e);
    } finally {
      if (requestGeneration == _scanRequestGeneration) {
        _scansLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshLabelScans() async {
    final requestGeneration = ++_labelRequestGeneration;
    _labelScansLoading = true;
    _labelScansHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getLabelScans(limit: _pageSize);
      if (requestGeneration != _labelRequestGeneration) return;
      _labelScans
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _labelScansHasMore = false;
    } catch (e) {
      if (requestGeneration != _labelRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to refresh label scans', error: e);
    } finally {
      if (requestGeneration == _labelRequestGeneration) {
        _labelScansLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshMenuScans() async {
    final requestGeneration = ++_menuRequestGeneration;
    _menuScansLoading = true;
    _menuScansLoadingMore = false;
    _menuScansHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getMenuScans(limit: _pageSize);
      if (requestGeneration != _menuRequestGeneration) return;
      _menuScans
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _menuScansHasMore = false;
    } catch (e) {
      if (requestGeneration != _menuRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to refresh menu scans', error: e);
    } finally {
      if (requestGeneration == _menuRequestGeneration) {
        _menuScansLoading = false;
        notifyListeners();
      }
    }
  }

  /// Paginates Product, Label, and Menu scans together so `allScans` smoothly
  /// loads older items of every scan type without gaps.
  Future<void> loadMoreScans() async {
    if (scansLoading || scansLoadingMore || !scansHasMore) return;

    await Future.wait([_loadMoreProductScans(), _loadMoreLabelScans(), _loadMoreMenuScans()]);
  }

  Future<void> _loadMoreProductScans() async {
    if (_scansLoadingMore || !_scansHasMore || _scans.isEmpty) return;

    final requestGeneration = _scanRequestGeneration;
    _scansLoadingMore = true;
    notifyListeners();

    try {
      final lastTime = _scans.last.createdAt;
      final results = await _repository.getScanHistory(limit: _pageSize, before: lastTime);
      if (requestGeneration != _scanRequestGeneration) return;

      if (results.length < _pageSize) _scansHasMore = false;
      final existingIds = _scans.map((s) => s.scanId).whereType<String>().toSet();
      for (final scan in results) {
        if (scan.scanId == null || !existingIds.contains(scan.scanId)) {
          _scans.add(scan);
        }
      }
    } catch (e) {
      if (requestGeneration != _scanRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to load more product scans', error: e);
    } finally {
      if (requestGeneration == _scanRequestGeneration) {
        _scansLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadMoreLabelScans() async {
    if (_labelScansLoadingMore || !_labelScansHasMore || _labelScans.isEmpty) {
      return;
    }

    final requestGeneration = _labelRequestGeneration;
    _labelScansLoadingMore = true;
    notifyListeners();

    try {
      final lastTime = _labelScans.last.createdAt;
      final results = await _repository.getLabelScans(limit: _pageSize, before: lastTime);
      if (requestGeneration != _labelRequestGeneration) return;

      if (results.length < _pageSize) _labelScansHasMore = false;
      final existingIds = _labelScans.map((s) => s.scanId).whereType<String>().toSet();
      for (final scan in results) {
        if (scan.scanId == null || !existingIds.contains(scan.scanId)) {
          _labelScans.add(scan);
        }
      }
    } catch (e) {
      if (requestGeneration != _labelRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to load more label scans', error: e);
    } finally {
      if (requestGeneration == _labelRequestGeneration) {
        _labelScansLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> _loadMoreMenuScans() async {
    if (_menuScansLoadingMore || !_menuScansHasMore || _menuScans.isEmpty) {
      return;
    }

    final requestGeneration = _menuRequestGeneration;
    _menuScansLoadingMore = true;
    notifyListeners();

    try {
      final lastTime = _menuScans.last.createdAt;
      final results = await _repository.getMenuScans(limit: _pageSize, before: lastTime);
      if (requestGeneration != _menuRequestGeneration) return;

      if (results.length < _pageSize) _menuScansHasMore = false;
      final existingIds = _menuScans.map((s) => s.scanId).whereType<String>().toSet();
      for (final scan in results) {
        if (scan.scanId == null || !existingIds.contains(scan.scanId)) {
          _menuScans.add(scan);
        }
      }
    } catch (e) {
      if (requestGeneration != _menuRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to load more menu scans', error: e);
    } finally {
      if (requestGeneration == _menuRequestGeneration) {
        _menuScansLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshMeals() async {
    final requestGeneration = ++_mealRequestGeneration;
    _mealsLoading = true;
    _mealsHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getRecentMealLogs(limit: _pageSize);
      if (requestGeneration != _mealRequestGeneration) return;
      _meals
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _mealsHasMore = false;
    } catch (e) {
      if (requestGeneration != _mealRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to refresh meals', error: e);
    } finally {
      if (requestGeneration == _mealRequestGeneration) {
        _mealsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreMeals() async {
    if (_mealsLoading || _mealsLoadingMore || !_mealsHasMore || _meals.isEmpty) {
      return;
    }

    final requestGeneration = _mealRequestGeneration;
    _mealsLoadingMore = true;
    notifyListeners();

    try {
      final results = await _repository.getRecentMealLogs(limit: _pageSize, before: _meals.last.createdAt);
      if (requestGeneration != _mealRequestGeneration) return;
      if (results.length < _pageSize) _mealsHasMore = false;
      final existingIds = _meals.map((m) => m.firestoreId ?? m.id?.toString()).whereType<String>().toSet();
      for (final meal in results) {
        final key = meal.firestoreId ?? meal.id?.toString();
        if (key == null || !existingIds.contains(key)) {
          _meals.add(meal);
        }
      }
    } catch (e) {
      if (requestGeneration != _mealRequestGeneration) return;
      AppLogger.error('HistoryNotifier: Failed to load more meals', error: e);
    } finally {
      if (requestGeneration == _mealRequestGeneration) {
        _mealsLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshSymptoms() async {
    final requestGeneration = ++_symptomRequestGeneration;
    _symptomsLoading = true;
    _symptomsHasMore = true;
    _symptomsLoadFailed = false;
    notifyListeners();

    try {
      final results = await _repository.getRecentSymptomLogs(limit: _pageSize, throwOnError: true);
      if (requestGeneration != _symptomRequestGeneration) return;
      _symptoms
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _symptomsHasMore = false;
    } catch (e) {
      if (requestGeneration != _symptomRequestGeneration) return;
      _symptomsLoadFailed = true;
      AppLogger.error('HistoryNotifier: Failed to refresh symptoms', error: e);
    } finally {
      if (requestGeneration == _symptomRequestGeneration) {
        _symptomsLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreSymptoms() async {
    if (_symptomsLoading || _symptomsLoadingMore || !_symptomsHasMore || _symptoms.isEmpty) {
      return;
    }

    _symptomsLoadingMore = true;
    final requestGeneration = _symptomRequestGeneration;
    notifyListeners();

    try {
      final results = await _repository.getRecentSymptomLogs(limit: _pageSize, before: _symptoms.last.createdAt, throwOnError: true);
      if (requestGeneration != _symptomRequestGeneration) return;

      if (results.length < _pageSize) _symptomsHasMore = false;
      final existingIds = _symptoms.map((s) => s.firestoreId ?? s.id?.toString()).whereType<String>().toSet();
      for (final symptom in results) {
        final key = symptom.firestoreId ?? symptom.id?.toString();
        if (key == null || !existingIds.contains(key)) {
          _symptoms.add(symptom);
        }
      }
    } catch (e) {
      if (requestGeneration != _symptomRequestGeneration) return;
      _symptomsLoadFailed = true;
      AppLogger.error('HistoryNotifier: Failed to load more symptoms', error: e);
    } finally {
      if (requestGeneration == _symptomRequestGeneration) {
        _symptomsLoadingMore = false;
        notifyListeners();
      }
    }
  }
}
