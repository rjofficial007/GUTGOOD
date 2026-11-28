import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:material_ui/material_ui.dart';

class CyclePhaseGuidance {
  const CyclePhaseGuidance({required this.phase, required this.description, required this.benefits, required this.symptoms, required this.focus, required this.include, required this.limit});

  final String phase;
  final String description;
  final List<CycleBenefit> benefits;
  final List<CycleSymptom> symptoms;
  final List<CycleGuidanceItem> focus;
  final List<CycleFoodItem> include;
  final List<CycleFoodItem> limit;
}

class CycleSymptom {
  const CycleSymptom(this.label, this.icon);

  final String label;
  final IconData icon;
}

class CycleBenefit {
  const CycleBenefit(this.label, this.icon, this.color, this.background);
  final String label;
  final IconData icon;
  final Color color;
  final Color background;
}

class CycleGuidanceItem {
  const CycleGuidanceItem(this.title, this.description, this.icon, this.color);
  final String title;
  final String description;
  final IconData icon;
  final Color color;
}

class CycleFoodItem {
  const CycleFoodItem(this.name, this.note, this.emoji, {this.imageKey});

  final String name;
  final String note;
  final String emoji;
  final String? imageKey;

  String? get imageAsset => _cycleSyncFoodImageAssets[(imageKey ?? name).trim().toLowerCase()];
}

class CycleFoodDetail {
  const CycleFoodDetail({required this.descriptions, required this.nutrients, required this.reasons, required this.ways, this.phaseReasons = const {}});

  final Map<String, String> descriptions;
  final List<String> nutrients;
  final List<String> reasons;
  final List<CycleFoodWay> ways;
  final Map<String, List<String>> phaseReasons;

  String descriptionFor(String phase) {
    final normalizedPhase = phase.toLowerCase().replaceAll(' phase', '');
    return descriptions[normalizedPhase] ?? descriptions['default']!;
  }

  List<String> reasonsFor(String phase) {
    final normalizedPhase = phase.toLowerCase().replaceAll(' phase', '');
    return phaseReasons[normalizedPhase] ?? reasons;
  }
}

class CycleFoodWay {
  const CycleFoodWay(this.label, this.emoji, {this.imageAsset});

  final String label;
  final String emoji;
  final String? imageAsset;
}

Color cycleTagBackground(int index) => switch (index % 3) {
  0 => const Color(0xFFFFF3D9),
  1 => const Color(0xFFFFE9F0),
  _ => const Color(0xFFF0ECFF),
};

Color cycleTagForeground(int index) => switch (index % 3) {
  0 => const Color(0xFF99620E),
  1 => const Color(0xFFC12F63),
  _ => const Color(0xFF6752C3),
};

