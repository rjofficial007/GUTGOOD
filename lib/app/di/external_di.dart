import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/infrastructure/payments/purchase_service.dart';

/// Registers non-Firebase external service adapters.
void initExternalDI() {
  sl.registerLazySingleton<PurchaseService>(PurchaseServiceImpl.new);
}
