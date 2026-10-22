import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/features/history/domain/repositories/history_repository.dart';

enum HistoryFilter { all, scans, meals, body }

class HistoryNotifier with ChangeNotifier {
  HistoryNotifier({required HistoryRepository repository, required AppStateService appStateService, required FirebaseAuth auth})
    : _repository = repository,
      _appStateService = appStateService,
      _auth = auth {
    _appStateService.chatUpdated.addListener(refreshAll);
    _appStateService.sessionReset.addListener(clearAll);

    _authSub = _auth.authStateChanges().listen((user) {
      if (user != null) {
        refreshAll();
      } else {
        clearAll();
      }
    });

    refreshAll();
  }

  final HistoryRepository _repository;
  final AppStateService _appStateService;
  final FirebaseAuth _auth;
  StreamSubscription<User?>? _authSub;

  HistoryFilter _currentFilter = HistoryFilter.all;
  HistoryFilter get currentFilter => _currentFilter;

  void setFilter(HistoryFilter filter) {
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

  bool get scansLoading => _scansLoading || _labelScansLoading || _menuScansLoading;

  bool get scansLoadingMore => _scansLoadingMore || _labelScansLoadingMore || _menuScansLoadingMore;

  bool get scansHasMore => _scansHasMore || _labelScansHasMore || _menuScansHasMore;

  List<MealLog> get meals => List.unmodifiable(_meals);
  bool get mealsLoadingMore => _mealsLoadingMore;
  bool get mealsHasMore => _mealsHasMore;

  List<SymptomLog> get symptoms => List.unmodifiable(_symptoms);
  bool get symptomsLoadingMore => _symptomsLoadingMore;
  bool get symptomsHasMore => _symptomsHasMore;

  bool get isLoadingMore => scansLoadingMore || _mealsLoadingMore || _symptomsLoadingMore;

  bool get hasMoreForCurrentFilter {
    switch (_currentFilter) {
      case HistoryFilter.all:
        return scansHasMore || _mealsHasMore || _symptomsHasMore;
      case HistoryFilter.scans:
        return scansHasMore;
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

    if (_currentFilter == HistoryFilter.all || _currentFilter == HistoryFilter.scans) {
      for (final s in _scans) {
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

  @override
  void dispose() {
    _authSub?.cancel();
    _appStateService.chatUpdated.removeListener(refreshAll);
    _appStateService.sessionReset.removeListener(clearAll);
    super.dispose();
  }

  void clearAll() {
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
    _scansHasMore = true;
    _labelScansHasMore = true;
    _menuScansHasMore = true;
    _mealsHasMore = true;
    _symptomsHasMore = true;
    notifyListeners();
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
      case HistoryFilter.meals:
        await loadMoreMeals();
      case HistoryFilter.body:
        await loadMoreSymptoms();
    }
  }

  Future<void> refreshScans() async {
    _scansLoading = true;
    _scansHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getScanHistory(limit: _pageSize);
      _scans
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _scansHasMore = false;
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to refresh scans', error: e);
    } finally {
      _scansLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshLabelScans() async {
    _labelScansLoading = true;
    _labelScansHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getLabelScans(limit: _pageSize);
      _labelScans
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _labelScansHasMore = false;
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to refresh label scans', error: e);
    } finally {
      _labelScansLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshMenuScans() async {
    _menuScansLoading = true;
    _menuScansHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getMenuScans(limit: _pageSize);
      _menuScans
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _menuScansHasMore = false;
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to refresh menu scans', error: e);
    } finally {
      _menuScansLoading = false;
      notifyListeners();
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

    _scansLoadingMore = true;
    notifyListeners();

    try {
      final lastTime = _scans.last.createdAt;
      final results = await _repository.getScanHistory(limit: _pageSize, before: lastTime);

      if (results.length < _pageSize) _scansHasMore = false;
      final existingIds = _scans.map((s) => s.scanId).whereType<String>().toSet();
      for (final scan in results) {
        if (scan.scanId == null || !existingIds.contains(scan.scanId)) {
          _scans.add(scan);
        }
      }
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to load more product scans', error: e);
    } finally {
      _scansLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> _loadMoreLabelScans() async {
    if (_labelScansLoadingMore || !_labelScansHasMore || _labelScans.isEmpty) {
      return;
    }

    _labelScansLoadingMore = true;
    notifyListeners();

    try {
      final lastTime = _labelScans.last.createdAt;
      final results = await _repository.getLabelScans(limit: _pageSize, before: lastTime);

      if (results.length < _pageSize) _labelScansHasMore = false;
      final existingIds = _labelScans.map((s) => s.scanId).whereType<String>().toSet();
      for (final scan in results) {
        if (scan.scanId == null || !existingIds.contains(scan.scanId)) {
          _labelScans.add(scan);
        }
      }
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to load more label scans', error: e);
    } finally {
      _labelScansLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> _loadMoreMenuScans() async {
    if (_menuScansLoadingMore || !_menuScansHasMore || _menuScans.isEmpty) {
      return;
    }

    _menuScansLoadingMore = true;
    notifyListeners();

    try {
      final lastTime = _menuScans.last.createdAt;
      final results = await _repository.getMenuScans(limit: _pageSize, before: lastTime);

      if (results.length < _pageSize) _menuScansHasMore = false;
      final existingIds = _menuScans.map((s) => s.scanId).whereType<String>().toSet();
      for (final scan in results) {
        if (scan.scanId == null || !existingIds.contains(scan.scanId)) {
          _menuScans.add(scan);
        }
      }
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to load more menu scans', error: e);
    } finally {
      _menuScansLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> refreshMeals() async {
    _mealsLoading = true;
    _mealsHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getRecentMealLogs(limit: _pageSize);
      _meals
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _mealsHasMore = false;
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to refresh meals', error: e);
    } finally {
      _mealsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreMeals() async {
    if (_mealsLoading || _mealsLoadingMore || !_mealsHasMore || _meals.isEmpty) {
      return;
    }

    _mealsLoadingMore = true;
    notifyListeners();

    try {
      final results = await _repository.getRecentMealLogs(limit: _pageSize, before: _meals.last.createdAt);
      if (results.length < _pageSize) _mealsHasMore = false;
      final existingIds = _meals.map((m) => m.firestoreId ?? m.id?.toString()).whereType<String>().toSet();
      for (final meal in results) {
        final key = meal.firestoreId ?? meal.id?.toString();
        if (key == null || !existingIds.contains(key)) {
          _meals.add(meal);
        }
      }
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to load more meals', error: e);
    } finally {
      _mealsLoadingMore = false;
      notifyListeners();
    }
  }

  Future<void> refreshSymptoms() async {
    _symptomsLoading = true;
    _symptomsHasMore = true;
    notifyListeners();

    try {
      final results = await _repository.getRecentSymptomLogs(limit: _pageSize);
      _symptoms
        ..clear()
        ..addAll(results);
      if (results.length < _pageSize) _symptomsHasMore = false;
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to refresh symptoms', error: e);
    } finally {
      _symptomsLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreSymptoms() async {
    if (_symptomsLoading || _symptomsLoadingMore || !_symptomsHasMore || _symptoms.isEmpty) {
      return;
    }

    _symptomsLoadingMore = true;
    notifyListeners();

    try {
      final results = await _repository.getRecentSymptomLogs(limit: _pageSize, before: _symptoms.last.createdAt);

      if (results.length < _pageSize) _symptomsHasMore = false;
      final existingIds = _symptoms.map((s) => s.firestoreId ?? s.id?.toString()).whereType<String>().toSet();
      for (final symptom in results) {
        final key = symptom.firestoreId ?? symptom.id?.toString();
        if (key == null || !existingIds.contains(key)) {
          _symptoms.add(symptom);
        }
      }
    } catch (e) {
      AppLogger.error('HistoryNotifier: Failed to load more symptoms', error: e);
    } finally {
      _symptomsLoadingMore = false;
      notifyListeners();
    }
  }
}
