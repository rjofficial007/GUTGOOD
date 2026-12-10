import 'package:gutgood/core/ai/classification/explicit_symptom_report_detector.dart';
import 'package:gutgood/core/ai/protocol/ai_constants.dart';

/// Resolves only explicit, high-confidence intents without a model request.
/// Ambiguous or context-dependent messages return null so the AI classifier
/// can use the recent conversation to decide.
class LocalIntentClassifier {
  LocalIntentClassifier._();

  static const _knownMessageIntents = <String, String>{
    'why am i bloated': UserIntent.symptomAnalysis,
    'why am i bloating': UserIntent.symptomAnalysis,
    'is this good for my gut': UserIntent.healthAssessment,
    'is this healthy': UserIntent.healthAssessment,
    'what should i eat next': UserIntent.mealPlanning,
    'is this good for my skin': UserIntent.healthAssessment,
    'what can i eat on my period': UserIntent.mealPlanning,
    'rate my meal': UserIntent.mealRating,
    'show me a swap': UserIntent.swapRequest,
    'explain these ingredients': UserIntent.ingredientAnalysis,
    'what should i order here': UserIntent.menuRecommendation,
    // Auto-filled prompts for gallery uploads and SuperScanner modes.
    'what am i getting from this': UserIntent.completeAnalysis,
    'what do you think of this meal': UserIntent.completeAnalysis,
    'perform a deep audit of these ingredients': UserIntent.ingredientAnalysis,
  };

  static String? classify(String userText, {bool allowWeightGoal = true}) {
    final message = userText.toLowerCase().replaceAll(RegExp('[’`´]'), "'").replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
    if (message.isEmpty) return null;

    // These are fixed in-app chips or auto-filled attachment prompts, so their
    // route is known without asking the AI intent classifier.
    final knownIntent = _knownMessageIntents[message];
    if (knownIntent != null) return knownIntent;

    bool matches(String pattern) => RegExp(pattern).hasMatch(message);

    // Keep explicit full-analysis phrases above narrower content questions.
    if (matches(r'\bwhat am i getting (?:from|out of) this\b') ||
        matches(r'\bwhat do you think of this (?:meal|food)\b') ||
        matches(r'\b(?:tell me everything|full analysis|full breakdown|complete breakdown)\b')) {
      return UserIntent.completeAnalysis;
    }

    if (matches(r'\b(?:rate|score) (?:my|this|the) (?:meal|food|lunch|dinner|breakfast)\b') || matches(r'\bhow did i do\b') || matches(r'\bgive (?:this|it) a score\b')) {
      return UserIntent.mealRating;
    }

    if (matches(r'\b(?:swap|alternative|replacement|substitute)\b') || matches(r'\bwhat can i replace\b') || matches(r'\bshow me a swap\b')) {
      return UserIntent.swapRequest;
    }

    if (matches(r'\b(?:is|does) this (?:healthy|balanced|good for me|okay for me|ok for me)\b') || matches(r'\bis this good for my (?:gut|skin)\b')) {
      return UserIntent.healthAssessment;
    }

    if (matches(r'\b(?:ingredients?|additives?|allergens?)\b') || matches(r'\bwhat is in this\b')) {
      return UserIntent.ingredientAnalysis;
    }

    if (matches(r'\b(?:calories?|protein|fiber|fibre|carbs?|carbohydrates|sugar|macros?|nutrition facts)\b')) {
      return UserIntent.nutritionAnalysis;
    }

    if (matches(r'\b(?:compare|compared with|versus|vs)\b') || matches(r'\bwhich (?:one|option|meal|food) is better\b')) {
      return UserIntent.nutritionComparison;
    }

    if (matches(r'\bwhat should i order\b') || matches(r'\brecommend (?:something|a meal|a dish) from (?:this|the) menu\b')) {
      return UserIntent.menuRecommendation;
    }

    if (matches(r'\b(?:meal plan|plan my meals|plan meals for)\b') || matches(r'\bwhat (?:can|should) i eat (?:on|during|for) my period\b')) {
      return UserIntent.mealPlanning;
    }

    // This selects the existing symptom-focused response prompt only. Chat
    // journal records are created exclusively from AI-structured symptom data
    // in ProcessChatTagUseCase and validated at the persistence boundary.
    if (ExplicitSymptomReportDetector.hasExplicitReport(userText)) {
      return UserIntent.symptomAnalysis;
    }

    if (matches(r'\b(?:how can i improve|what should i change|make this healthier|improve this meal)\b')) {
      return UserIntent.improvementRequest;
    }

    if (matches(r'\b(?:i feel|i am feeling|i m feeling|i have|i ve been feeling)\b') &&
        matches(r'\b(?:bloat(?:ed|ing)?|gas|nausea|cramp(?:s|ing)?|diarrhea|constipation|reflux|heartburn|stomach pain)\b')) {
      return UserIntent.symptomAnalysis;
    }

    if (matches(r'\b(?:what is this|what food is this|identify this (?:food|meal|dish))\b')) {
      return UserIntent.mealRecognition;
    }

    // Weight-goal questions are conversational coaching requests, not food
    // scans. Keep this text-only route separate so numbers such as a current
    // and target weight cannot fall through to COMPLETE_ANALYSIS and produce
    // a scan/meal data block. Image turns opt out and retain their scan intent.
    if (allowWeightGoal && _isWeightGoalMessage(message)) {
      return UserIntent.weightSupport;
    }

    if (matches(r'^(?:hi|hello|hey)(?: there)?$') || matches(r'^good (?:morning|afternoon|evening)$')) {
      return UserIntent.generalChat;
    }

    return null;
  }

  static bool _isWeightGoalMessage(String normalizedMessage) {
    if (RegExp(r'\b(?:weight loss|weight management|weight goal|target weight|goal weight|lose weight|losing weight|gain weight|weight gain)\b').hasMatch(normalizedMessage)) {
      return true;
    }

    // Users commonly describe a goal as a current-to-target range without
    // saying "weight loss", e.g. "Would this fit my goal of going from 80 kg
    // to 70 kg?" Keep these hypothetical food-fit questions conversational
    // so they cannot be mistaken for a meal the user ate or a scan to save.
    if (RegExp(
      r'\b(?:my|the|a)\s+(?:weight\s+)?(?:goal|target)\b.{0,50}\b(?:going|go|move|moving|drop|dropping|lose|losing|reduce|reducing)\s+from\s+\d{2,3}(?:\s+(?:lb|lbs|pound|pounds|kg|kgs|kilogram|kilograms))?\s+to\s+\d{2,3}(?:\s+(?:lb|lbs|pound|pounds|kg|kgs|kilogram|kilograms))?\b',
    ).hasMatch(normalizedMessage)) {
      return true;
    }

    // The user may state a current and target weight without units, e.g.
    // "I'm 229.0 trying to get 210.0". Punctuation is normalized above, so
    // decimal fractions appear as a second numeric token.
    return RegExp(
      r'\b(?:i am|i m|im)\s+\d{2,3}(?:\s+\d{1,2})?(?:\s+(?:lb|lbs|pound|pounds|kg|kgs|kilogram|kilograms))?\s+(?:(?:and|now)\s+)?(?:i m\s+)?(?:trying to|want to|hoping to|looking to)\s+(?:get(?: to)?|reach|lose|drop|weigh)\s+\d{2,3}(?:\s+\d{1,2})?\b',
    ).hasMatch(normalizedMessage);
  }
}
