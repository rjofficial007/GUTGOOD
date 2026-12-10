part of 'debug_mock_data_service.dart';

/// Debug chat-history fixture generation.

extension DebugMockChatHistory on DebugMockDataService {
  Future<void> _seedMockChatHistory(DateTime now) async {
    AppLogger.mock('Seeding rich interactive mock chat history...');

    // --- TURN 1: Food Scan with "Did you eat this?" prompt ---
    const msg1Id = 'debug_mock_user_cucumber_scan';
    const msg2Id = 'debug_mock_ai_cucumber_scan';
    const cucumberPhoto = 'https://images.unsplash.com/photo-1540420773420-3366772f4999?auto=format&fit=crop&w=800&q=80';

    final cucumberScan = ScanResult(
      scanId: '${msg2Id}_scan',
      productName: 'Cucumber Salad',
      brand: 'GutGood',
      score: 85,
      impactType: ImpactType.positive,
      impact: 'Refreshing cucumber salad with olive oil and herbs. Excellent for hydration and gut comfort.',
      category: 'food',
      source: 'photo',
      userImageUrl: cucumberPhoto,
      imageUrl: cucumberPhoto,
      nutrients: const NutrientData(calories: 120, fat: 8, saturatedFat: 1, carbs: 10, sugars: 3, fiber: 4, proteins: 3, salt: 0.2),
      cycleInsight: const CycleInsight(
        phase: 'Menstrual',
        statusBadge: 'Helpful hydration boost',
        headline: 'Cucumbers are a great choice for hydration during your Menstrual Phase.',
        description: 'Their high water content supports hydration and fluid balance when your body needs extra care.',
        pairings: [
          CyclePairing(food: 'Spicy Roasted Chickpeas', nutrient: 'Protein & Fiber', reason: 'A crunchy snack that complements cucumber.'),
          CyclePairing(food: 'Quinoa Salad with Black Beans', nutrient: 'Fiber & Iron', reason: 'Supports gut health and adds variety.'),
        ],
      ),
      createdAt: now.subtract(const Duration(minutes: 30)),
    );

    await _chatFirestoreService.saveMessage(
      ChatMessage(
        localId: msg1Id,
        role: 'user',
        text: 'I just scanned my lunch cucumber salad. How is it for my gut and cycle?',
        imageUrls: const [cucumberPhoto],
        createdAt: now.subtract(const Duration(minutes: 30)),
        source: 'chat',
      ),
    );

    await _chatFirestoreService.saveMessage(
      ChatMessage(
        localId: msg2Id,
        role: 'ai',
        text: 'This Cucumber Salad is an **85/100 GutScore** choice! 🥗\n\nIt offers gentle hydration and antioxidants that feel light on digestion.',
        createdAt: now.subtract(const Duration(minutes: 29)),
        source: 'chat',
        scanData: cucumberScan,
        foodMentions: const ['Cucumber Salad'],
      ),
    );

    // --- TURN 2: Symptom Report with Interactive Symptom Tiles ---
    const msg3Id = 'debug_mock_user_symptom_report';
    const msg4Id = 'debug_mock_ai_symptom_report';

    final symptom1 = SymptomLog(
      symptom: 'Period Cramps',
      severity: 7,
      mood: 'Crampy',
      notes: 'Lower abdominal cramps during cycle.',
      createdAt: now.subtract(const Duration(minutes: 15)),
      source: 'chat',
      chatMessageId: msg4Id,
      provenance: RecordProvenance.aiExtracted,
    );

    final symptom2 = SymptomLog(
      symptom: 'Acne breakouts',
      severity: 5,
      notes: 'Facial breakouts noticed on cheeks.',
      createdAt: now.subtract(const Duration(minutes: 15)),
      source: 'chat',
      chatMessageId: msg4Id,
      provenance: RecordProvenance.aiExtracted,
    );

    await _chatFirestoreService.saveMessage(
      ChatMessage(
        localId: msg3Id,
        role: 'user',
        text: 'I have terrible period cramps and acne breakouts today. What should I do?',
        createdAt: now.subtract(const Duration(minutes: 15)),
        source: 'chat',
      ),
    );

    await _chatFirestoreService.saveMessage(
      ChatMessage(
        localId: msg4Id,
        role: 'ai',
        text:
            'I\'m really sorry to hear that you\'re experiencing period cramps and acne breakouts today. **During the Menstrual Phase**, anti-inflammatory foods can help ease cramps while antioxidant-rich choices support your skin.\n\n🌿 **Ginger and turmeric** can be beneficial for cramps, and **leafy greens** or **berries** help with skin balance.',
        createdAt: now.subtract(const Duration(minutes: 14)),
        source: 'chat',
        symptomLogs: [symptom1, symptom2],
        symptomMentions: const ['Period Cramps', 'Acne breakouts'],
      ),
    );

    // --- TURN 3: Swap Request with 3-Card Meal Swaps ---
    const msg5Id = 'debug_mock_user_swap_request';
    const msg6Id = 'debug_mock_ai_swap_request';

    const swap1 = ProductSwap(
      title: 'Fresh Kiwi & Berry Fruit Bowl',
      subtitle: 'Provides natural fruit sugar without refined additives.',
      imageKeyword: 'kiwi berry fruit salad',
      imageUrl: 'https://images.unsplash.com/photo-1511688878353-3a2f5be94cd7?auto=format&fit=crop&w=800&q=80',
      tag: 'High Vitamin C',
      badge: 'Fruit',
    );

    const swap2 = ProductSwap(
      title: 'Avocado Chocolate Mousse',
      subtitle: 'Uses dark cocoa and avocado instead of heavy dairy cream.',
      imageKeyword: 'avocado chocolate mousse',
      imageUrl: 'https://images.unsplash.com/photo-1541781774459-bb2af2f05b55?auto=format&fit=crop&w=800&q=80',
      tag: 'Dairy-Free',
      badge: 'Dessert',
    );

    const swap3 = ProductSwap(
      title: 'Chia Seed Pudding with Almond Milk',
      subtitle: 'Loaded with soluble fiber and plant-based omega-3s.',
      imageKeyword: 'chia pudding almond milk',
      imageUrl: 'https://images.unsplash.com/photo-1536256263959-770b48d82b0a?auto=format&fit=crop&w=800&q=80',
      tag: 'High Fiber',
      badge: 'Pudding',
    );

    await _chatFirestoreService.saveMessage(
      ChatMessage(
        localId: msg5Id,
        role: 'user',
        text: 'I am craving something sweet after dinner. What are some gut-friendly swaps?',
        createdAt: now.subtract(const Duration(minutes: 5)),
        source: 'chat',
      ),
    );

    await _chatFirestoreService.saveMessage(
      ChatMessage(
        localId: msg6Id,
        role: 'ai',
        text: 'Here are 3 delicious, gut-friendly sweet swaps that satisfy cravings without spiking sugar levels! 🍓',
        createdAt: now.subtract(const Duration(minutes: 4)),
        source: 'chat',
        swapData: const [swap1, swap2, swap3],
      ),
    );
  }
}