const Map<String, CycleFoodDetail> _cycleFoodDetails = {
  'berries': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Berries can add natural sweetness and fiber to a satisfying snack during your menstrual phase.',
      'follicular': 'Berries can add natural sweetness and fiber to a satisfying snack during your follicular phase.',
      'ovulatory': 'Berries can add natural sweetness and fiber to a satisfying snack during your ovulatory phase.',
      'luteal': 'Berries can add natural sweetness and fiber to a satisfying snack during your luteal phase.',
      'default': 'A source of fiber and vitamin C that adds color and natural sweetness to everyday meals.',
    },
    nutrients: ['Fiber', 'Vitamin C', 'Anthocyanins'],
    reasons: ['Adds fruit and fiber to meals or snacks.', 'Provides vitamin C and colorful plant compounds.', 'Fresh or frozen berries both work well.'],
    phaseReasons: {
      'menstrual': [
        'Adds fruit and fiber to meals or snacks.',
        'Provides vitamin C and colorful plant compounds.',
        'Fresh or frozen berries both work well.',
        'Pairs well with iron-containing foods like lentils.',
      ],
      'follicular': ['Adds fruit and fiber to meals or snacks.', 'Provides vitamin C and colorful plant compounds.', 'Fresh or frozen berries both work well.', 'Pairs well with oats or yogurt.'],
      'ovulatory': [
        'Adds fruit and fiber to meals or snacks.',
        'Provides vitamin C and colorful plant compounds.',
        'Fresh or frozen berries both work well.',
        'Pairs well with yogurt for a filling snack.',
      ],
    },
    ways: [
      CycleFoodWay('Top Greek yogurt with berries', '🥣', imageAsset: AppAssets.cycleSyncWayBerriesGreekYogurt),
      CycleFoodWay('Stir into oatmeal', '🫐', imageAsset: AppAssets.cycleSyncWayBerriesOatmeal),
      CycleFoodWay('Blend into a smoothie', '🥤', imageAsset: AppAssets.cycleSyncWayBerriesSmoothie),
    ],
  ),
  'beans': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Beans can make meals more filling with plant protein and fiber during your menstrual phase.',
      'follicular': 'Beans can make meals more filling with plant protein and fiber during your follicular phase.',
      'ovulatory': 'Beans can make meals more filling with plant protein and fiber during your ovulatory phase.',
      'luteal': 'Beans can make meals more filling with plant protein and fiber during your luteal phase.',
      'default': 'A versatile source of plant protein, fiber, and folate for balanced meals.',
    },
    nutrients: ['Plant protein', 'Fiber', 'Folate'],
    reasons: ['Plant protein and fiber make meals more satisfying.', 'Beans provide folate and other useful nutrients.', 'Canned beans are convenient; rinse before using.'],
    phaseReasons: {
      'menstrual': [
        'Plant protein and fiber make meals more satisfying.',
        'Beans provide folate and iron.',
        'Pair with tomatoes or peppers for vitamin C.',
        'Canned beans are convenient; rinse before using.',
      ],
      'follicular': [
        'Plant protein and fiber make meals more satisfying.',
        'Beans provide folate and other useful nutrients.',
        'Pair with grains and vegetables.',
        'Canned beans are convenient; rinse before using.',
      ],
      'ovulatory': [
        'Plant protein and fiber make meals more satisfying.',
        'Beans provide folate and other useful nutrients.',
        'Pair with grains and vegetables.',
        'Canned beans are convenient; rinse before using.',
      ],
    },
    ways: [
      CycleFoodWay('Add to a grain bowl', '🥗', imageAsset: AppAssets.cycleSyncWayBeansGrainBowl),
      CycleFoodWay('Stir into vegetable soup', '🍲', imageAsset: AppAssets.cycleSyncWayBeanVegetableSoup),
      CycleFoodWay('Toss into a salad with greens', '🥬', imageAsset: AppAssets.cycleSyncWayBeanSaladGreens),
    ],
  ),
  'oats': CycleFoodDetail(
    descriptions: {
      'menstrual': 'A great choice during your menstrual phase to support steady energy and digestion.',
      'follicular': 'A great choice during your follicular phase to support steady energy and digestion.',
      'ovulatory': 'A great choice during your ovulatory phase to support steady energy and digestion.',
      'luteal': 'A great choice during your luteal phase to support steady energy and digestion.',
      'default': 'A whole-grain source of fiber and carbohydrates that works in both sweet and savory meals.',
    },
    nutrients: ['Fiber', 'Complex Carbs', 'B Vitamins'],
    reasons: ['Slow-digesting carbs for longer energy.', 'High in fiber to support digestion.', 'Can help reduce cravings.', 'Good source of vitamins and minerals.'],
    phaseReasons: {
      'menstrual': ['Slow-digesting carbs for longer energy.', 'High in fiber to support digestion.', 'Can help reduce cravings.', 'Good source of vitamins and minerals.'],
      'follicular': ['Slow-digesting carbs for longer energy.', 'High in fiber to support digestion.', 'Can help reduce cravings.', 'Good source of vitamins and minerals.'],
      'ovulatory': ['Slow-digesting carbs for longer energy.', 'High in fiber to support digestion.', 'Can help reduce cravings.', 'Good source of vitamins and minerals.'],
    },
    ways: [
      CycleFoodWay('Oatmeal with berries and Greek yogurt', '🥣', imageAsset: AppAssets.cycleSyncWayOatmealBerriesGreekYogurt),
      CycleFoodWay('Overnight oats with chia seeds', '🫙', imageAsset: AppAssets.cycleSyncWayOvernightOatsChia),
      CycleFoodWay('Oats with almond butter and banana', '🍌', imageAsset: AppAssets.cycleSyncWayOatsAlmondButterBanana),
    ],
  ),
  'leafy greens': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Packed with nutrients to support energy, mood, and overall balance during your menstrual phase.',
      'follicular': 'Packed with nutrients to support energy, mood, and overall balance during your follicular phase.',
      'ovulatory': 'Packed with nutrients to support energy, mood, and overall balance during your ovulatory phase.',
      'luteal': 'Packed with nutrients to support energy, mood, and overall balance during your luteal phase.',
      'default': 'A versatile way to add folate, fiber, and color to everyday meals.',
    },
    nutrients: ['Iron', 'Folate', 'Magnesium'],
    reasons: ['Supports energy and reduces fatigue.', 'Helps with bloating and digestion.', 'Rich in folate and magnesium.', 'Supports mood and hormone balance.'],
    phaseReasons: {
      'menstrual': ['Supports energy and reduces fatigue.', 'Helps with bloating and digestion.', 'Rich in folate and magnesium.', 'Supports mood and hormone balance.'],
      'follicular': ['Supports energy and reduces fatigue.', 'Helps with bloating and digestion.', 'Rich in folate and magnesium.', 'Supports mood and hormone balance.'],
      'ovulatory': ['Supports energy and reduces fatigue.', 'Helps with bloating and digestion.', 'Rich in folate and magnesium.', 'Supports mood and hormone balance.'],
    },
    ways: [
      CycleFoodWay('Add to smoothies', '🥤', imageAsset: AppAssets.cycleSyncWayLeafyGreensSmoothie),
      CycleFoodWay('Salad with olive oil and lemon', '🥗', imageAsset: AppAssets.cycleSyncWayLeafyGreensSaladLemon),
      CycleFoodWay('Sautéed greens with garlic', '🍳', imageAsset: AppAssets.cycleSyncWaySauteedGreensGarlic),
    ],
  ),
  'salmon': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Salmon is a protein-rich option to include in satisfying meals during your menstrual phase.',
      'follicular': 'Salmon is a protein-rich option to include in satisfying meals during your follicular phase.',
      'ovulatory': 'Salmon is a protein-rich option to include in satisfying meals during your ovulatory phase.',
      'luteal': 'Salmon is a protein-rich option to include in satisfying meals during your luteal phase.',
      'default': 'A source of protein and omega-3 fats that pairs well with vegetables and whole grains.',
    },
    nutrients: ['Protein', 'Omega-3 fats', 'Vitamin D'],
    reasons: ['Provides protein for a satisfying meal.', 'Contains omega-3 fats.', 'Pairs easily with vegetables and whole grains.'],
    phaseReasons: {
      'menstrual': ['Provides protein for a satisfying meal.', 'Contains omega-3 fats.', 'Pairs easily with vegetables and whole grains.', 'Bake or grill to suit your meal.'],
      'follicular': ['Provides protein for a satisfying meal.', 'Contains omega-3 fats.', 'Pairs easily with vegetables and whole grains.', 'Bake, grill, or add it to a salad.'],
      'ovulatory': ['Provides protein for a satisfying meal.', 'Contains omega-3 fats.', 'Pairs easily with vegetables and whole grains.', 'Add lemon or herbs for flavor.'],
    },
    ways: [
      CycleFoodWay('Serve with quinoa', '🍚', imageAsset: AppAssets.cycleSyncWaySalmonQuinoa),
      CycleFoodWay('Add to a leafy salad', '🥗', imageAsset: AppAssets.cycleSyncWaySalmonSalad),
      CycleFoodWay('Pair with roasted vegetables', '🥦', imageAsset: AppAssets.cycleSyncWaySalmonRoastedVegetables),
    ],
  ),
  'sweet potatoes': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Sweet potatoes provide fiber and carbohydrates for a satisfying meal during your menstrual phase.',
      'follicular': 'Sweet potatoes provide fiber and carbohydrates for a satisfying meal during your follicular phase.',
      'ovulatory': 'Sweet potatoes provide fiber and carbohydrates for a satisfying meal during your ovulatory phase.',
      'luteal': 'Sweet potatoes provide fiber and carbohydrates for a satisfying meal during your luteal phase.',
      'default': 'A fiber-containing source of carbohydrates with beta-carotene, which the body can convert to vitamin A.',
    },
    nutrients: ['Fiber', 'Beta-carotene', 'Carbs'],
    reasons: ['Adds carbohydrates and fiber to meals.', 'Beta-carotene is converted to vitamin A in the body.', 'Roasting brings out a naturally sweet flavor.'],
    phaseReasons: {
      'menstrual': [
        'Adds carbohydrates and fiber to meals.',
        'Beta-carotene is converted to vitamin A in the body.',
        'Pairs well with beans or eggs.',
        'Roasting brings out a naturally sweet flavor.',
      ],
      'follicular': [
        'Adds carbohydrates and fiber to meals.',
        'Beta-carotene is converted to vitamin A in the body.',
        'Pairs well with a protein source.',
        'Roasting brings out a naturally sweet flavor.',
      ],
      'ovulatory': [
        'Adds carbohydrates and fiber to meals.',
        'Beta-carotene is converted to vitamin A in the body.',
        'Pairs well with beans or eggs.',
        'Roasting brings out a naturally sweet flavor.',
      ],
    },
    ways: [
      CycleFoodWay('Roast as wedges', '🍠', imageAsset: AppAssets.cycleSyncWaySweetPotatoWedges),
      CycleFoodWay('Add to a grain bowl', '🥗', imageAsset: AppAssets.cycleSyncWaySweetPotatoGrainBowl),
      CycleFoodWay('Serve with black beans', '🫘', imageAsset: AppAssets.cycleSyncWaySweetPotatoBlackBeans),
    ],
  ),
  'broccoli': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Broccoli adds fiber and variety to balanced meals during your menstrual phase.',
      'follicular': 'Broccoli adds fiber and variety to balanced meals during your follicular phase.',
      'ovulatory': 'Broccoli adds fiber and variety to balanced meals during your ovulatory phase.',
      'luteal': 'Broccoli adds fiber and variety to balanced meals during your luteal phase.',
      'default': 'A source of fiber, vitamin C, and folate that works in many meals.',
    },
    nutrients: ['Fiber', 'Vitamin C', 'Folate'],
    reasons: ['Adds a serving of vegetables and fiber.', 'Provides vitamin C and folate.', 'Steaming, roasting, or stir-frying all work well.'],
    phaseReasons: {
      'menstrual': ['Adds a serving of vegetables and fiber.', 'Provides vitamin C and folate.', 'Pairs well with beans, eggs, or grains.', 'Steaming, roasting, or stir-frying all work well.'],
      'follicular': ['Adds a serving of vegetables and fiber.', 'Provides vitamin C and folate.', 'Pairs well with grains or a protein source.', 'Steaming, roasting, or stir-frying all work well.'],
      'ovulatory': ['Adds a serving of vegetables and fiber.', 'Provides vitamin C and folate.', 'Pairs well with grains, beans, or eggs.', 'Steaming, roasting, or stir-frying all work well.'],
    },
    ways: [
      CycleFoodWay('Roast with lemon', '🥦', imageAsset: AppAssets.cycleSyncWayRoastedBroccoliLemon),
      CycleFoodWay('Add to a grain bowl', '🍚', imageAsset: AppAssets.cycleSyncWayBroccoliGrainBowl),
      CycleFoodWay('Stir into a pasta dish', '🍝', imageAsset: AppAssets.cycleSyncWayBroccoliPasta),
    ],
  ),
  'water': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Sip water regularly and follow your thirst during your menstrual phase.',
      'follicular': 'Sip water regularly and follow your thirst during your follicular phase.',
      'ovulatory': 'Sip water regularly and follow your thirst during your ovulatory phase.',
      'luteal': 'Sip water regularly and follow your thirst during your luteal phase.',
      'default': 'Water supports hydration and can be enjoyed throughout the day.',
    },
    nutrients: ['Hydration', 'No added sugar', 'Everyday option'],
    reasons: ['Helps you meet your fluid needs.', 'A sugar-free drink option.', 'Your fluid needs vary with activity and environment.'],
    phaseReasons: {
      'menstrual': ['Helps you meet your fluid needs.', 'A sugar-free drink option.', 'Your fluid needs vary with activity and environment.', 'Add citrus or mint for flavor if you like.'],
      'follicular': ['Helps you meet your fluid needs.', 'A sugar-free drink option.', 'Your fluid needs vary with activity and environment.', 'Add citrus or mint for flavor if you like.'],
      'ovulatory': ['Helps you meet your fluid needs.', 'A sugar-free drink option.', 'Your fluid needs vary with activity and environment.', 'Add lemon, cucumber, or mint for flavor.'],
    },
    ways: [
      CycleFoodWay('Add lemon and mint', '🍋', imageAsset: AppAssets.cycleSyncWayLemonMintWater),
      CycleFoodWay('Infuse with cucumber and mint', '🥒', imageAsset: AppAssets.cycleSyncWayCucumberMintWater),
      CycleFoodWay('Add berries for a hint of flavor', '🫐', imageAsset: AppAssets.cycleSyncWayBerryInfusedWater),
    ],
  ),
  'banana': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Supports digestion and provides natural energy during your menstrual phase.',
      'follicular': 'Supports digestion and provides natural energy during your follicular phase.',
      'ovulatory': 'Supports digestion and provides natural energy during your ovulatory phase.',
      'luteal': 'Supports digestion and provides natural energy during your luteal phase.',
      'default': 'A convenient fruit with carbohydrates, potassium, vitamin B6, and fiber.',
    },
    nutrients: ['Potassium', 'Fiber', 'Vitamin B6'],
    reasons: ['Helps regulate fluid balance.', 'Supports steady energy levels.', 'May help reduce bloating.', 'Rich in nutrients that support mood and brain function.'],
    phaseReasons: {
      'menstrual': ['Helps regulate fluid balance.', 'Supports steady energy levels.', 'May help reduce bloating.', 'Rich in nutrients that support mood and brain function.'],
      'follicular': ['Helps regulate fluid balance.', 'Supports steady energy levels.', 'May help reduce bloating.', 'Rich in nutrients that support mood and brain function.'],
      'ovulatory': ['Helps regulate fluid balance.', 'Supports steady energy levels.', 'May help reduce bloating.', 'Rich in nutrients that support mood and brain function.'],
    },
    ways: [
      CycleFoodWay('Banana with Greek yogurt', '🥣', imageAsset: AppAssets.cycleSyncWayBananaGreekYogurt),
      CycleFoodWay('Banana with almond butter', '🥜', imageAsset: AppAssets.cycleSyncWayBananaAlmondButter),
      CycleFoodWay('Add to oatmeal or smoothies', '🍌', imageAsset: AppAssets.cycleSyncWayBananaOatmeal),
    ],
  ),
  'lentils': CycleFoodDetail(
    descriptions: {
      'menstrual': 'A filling menstrual-phase option with plant protein, fiber, iron, and folate.',
      'follicular': 'A filling follicular-phase option with plant protein, fiber, iron, and folate.',
      'ovulatory': 'A filling ovulatory-phase option with plant protein, fiber, iron, and folate.',
      'luteal': 'A filling luteal-phase option with plant protein, fiber, iron, and folate.',
      'default': 'A source of plant protein, fiber, and iron for soups, salads, and grain bowls.',
    },
    nutrients: ['Iron', 'Protein', 'Fiber'],
    reasons: [
      'Provides plant-based protein for a satisfying meal.',
      'Fiber contributes to normal digestion.',
      'Contains complex carbohydrates alongside protein and fiber.',
      'Provides iron and folate as part of a varied diet.',
    ],
    phaseReasons: {
      'menstrual': [
        'Provides plant-based protein for a satisfying meal.',
        'Fiber contributes to normal digestion and fullness.',
        'Provides complex carbohydrates as a source of energy.',
        'Contains iron and folate; pair with tomatoes or peppers for vitamin C.',
      ],
      'follicular': [
        'Provides plant-based protein for a satisfying meal.',
        'Fiber contributes to normal digestion and fullness.',
        'Provides complex carbohydrates as a source of energy.',
        'Contains iron and folate; pair with tomatoes or peppers for vitamin C.',
      ],
      'ovulatory': [
        'Provides plant-based protein for a satisfying meal.',
        'Fiber contributes to normal digestion and fullness.',
        'Provides complex carbohydrates as a source of energy.',
        'Contains iron and folate; pair with tomatoes or peppers for vitamin C.',
      ],
      'luteal': [
        'Provides plant-based protein for a satisfying meal.',
        'Fiber contributes to normal digestion and fullness.',
        'Provides complex carbohydrates as a source of energy.',
        'Contains iron and folate; pair with tomatoes or peppers for vitamin C.',
      ],
    },
    ways: [
      CycleFoodWay('Lentil soup with veggies', '🍲', imageAsset: AppAssets.cycleSyncWayLentilVegetableSoup),
      CycleFoodWay('Lentil salad with greens', '🥗', imageAsset: AppAssets.cycleSyncWayLentilSaladGreens),
      CycleFoodWay('Lentils with roasted vegetables', '🥕', imageAsset: AppAssets.cycleSyncWayLentilsRoastedVegetables),
    ],
  ),
  'eggs': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Eggs can add protein to satisfying meals and snacks during your menstrual phase.',
      'follicular': 'Eggs can add protein to satisfying meals and snacks during your follicular phase.',
      'ovulatory': 'Eggs can add protein to satisfying meals and snacks during your ovulatory phase.',
      'luteal': 'Eggs can add protein to satisfying meals and snacks during your luteal phase.',
      'default': 'A versatile source of protein, choline, and vitamin B12.',
    },
    nutrients: ['Protein', 'Choline', 'Vitamin B12'],
    reasons: ['Provides protein for a satisfying meal.', 'Contains choline and vitamin B12.', 'Easy to pair with vegetables or whole grains.'],
    phaseReasons: {
      'menstrual': ['Provides protein for a satisfying meal.', 'Contains choline and vitamin B12.', 'Easy to pair with vegetables or whole grains.', 'Works for breakfast, lunch, or dinner.'],
      'follicular': ['Provides protein for a satisfying meal.', 'Contains choline and vitamin B12.', 'Easy to pair with vegetables or whole grains.', 'Works for breakfast, lunch, or dinner.'],
      'ovulatory': ['Provides protein for a satisfying meal.', 'Contains choline and vitamin B12.', 'Easy to pair with vegetables or whole grains.', 'Works for breakfast, lunch, or dinner.'],
    },
    ways: [
      CycleFoodWay('Make a spinach omelet', '🍳', imageAsset: AppAssets.cycleSyncWaySpinachOmelet),
      CycleFoodWay('Serve with whole-grain toast', '🍞', imageAsset: AppAssets.cycleSyncWayEggsWholeGrainToast),
      CycleFoodWay('Add to a salad with greens', '🥬', imageAsset: AppAssets.cycleSyncWayEggsSaladGreens),
    ],
  ),
};

