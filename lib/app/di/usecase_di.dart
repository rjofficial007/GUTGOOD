import 'dart:async';

import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/features/chat/application/usecases/persist_ai_response_usecase.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';
import 'package:gutgood/features/chat/domain/usecases/send_message_stream_usecase.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_ai_interpretation_usecase.dart';
import 'package:gutgood/features/insights/application/usecases/generate_insight_usecase.dart';
import 'package:gutgood/features/logs/data/services/domain_event_persister.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';

void initUseCaseDI() {
  sl
    ..registerLazySingleton(() => SendMessageStreamUseCase(sl()))
    ..registerLazySingleton(ProcessChatTagUseCase.new)
    ..registerLazySingleton(() => DomainEventPersister(historyFirestoreService: sl(), onMealPersisted: _schedulePostMealCheckIn))
    ..registerLazySingleton(() => PersistAiResponseUseCase(firestoreService: sl(), appStateService: sl(), streakService: sl(), onMealPersisted: _schedulePostMealCheckIn))
    ..registerLazySingleton(
      () => GenerateInsightAiInterpretationUseCase(
        aiClient: sl(),
        insightRepository: sl(),
        authFirestoreService: sl(),
      ),
    )
    ..registerLazySingleton(
      () => GenerateInsightUseCase(
        insightRepository: sl(),
        authFirestoreService: sl(),
        prefs: sl(),
        notificationService: sl(),
        patternEngineService: sl(),
        gutScoreCalculatorService: sl(),
        gutScoreFirestoreService: sl(),
      ),
    );
}

/// Schedules the check-in relative to the meal event just persisted.
void _schedulePostMealCheckIn() => unawaited(sl<NotificationService>().schedulePostMealCheckIn());
