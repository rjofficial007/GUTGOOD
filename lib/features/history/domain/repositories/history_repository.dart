import 'package:gutgood/core/models/models.dart';

abstract class HistoryRepository {
  Future<List<ChatMessage>> getMessages({int? limit, int? offset, DateTime? beforeTime});
  Future<List<ScanResult>> getScanHistory({int? limit, DateTime? since, DateTime? before, bool throwOnError = false});
  Future<ScanResult?> getScanById(String scanId);
  Future<List<ScanResult>> getLabelScans({int? limit, DateTime? since, DateTime? before});
  Future<List<ScanResult>> getMenuScans({int? limit, DateTime? since, DateTime? before});
  Future<List<ScanResult>> getSavedFoods();

  Future<void> toggleSaveFood(ScanResult scanData);
  Future<bool> isFoodSaved(String? productName, {String? barcode});

  Future<List<MealLog>> getRecentMealLogs({int? limit, DateTime? since, DateTime? before, bool throwOnError = false});
  Future<List<SymptomLog>> getRecentSymptomLogs({int? limit, DateTime? since, DateTime? before, bool throwOnError = false});
}
