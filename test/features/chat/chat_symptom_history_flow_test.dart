import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/services/app_state_service.dart';
import 'package:gutgood/features/chat/domain/usecases/process_chat_tag_usecase.dart';
import 'package:gutgood/features/history/data/repositories/history_repository_impl.dart';
import 'package:gutgood/features/history/presentation/providers/history_notifier.dart';
import 'package:gutgood/features/logs/data/services/domain_event_persister.dart';
import 'package:gutgood/infrastructure/firebase/firestore/history_firestore_service.dart';
import 'package:mocktail/mocktail.dart';

String _symptomResponse(List<Map<String, dynamic>> symptoms) =>
    'I hear you. [GUTGOOD_DATA]${jsonEncode({
      'symptoms': symptoms,
      'metadata': {'confidence': 0.95, 'requiresPersistence': true},
    })}[/GUTGOOD_DATA]';

class MockAppStateService extends Mock implements AppStateService {}

class MockFirebaseAuth extends Mock implements FirebaseAuth {}

class InMemoryHistoryFirestoreService extends Fake implements HistoryFirestoreService {
  InMemoryHistoryFirestoreService(this.uid);

  final String uid;
  final Map<String, SymptomLog> _symptoms = {};

  @override
  Future<String?> logSymptom(SymptomLog log, {String? docId}) async {
    final id = docId ?? 'generated-${_symptoms.length}';
    _symptoms[id] = log.copyWith(uid: uid, firestoreId: id);
    return id;
  }

  @override
  Future<List<SymptomLog>> getRecentSymptomLogs({int? limit, DateTime? since, DateTime? before, bool throwOnError = false}) async {
    final logs = _symptoms.values.where((item) {
      if (since != null && item.createdAt.isBefore(since)) return false;
      if (before != null && !item.createdAt.isBefore(before)) return false;
      return true;
    }).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return limit == null ? logs : logs.take(limit).toList();
  }

  @override
  Future<List<ScanResult>> getScanHistory({int? limit, DateTime? since, DateTime? before, bool throwOnError = false}) async => [];

  @override
  Future<List<ScanResult>> getLabelScans({int? limit, DateTime? since, DateTime? before}) async => [];

  @override
  Future<List<ScanResult>> getMenuScans({int? limit, DateTime? since, DateTime? before}) async => [];

  @override
  Future<List<MealLog>> getRecentMealLogs({int? limit, DateTime? since, DateTime? before, bool throwOnError = false}) async => [];
}