const Map<String, CycleFoodDetail> _cycleFoodLimitDetails = {
  'ultra-processed': CycleFoodDetail(
    descriptions: {
      'menstrual': 'During your menstrual phase, choose satisfying options that work for you; the nutrition of packaged foods varies by product.',
      'follicular': 'During your follicular phase, choose satisfying options that work for you; the nutrition of packaged foods varies by product.',
      'ovulatory': 'During your ovulatory phase, choose satisfying options that work for you; the nutrition of packaged foods varies by product.',
      'luteal': 'During your luteal phase, choose satisfying options that work for you; the nutrition of packaged foods varies by product.',
      'default': 'Nutrition varies by product. Check labels for sodium, added sugar, fiber, and ingredients that matter to you.',
    },
    nutrients: ['Added sugar varies', 'Sodium varies', 'Check ingredients'],
    reasons: [
      'Nutrition can vary widely between products.',
      'Some options are high in sodium or added sugar.',
      'Checking labels helps compare similar foods.',
      'Convenient foods can still fit into balanced meals.',
    ],
    phaseReasons: {
      'menstrual': [
        'Nutrition can vary widely between products.',
        'Some options are high in sodium or added sugar.',
        'Checking labels helps compare similar foods.',
        'Convenient foods can still fit into balanced meals.',
      ],
      'follicular': [
        'Nutrition can vary widely between products.',
        'Some options are high in sodium or added sugar.',
        'Checking labels helps compare similar foods.',
        'Convenient foods can still fit into balanced meals.',
      ],
      'ovulatory': [
        'Nutrition can vary widely between products.',
        'Some options are high in sodium or added sugar.',
        'Checking labels helps compare similar foods.',
        'Convenient foods can still fit into balanced meals.',
      ],
    },
    ways: [
      CycleFoodWay('Build a quinoa and vegetable bowl', '🥗', imageAsset: AppAssets.cycleSyncLimitAltGrainBowl),
      CycleFoodWay('Choose grilled chicken with vegetables', '🍗', imageAsset: AppAssets.cycleSyncLimitAltGrilledChickenVegetables),
      CycleFoodWay('Try lentil vegetable soup', '🍲', imageAsset: AppAssets.cycleSyncLimitAltLentilSoup),
    ],
  ),
  'fried foods': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Fried foods may feel heavy for some people during the menstrual phase; baked or grilled options are alternatives.',
      'follicular': 'Fried foods may feel heavy for some people during the follicular phase; baked or grilled options are alternatives.',
      'ovulatory': 'Fried foods may feel heavy for some people during the ovulatory phase; baked or grilled options are alternatives.',
      'luteal': 'Fried foods may feel heavy for some people during the luteal phase; baked or grilled options are alternatives.',
      'default': 'Fried foods can be higher in fat. Baked, grilled, or air-fried options are alternatives to try.',
    },
    nutrients: ['Higher fat', 'Fried preparation', 'Portion varies'],
    reasons: ['Heavy fats can slow digestion.', 'Some people find fried foods feel heavier.', 'Baking or grilling uses a different cooking method.', 'Pair with vegetables or another side you enjoy.'],
    phaseReasons: {
      'menstrual': [
        'Heavy fats can slow digestion.',
        'Some people find fried foods feel heavier.',
        'Baking or grilling uses a different cooking method.',
        'Pair with vegetables or another side you enjoy.',
      ],
      'follicular': [
        'Heavy fats can slow digestion.',
        'Some people find fried foods feel heavier.',
        'Baking or grilling uses a different cooking method.',
        'Pair with vegetables or another side you enjoy.',
      ],
      'ovulatory': [
        'Heavy fats can slow digestion.',
        'Some people find fried foods feel heavier.',
        'Baking or grilling uses a different cooking method.',
        'Pair with vegetables or another side you enjoy.',
      ],
    },
    ways: [
      CycleFoodWay('Baked sweet potato fries', '🍠', imageAsset: AppAssets.cycleSyncLimitAltSweetPotatoFries),
      CycleFoodWay('Grilled chicken with vegetables', '🍗', imageAsset: AppAssets.cycleSyncLimitAltGrilledChickenVegetables),
      CycleFoodWay('Air-fried potato wedges', '🥔', imageAsset: AppAssets.cycleSyncLimitAltAirFriedPotatoes),
    ],
  ),
  'sugary drinks': CycleFoodDetail(
    descriptions: {
      'menstrual': 'During your menstrual phase, water or unsweetened tea can be alternatives when you want something to sip.',
      'follicular': 'During your follicular phase, water or unsweetened tea can be alternatives when you want something to sip.',
      'ovulatory': 'During your ovulatory phase, water or unsweetened tea can be alternatives when you want something to sip.',
      'luteal': 'During your luteal phase, water or unsweetened tea can be alternatives when you want something to sip.',
      'default': 'Sweetened drinks can add sugar. Water, sparkling water, or unsweetened tea are alternatives.',
    },
    nutrients: ['Added sugar', 'Liquid sugars', 'Choose unsweetened'],
    reasons: [
      'Sweetened drinks can add sugar without much fiber.',
      'Drink choices vary in added sugar.',
      'Water and unsweetened tea are easy alternatives.',
      'Flavor water with citrus or mint if you prefer.',
    ],
    phaseReasons: {
      'menstrual': [
        'Sweetened drinks can add sugar without much fiber.',
        'Drink choices vary in added sugar.',
        'Water and unsweetened tea are easy alternatives.',
        'Flavor water with citrus or mint if you prefer.',
      ],
      'follicular': [
        'Sweetened drinks can add sugar without much fiber.',
        'Drink choices vary in added sugar.',
        'Water and unsweetened tea are easy alternatives.',
        'Flavor water with citrus or mint if you prefer.',
      ],
      'ovulatory': [
        'Sweetened drinks can add sugar without much fiber.',
        'Drink choices vary in added sugar.',
        'Water and unsweetened tea are easy alternatives.',
        'Flavor water with citrus or mint if you prefer.',
      ],
    },
    ways: [
      CycleFoodWay('Lemon and mint water', '🍋', imageAsset: AppAssets.cycleSyncLimitAltLemonMintWater),
      CycleFoodWay('Sparkling water with citrus', '🫧', imageAsset: AppAssets.cycleSyncLimitAltSparklingCitrusWater),
      CycleFoodWay('Unsweetened iced tea', '🧊', imageAsset: AppAssets.cycleSyncLimitAltUnsweetenedIcedTea),
    ],
  ),
  'processed snacks': CycleFoodDetail(
    descriptions: {
      'menstrual': 'During your menstrual phase, fruit with nut butter or hummus with vegetables can be satisfying alternatives.',
      'follicular': 'During your follicular phase, fruit with nut butter or hummus with vegetables can be satisfying alternatives.',
      'ovulatory': 'During your ovulatory phase, fruit with nut butter or hummus with vegetables can be satisfying alternatives.',
      'luteal': 'During your luteal phase, fruit with nut butter or hummus with vegetables can be satisfying alternatives.',
      'default': 'Packaged snacks vary in sodium, fiber, and added sugar. Fruit, hummus, or popcorn are alternatives to try.',
    },
    nutrients: ['Sodium varies', 'Fiber varies', 'Check label'],
    reasons: [
      'Packaged snacks can vary in sodium and fiber.',
      'Some options contain refined grains or added sugar.',
      'Fruit or vegetables add variety to snack time.',
      'Check labels to compare products you enjoy.',
    ],
    phaseReasons: {
      'menstrual': [
        'Packaged snacks can vary in sodium and fiber.',
        'Some options contain refined grains or added sugar.',
        'Fruit or vegetables add variety to snack time.',
        'Check labels to compare products you enjoy.',
      ],
      'follicular': [
        'Packaged snacks can vary in sodium and fiber.',
        'Some options contain refined grains or added sugar.',
        'Fruit or vegetables add variety to snack time.',
        'Check labels to compare products you enjoy.',
      ],
      'ovulatory': [
        'Packaged snacks can vary in sodium and fiber.',
        'Some options contain refined grains or added sugar.',
        'Fruit or vegetables add variety to snack time.',
        'Check labels to compare products you enjoy.',
      ],
    },
    ways: [
      CycleFoodWay('Apple slices with almond butter', '🍎', imageAsset: AppAssets.cycleSyncLimitAltAppleAlmondButter),
      CycleFoodWay('Hummus with cucumber and carrots', '🥕', imageAsset: AppAssets.cycleSyncLimitAltHummusVegetables),
      CycleFoodWay('Air-popped popcorn', '🍿', imageAsset: AppAssets.cycleSyncLimitAltAirPoppedPopcorn),
    ],
  ),
  'large portions': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Appetite can vary during the menstrual phase. Start with a comfortable serving and adjust to your hunger.',
      'follicular': 'Appetite can vary during the follicular phase. Start with a comfortable serving and adjust to your hunger.',
      'ovulatory': 'Appetite can vary during the ovulatory phase. Start with a comfortable serving and adjust to your hunger.',
      'luteal': 'Appetite can vary during the luteal phase. Start with a comfortable serving and adjust to your hunger.',
      'default': 'Portion needs differ. Start with an amount that feels comfortable and have more if you are still hungry.',
    },
    nutrients: ['Portion varies', 'Balance matters', 'Listen to hunger'],
    reasons: [
      'A large serving may feel uncomfortable for some people.',
      'Appetite and serving needs differ from day to day.',
      'A balanced plate can include foods you enjoy.',
      'Add more if you are still hungry; there is no single right portion.',
    ],
    phaseReasons: {
      'menstrual': [
        'A large serving may feel uncomfortable for some people.',
        'Appetite and serving needs differ from day to day.',
        'A balanced plate can include foods you enjoy.',
        'Add more if you are still hungry; there is no single right portion.',
      ],
      'follicular': [
        'A large serving may feel uncomfortable for some people.',
        'Appetite and serving needs differ from day to day.',
        'A balanced plate can include foods you enjoy.',
        'Add more if you are still hungry; there is no single right portion.',
      ],
      'ovulatory': [
        'A large serving may feel uncomfortable for some people.',
        'Appetite and serving needs differ from day to day.',
        'A balanced plate can include foods you enjoy.',
        'Add more if you are still hungry; there is no single right portion.',
      ],
    },
    ways: [
      CycleFoodWay('A balanced plate with vegetables', '🍽️', imageAsset: AppAssets.cycleSyncLimitAltBalancedSmallPlate),
      CycleFoodWay('Salmon with grains and greens', '🐟', imageAsset: AppAssets.cycleSyncLimitAltBalancedSalmonBowl),
      CycleFoodWay('Beans with leafy greens', '🥬', imageAsset: AppAssets.cycleSyncLimitAltBeansGreens),
    ],
  ),
  'sweet snacks': CycleFoodDetail(
    descriptions: {
      'menstrual': 'Sweet cravings can vary during the menstrual phase. Fruit with yogurt or nut butter is another snack to try.',
      'follicular': 'Sweet cravings can vary during the follicular phase. Fruit with yogurt or nut butter is another snack to try.',
      'ovulatory': 'Sweet cravings can vary during the ovulatory phase. Fruit with yogurt or nut butter is another snack to try.',
      'luteal': 'Sweet cravings can vary during the luteal phase. Fruit with yogurt or nut butter is another snack to try.',
      'default': 'Sweet snacks can contain added sugar. Fruit, yogurt, or dark chocolate are alternatives to consider.',
    },
    nutrients: ['Added sugar varies', 'Refined carbs', 'Fiber varies'],
    reasons: [
      'Sweet snacks vary in added sugar and fiber.',
      'Pairing fruit with yogurt or nuts adds variety.',
      'Dark chocolate can be enjoyed in a small portion if you like it.',
      'No food needs to be completely off limits.',
    ],
    phaseReasons: {
      'menstrual': [
        'Sweet snacks vary in added sugar and fiber.',
        'Pairing fruit with yogurt or nuts adds variety.',
        'Dark chocolate can be enjoyed in a small portion if you like it.',
        'No food needs to be completely off limits.',
      ],
      'follicular': [
        'Sweet snacks vary in added sugar and fiber.',
        'Pairing fruit with yogurt or nuts adds variety.',
        'Dark chocolate can be enjoyed in a small portion if you like it.',
        'No food needs to be completely off limits.',
      ],
      'ovulatory': [
        'Sweet snacks vary in added sugar and fiber.',
        'Pairing fruit with yogurt or nuts adds variety.',
        'Dark chocolate can be enjoyed in a small portion if you like it.',
        'No food needs to be completely off limits.',
      ],
    },
    ways: [
      CycleFoodWay('Greek yogurt with berries', '🫐', imageAsset: AppAssets.cycleSyncLimitAltGreekYogurtBerries),
      CycleFoodWay('Dark chocolate with strawberries', '🍓', imageAsset: AppAssets.cycleSyncLimitAltDarkChocolateStrawberries),
      CycleFoodWay('Banana with plain yogurt', '🍌', imageAsset: AppAssets.cycleSyncLimitAltBananaYogurt),
    ],
  ),
  'salty snacks': CycleFoodDetail(
    descriptions: {
      'menstrual': 'During your menstrual phase, unsalted nuts or vegetables with dip are alternatives to salty packaged snacks.',
      'follicular': 'During your follicular phase, unsalted nuts or vegetables with dip are alternatives to salty packaged snacks.',
      'ovulatory': 'During your ovulatory phase, unsalted nuts or vegetables with dip are alternatives to salty packaged snacks.',
      'luteal': 'During your luteal phase, unsalted nuts or vegetables with dip are alternatives to salty packaged snacks.',
      'default': 'Salty snacks can be high in sodium. Check labels and try unsalted nuts or vegetables with dip.',
    },
    nutrients: ['Sodium varies', 'Added salt', 'Check label'],
    reasons: [
      'Packaged salty snacks can be high in sodium.',
      'Sodium content varies between brands and serving sizes.',
      'Unsalted nuts or vegetables with dip are alternatives.',
      'Compare labels to find an option that suits you.',
    ],
    phaseReasons: {
      'menstrual': [
        'Packaged salty snacks can be high in sodium.',
        'Sodium content varies between brands and serving sizes.',
        'Unsalted nuts or vegetables with dip are alternatives.',
        'Compare labels to find an option that suits you.',
      ],
      'follicular': [
        'Packaged salty snacks can be high in sodium.',
        'Sodium content varies between brands and serving sizes.',
        'Unsalted nuts or vegetables with dip are alternatives.',
        'Compare labels to find an option that suits you.',
      ],
      'ovulatory': [
        'Packaged salty snacks can be high in sodium.',
        'Sodium content varies between brands and serving sizes.',
        'Unsalted nuts or vegetables with dip are alternatives.',
        'Compare labels to find an option that suits you.',
      ],
    },
    ways: [
      CycleFoodWay('Unsalted mixed nuts', '🥜', imageAsset: AppAssets.cycleSyncLimitAltUnsaltedNuts),
      CycleFoodWay('Air-popped popcorn with herbs', '🍿', imageAsset: AppAssets.cycleSyncLimitAltHerbPopcorn),
      CycleFoodWay('Vegetable sticks with yogurt dip', '🥒', imageAsset: AppAssets.cycleSyncLimitAltYogurtVegetableDip),
    ],
  ),
};

const Map<String, String> _cycleSyncFoodImageAssets = {
  'berries': AppAssets.cycleSyncFoodBerries,
  'beans': AppAssets.cycleSyncFoodBeansAndLentils,
  'lentils': AppAssets.cycleSyncFoodBeansAndLentils,
  'whole grains': AppAssets.cycleSyncFoodWholeGrains,
  'oats': AppAssets.cycleSyncFoodWholeGrains,
  'leafy greens': AppAssets.cycleSyncFoodLeafyGreens,
  'spinach': AppAssets.cycleSyncFoodLeafyGreens,
  'salmon': AppAssets.cycleSyncFoodSalmon,
  'sweet potato': AppAssets.cycleSyncFoodSweetPotato,
  'broccoli': AppAssets.cycleSyncFoodBroccoli,
  'water': AppAssets.cycleSyncFoodWater,
  'banana': AppAssets.cycleSyncFoodBanana,
  'eggs': AppAssets.cycleSyncFoodEggs,
  'sugary drinks': AppAssets.cycleSyncFoodSugaryDrinks,
  'fried foods': AppAssets.cycleSyncFoodFriedFoods,
  'packaged snacks': AppAssets.cycleSyncFoodPackagedSnacks,
  'fast food': AppAssets.cycleSyncFoodFastFood,
  'large portions': AppAssets.cycleSyncFoodLargePortions,
  'sugary snacks': AppAssets.cycleSyncFoodSugarySnacks,
  'salty snacks': AppAssets.cycleSyncFoodSaltySnacks,
};