void main() {
  setUpAll(() {
    registerFallbackValue(SymptomLog(symptom: '', createdAt: DateTime(2026)));
  });

  test('Chat report persists for the account and appears under Body & Symptoms', () async {
    final storage = InMemoryHistoryFirestoreService('anonymous-user-42');
    final parsed = ProcessChatTagUseCase().call(
      _symptomResponse([
        {'symptom': 'Headache', 'severity': 6, 'duration': 'since noon'},
      ]),
      userText: 'Got a headache.',
      chatMessageId: 'chat-message-42',
      isFinal: true,
    );

    final saved = await DomainEventPersister(historyFirestoreService: storage).persist(parsed, chatMessageId: 'chat-message-42', persistedTagBlocks: <String>{});

    expect(saved.persistedSymptoms, isTrue);
    expect(saved.result.symptoms.map((item) => item.firestoreId), ['chat-message-42_symptom_0']);
    await DomainEventPersister(historyFirestoreService: storage).persist(parsed, chatMessageId: 'chat-message-42', persistedTagBlocks: <String>{});
    final stored = await storage.getRecentSymptomLogs();
    expect(stored, hasLength(1), reason: 'A retried Chat message reuses its deterministic journal document ID.');
    expect(stored.every((item) => item.uid == 'anonymous-user-42'), isTrue);
    expect(stored.map((item) => item.symptom), ['Headache']);
    expect(stored.single.severity, 6);
    expect(stored.single.duration, 'since noon');
    expect(stored.single.originalMessage, 'Got a headache.');

    final appState = MockAppStateService();
    final auth = MockFirebaseAuth();
    when(() => appState.chatUpdated).thenReturn(ValueNotifier(false));
    when(() => appState.sessionReset).thenReturn(ValueNotifier(false));
    when(auth.authStateChanges).thenAnswer((_) => const Stream<User?>.empty());
    final history = HistoryNotifier(
      repository: HistoryRepositoryImpl(firestoreService: storage),
      appStateService: appState,
      auth: auth,
    );

    await history.refreshSymptoms();
    history.setFilter(HistoryFilter.body);

    expect(history.symptomsLoadFailed, isFalse);
    expect(history.filteredEntries.map((entry) => entry.symptom?.symptom).toSet(), {'Headache'});
    history.dispose();
  });

  test('symptom wording alone does not create a journal entry without AI extraction', () async {
    final storage = InMemoryHistoryFirestoreService('anonymous-user-46');
    final parsed = ProcessChatTagUseCase().call(
      'Headaches can have many causes; I cannot determine yours from this message.',
      userText: 'What can cause a headache?',
      chatMessageId: 'chat-message-46',
      isFinal: true,
    );

    final saved = await DomainEventPersister(historyFirestoreService: storage).persist(parsed, chatMessageId: 'chat-message-46', persistedTagBlocks: <String>{});

    expect(parsed.symptoms, isEmpty);
    expect(saved.persistedSymptoms, isFalse);
    expect(await storage.getRecentSymptomLogs(), isEmpty);
  });

  test('Chat energy report persists and appears under Body & Symptoms', () async {
    final storage = InMemoryHistoryFirestoreService('anonymous-user-43');
    final parsed = ProcessChatTagUseCase().call(
      _symptomResponse([
        {'symptom': 'Energetic'},
      ]),
      userText: 'feeling energetic',
      chatMessageId: 'chat-message-43',
      isFinal: true,
    );

    final saved = await DomainEventPersister(historyFirestoreService: storage).persist(parsed, chatMessageId: 'chat-message-43', persistedTagBlocks: <String>{});

    expect(saved.persistedSymptoms, isTrue);
    final stored = await storage.getRecentSymptomLogs();
    expect(stored.map((item) => item.symptom), ['Energetic']);
    expect(stored.single.uid, 'anonymous-user-43');

    final appState = MockAppStateService();
    final auth = MockFirebaseAuth();
    when(() => appState.chatUpdated).thenReturn(ValueNotifier(false));
    when(() => appState.sessionReset).thenReturn(ValueNotifier(false));
    when(auth.authStateChanges).thenAnswer((_) => const Stream<User?>.empty());
    final history = HistoryNotifier(
      repository: HistoryRepositoryImpl(firestoreService: storage),
      appStateService: appState,
      auth: auth,
    );

    await history.refreshSymptoms();
    history.setFilter(HistoryFilter.body);
    expect(history.symptomsLoadFailed, isFalse);
    expect(history.filteredEntries.map((entry) => entry.symptom?.symptom).toSet(), {'Energetic'});
    history.dispose();
  });

  test('Chat sleepiness report persists and appears under Body & Symptoms', () async {
    final storage = InMemoryHistoryFirestoreService('anonymous-user-44');
    final parsed = ProcessChatTagUseCase().call(
      _symptomResponse([
        {'symptom': 'Fatigue', 'duration': 'today'},
      ]),
      userText: 'feeling sleepy',
      chatMessageId: 'chat-message-44',
      isFinal: true,
    );

    final saved = await DomainEventPersister(historyFirestoreService: storage).persist(parsed, chatMessageId: 'chat-message-44', persistedTagBlocks: <String>{});

    expect(saved.persistedSymptoms, isTrue);
    final stored = await storage.getRecentSymptomLogs();
    expect(stored.map((item) => item.symptom), ['Fatigue']);
    expect(stored.single.uid, 'anonymous-user-44');

    final appState = MockAppStateService();
    final auth = MockFirebaseAuth();
    when(() => appState.chatUpdated).thenReturn(ValueNotifier(false));
    when(() => appState.sessionReset).thenReturn(ValueNotifier(false));
    when(auth.authStateChanges).thenAnswer((_) => const Stream<User?>.empty());
    final history = HistoryNotifier(
      repository: HistoryRepositoryImpl(firestoreService: storage),
      appStateService: appState,
      auth: auth,
    );

    await history.refreshSymptoms();
    history.setFilter(HistoryFilter.body);
    expect(history.symptomsLoadFailed, isFalse);
    expect(history.filteredEntries.map((entry) => entry.symptom?.symptom).toSet(), {'Fatigue'});
    history.dispose();
  });

  test('Multiple body symptoms reported in Chat all persist and appear in History', () async {
    final storage = InMemoryHistoryFirestoreService('anonymous-user-45');
    const userText = "I'm dizzy, my joints ache, and I have a rash";
    final parsed = ProcessChatTagUseCase().call(
      _symptomResponse([
        {'symptom': 'Dizziness', 'severity': 4, 'duration': 'for an hour'},
        {'symptom': 'Joint Pain'},
        {'symptom': 'Rash', 'notes': 'started after lunch'},
      ]),
      userText: userText,
      chatMessageId: 'chat-message-45',
      isFinal: true,
    );

    final saved = await DomainEventPersister(historyFirestoreService: storage).persist(parsed, chatMessageId: 'chat-message-45', persistedTagBlocks: <String>{});

    expect(saved.persistedSymptoms, isTrue);
    final stored = await storage.getRecentSymptomLogs();
    expect(stored.map((item) => item.symptom).toSet(), {'Dizziness', 'Joint Pain', 'Rash'});
    expect(stored.every((item) => item.uid == 'anonymous-user-45'), isTrue);
    expect(stored.every((item) => item.originalMessage == userText), isTrue);
    expect(stored.firstWhere((item) => item.symptom == 'Dizziness').severity, 4);

    final appState = MockAppStateService();
    final auth = MockFirebaseAuth();
    when(() => appState.chatUpdated).thenReturn(ValueNotifier(false));
    when(() => appState.sessionReset).thenReturn(ValueNotifier(false));
    when(auth.authStateChanges).thenAnswer((_) => const Stream<User?>.empty());
    final history = HistoryNotifier(
      repository: HistoryRepositoryImpl(firestoreService: storage),
      appStateService: appState,
      auth: auth,
    );

    await history.refreshSymptoms();
    history.setFilter(HistoryFilter.body);
    expect(history.symptomsLoadFailed, isFalse);
    expect(history.filteredEntries.map((entry) => entry.symptom?.symptom).toSet(), {'Dizziness', 'Joint Pain', 'Rash'});
    history.dispose();
  });

  test('User explicit symptom reports persist even if AI omits symptoms in JSON output', () async {
    final storage = InMemoryHistoryFirestoreService('anonymous-user-47');
    const userText = 'I feel bloated and have a headache';
    // AI response contains prose and [GUTGOOD_DATA] block, but omits symptoms array
    final parsed = ProcessChatTagUseCase().call(
      'I am sorry to hear you are feeling bloated and have a headache. [GUTGOOD_DATA]{"symptoms":[]}[/GUTGOOD_DATA]',
      userText: userText,
      chatMessageId: 'chat-message-47',
      isFinal: true,
    );

    final saved = await DomainEventPersister(historyFirestoreService: storage).persist(parsed, chatMessageId: 'chat-message-47', persistedTagBlocks: <String>{});

    expect(saved.persistedSymptoms, isTrue);
    final stored = await storage.getRecentSymptomLogs();
    expect(stored.map((item) => item.symptom).toSet(), {'Bloating', 'Headache'});
    expect(stored.every((item) => item.uid == 'anonymous-user-47'), isTrue);
    expect(stored.every((item) => item.originalMessage == userText), isTrue);
  });
}