int cyclePhaseIndex(String? phase) {
  final value = phase?.toLowerCase() ?? '';
  if (value.contains('follicular')) return 1;
  if (value.contains('ovulat')) return 2;
  if (value.contains('luteal')) return 3;
  return 0;
}

CyclePhaseGuidance cycleGuidanceFor(int index) {
  const benefits = [
    CycleBenefit('Gentle\nnourishment', AppIcons.heart, Color(0xFFE84B83), Color(0xFFFFF0F4)),
    CycleBenefit('Energy\nsupport', AppIcons.zap, Color(0xFFECA51A), Color(0xFFFFF7E8)),
    CycleBenefit('Everyday\nfocus', AppIcons.brain, Color(0xFF29A66A), Color(0xFFECF9F3)),
    CycleBenefit('Strength\nsupport', AppIcons.dumbbell, Color(0xFF8060DF), Color(0xFFF3F0FF)),
  ];

  switch (index) {
    case -1:
      return const CyclePhaseGuidance(
        phase: 'Choose your cycle phase',
        description: 'Select a phase in your profile to see food guidance tailored to that part of your cycle.',
        benefits: benefits,
        symptoms: [],
        focus: [
          CycleGuidanceItem('Balanced meals', 'Include a mix of foods that work for you.', AppIcons.salad, Color(0xFF24A568)),
          CycleGuidanceItem('Protein', 'Add a satisfying source to meals.', AppIcons.beef, Color(0xFFE84B83)),
          CycleGuidanceItem('Fiber-rich plants', 'Add fruits, vegetables, beans, or grains.', AppIcons.leaf, Color(0xFF24A568)),
        ],
        include: [
          CycleFoodItem('Berries', 'Antioxidants and fiber with natural sweetness', '🫐', imageKey: 'berries'),
          CycleFoodItem('Beans', 'Plant protein and fiber that keep you full', '🫘', imageKey: 'beans'),
          CycleFoodItem('Oats', 'Slow-digesting carbs for steady energy', '🌾', imageKey: 'whole grains'),
          CycleFoodItem('Leafy greens', 'Iron, folate and magnesium in every bite', '🥬', imageKey: 'leafy greens'),
        ],
        limit: [
          CycleFoodItem('Ultra-processed', 'Often high in salt, sugar and additives', '🍔', imageKey: 'fast food'),
          CycleFoodItem('Sugary drinks', 'Quick sugar spike, then an energy dip', '🥤'),
          CycleFoodItem('Fried foods', 'Heavy fats can slow digestion', '🍟'),
          CycleFoodItem('Processed snacks', 'Salt and refined carbs may add to bloating', '🥨', imageKey: 'packaged snacks'),
        ],
      );
    case 1:
      return const CyclePhaseGuidance(
        phase: AppStrings.phaseFollicular,
        description: 'You may notice changes in energy, mood, or appetite during this phase.',
        benefits: [
          CycleBenefit('Balanced\nmeals', AppIcons.salad, Color(0xFFECA51A), Color(0xFFFFF7E8)),
          CycleBenefit('Protein\noptions', AppIcons.beef, Color(0xFF29A66A), Color(0xFFECF9F3)),
          CycleBenefit('Colorful\nplants', AppIcons.leaf, Color(0xFFE84B83), Color(0xFFFFF0F4)),
          CycleBenefit('Whole\ngrains', AppIcons.wheat, Color(0xFF8060DF), Color(0xFFF3F0FF)),
        ],
        symptoms: [
          CycleSymptom('Energy shifts', AppIcons.zap),
          CycleSymptom('Mood changes', AppIcons.smile),
          CycleSymptom('Appetite shifts', AppIcons.utensils),
          CycleSymptom('Clearer discharge', AppIcons.droplet),
        ],
        focus: [
          CycleGuidanceItem('Protein', 'Pair eggs, beans, or fish with meals for balance.', AppIcons.beef, Color(0xFFE84B83)),
          CycleGuidanceItem('Fruits and veggies', 'Add color and variety to your plate.', AppIcons.leaf, Color(0xFF24A568)),
          CycleGuidanceItem('Whole grains', 'Oats and whole grains add filling fiber.', AppIcons.wheat, Color(0xFFE5A51D)),
        ],
        include: [
          CycleFoodItem('Berries', 'Antioxidants and fiber with natural sweetness', '🫐', imageKey: 'berries'),
          CycleFoodItem('Salmon', 'Protein and omega-3 fats', '🐟'),
          CycleFoodItem('Sweet potatoes', 'Fiber and carbohydrates', '🍠', imageKey: 'sweet potato'),
          CycleFoodItem('Leafy greens', 'Iron, folate and magnesium in every bite', '🥬', imageKey: 'leafy greens'),
        ],
        limit: [
          CycleFoodItem('Ultra-processed', 'Often high in salt, sugar and additives', '🍔', imageKey: 'fast food'),
          CycleFoodItem('Sugary drinks', 'Quick sugar spike, then an energy dip', '🥤'),
          CycleFoodItem('Fried foods', 'Heavy fats can slow digestion', '🍟'),
          CycleFoodItem('Processed snacks', 'Salt and refined carbs may add to bloating', '🥨', imageKey: 'packaged snacks'),
        ],
      );
    case 2:
      return const CyclePhaseGuidance(
        phase: AppStrings.phaseOvulatory,
        description: 'You may notice changes in discharge, mild pelvic discomfort, or bloating during this phase.',
        benefits: [
          CycleBenefit('Balanced\nplate', AppIcons.salad, Color(0xFFECA51A), Color(0xFFFFF7E8)),
          CycleBenefit('Fiber-rich\nplants', AppIcons.leaf, Color(0xFF29A66A), Color(0xFFECF9F3)),
          CycleBenefit('Protein\noptions', AppIcons.beef, Color(0xFFE84B83), Color(0xFFFFF0F4)),
          CycleBenefit('Hydration', AppIcons.droplet, Color(0xFF8060DF), Color(0xFFF3F0FF)),
        ],
        symptoms: [
          CycleSymptom('Mild pelvic ache', AppIcons.activity),
          CycleSymptom('Clear discharge', AppIcons.droplet),
          CycleSymptom('Bloating', AppIcons.wind),
          CycleSymptom('Breast tenderness', AppIcons.heartPulse),
        ],
        focus: [
          CycleGuidanceItem('Fiber-rich plants', 'Fruits, veggies, beans, and grains add filling fiber.', AppIcons.leaf, Color(0xFF24A568)),
          CycleGuidanceItem('Protein', 'Pair with meals and snacks for balance.', AppIcons.beef, Color(0xFFE84B83)),
          CycleGuidanceItem('Hydration', 'Keep water nearby and drink to thirst.', AppIcons.droplet, Color(0xFF4B87D8)),
        ],
        include: [
          CycleFoodItem('Berries', 'Antioxidants and fiber with natural sweetness', '🫐', imageKey: 'berries'),
          CycleFoodItem('Beans', 'Plant protein, fiber, and folate', '🫘', imageKey: 'beans'),
          CycleFoodItem('Broccoli', 'Fiber, vitamin C and folate', '🥦'),
          CycleFoodItem('Water', 'Hydration without the sugar spike', '💧'),
        ],
        limit: [
          CycleFoodItem('Sugary drinks', 'Quick sugar spike, then an energy dip', '🥤'),
          CycleFoodItem('Fried foods', 'Heavy fats can slow digestion', '🍟'),
          CycleFoodItem('Processed snacks', 'Salt and refined carbs may add to bloating', '🥨', imageKey: 'packaged snacks'),
          CycleFoodItem('Large portions', 'Choose a serving that feels comfortable', '🍽️'),
        ],
      );
    case 3:
      return const CyclePhaseGuidance(
        phase: AppStrings.phaseLuteal,
        description: 'You may notice more cravings, bloating, and lower energy during this phase.',
        benefits: benefits,
        symptoms: [
          CycleSymptom('More cravings', AppIcons.utensils),
          CycleSymptom('Bloating', AppIcons.wind),
          CycleSymptom('Lower energy', AppIcons.batteryLow),
          CycleSymptom('Mood changes', AppIcons.smile),
        ],
        focus: [
          CycleGuidanceItem('Complex carbs', 'Oats and whole grains add filling fiber.', AppIcons.wheat, Color(0xFFE5A51D)),
          CycleGuidanceItem('Protein', 'Pair with meals and snacks for balance.', AppIcons.beef, Color(0xFFE84B83)),
          CycleGuidanceItem('Fruits and veggies', 'Add color and variety to your plate.', AppIcons.leaf, Color(0xFF24A568)),
        ],
        include: [
          CycleFoodItem('Oats', 'Slow-digesting carbs that help curb cravings', '🥣', imageKey: 'oats'),
          CycleFoodItem('Banana', 'Potassium and gentle fiber', '🍌'),
          CycleFoodItem('Lentils', 'Iron, protein and fiber', '🫘'),
          CycleFoodItem('Leafy greens', 'Iron, folate and magnesium in every bite', '🥬', imageKey: 'leafy greens'),
        ],
        limit: [
          CycleFoodItem('Sweet snacks', 'Sugar highs are often followed by crashes', '🍬', imageKey: 'sugary snacks'),
          CycleFoodItem('Sugary drinks', 'Quick sugar spike, then an energy dip', '🥤'),
          CycleFoodItem('Ultra-processed', 'Often high in salt, sugar and additives', '🍔', imageKey: 'fast food'),
          CycleFoodItem('Salty snacks', 'High sodium may worsen water retention', '🥨', imageKey: 'salty snacks'),
        ],
      );
    default:
      return const CyclePhaseGuidance(
        phase: AppStrings.phaseMenstrual,
        description: 'You may notice cramps, lower energy, or changes in mood during this phase.',
        benefits: [
          CycleBenefit('Gentle\nnourishment', AppIcons.heart, Color(0xFFE84B83), Color(0xFFFFF0F4)),
          CycleBenefit('Iron-rich\noptions', AppIcons.leaf, Color(0xFF29A66A), Color(0xFFECF9F3)),
          CycleBenefit('Protein\nchoices', AppIcons.beef, Color(0xFFECA51A), Color(0xFFFFF7E8)),
          CycleBenefit('Hydration', AppIcons.droplet, Color(0xFF8060DF), Color(0xFFF3F0FF)),
        ],
        symptoms: [CycleSymptom('Cramps', AppIcons.activity), CycleSymptom('Low energy', AppIcons.batteryLow), CycleSymptom('Headaches', AppIcons.brain), CycleSymptom('Mood changes', AppIcons.smile)],
        focus: [
          CycleGuidanceItem('Iron-containing foods', 'Lentils and beans add filling plant-based iron.', AppIcons.leaf, Color(0xFF24A568)),
          CycleGuidanceItem('Protein', 'Pair with meals and snacks for balance.', AppIcons.beef, Color(0xFFE84B83)),
          CycleGuidanceItem('Hydration', 'Keep water nearby and drink to thirst.', AppIcons.droplet, Color(0xFF4B87D8)),
        ],
        include: [
          CycleFoodItem('Lentils', 'Iron, protein and fiber', '🫘'),
          CycleFoodItem('Leafy greens', 'Iron, folate and magnesium in every bite', '🥬', imageKey: 'leafy greens'),
          CycleFoodItem('Eggs', 'Protein, choline, and vitamin B12', '🥚'),
          CycleFoodItem('Berries', 'Antioxidants and fiber with natural sweetness', '🫐', imageKey: 'berries'),
        ],
        limit: [
          CycleFoodItem('Salty snacks', 'High sodium may worsen water retention', '🥨', imageKey: 'salty snacks'),
          CycleFoodItem('Sugary drinks', 'Quick sugar spike, then an energy dip', '🥤'),
          CycleFoodItem('Fried foods', 'Heavy fats can slow digestion', '🍟'),
          CycleFoodItem('Processed snacks', 'Salt and refined carbs may add to bloating', '🍿', imageKey: 'packaged snacks'),
        ],
      );
  }
}

CycleFoodDetail? cycleFoodDetailFor(String foodName, {bool isLimit = false}) {
  final details = isLimit ? _cycleFoodLimitDetails : _cycleFoodDetails;
  return details[foodName.trim().toLowerCase()];
}
