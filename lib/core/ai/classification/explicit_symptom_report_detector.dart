/// Detects symptoms a user directly reports in the latest Chat message.
///
/// This is deliberately narrower than general symptom keyword matching: a
/// symptom is captured only from first-person reporting language, a direct
/// body-part statement, or a message containing only the symptom name. AI
/// analysis text must never create a user-reported record by itself.
class ExplicitSymptomReport {
  const ExplicitSymptomReport({
    required this.symptom,
    required this.family,
    this.sleep,
  });

  final String symptom;
  final String family;
  final String? sleep;
}

class ExplicitSymptomReportDetector {
  ExplicitSymptomReportDetector._();

  static const _definitions =
      <({String symptom, String family, List<String> aliases, String? sleep})>[
        (
          symptom: 'Energetic',
          family: 'energy-high',
          aliases: ['energetic', 'energized', 'high energy', 'focused'],
          sleep: null,
        ),
        (
          symptom: 'Fatigue',
          family: 'energy-low',
          aliases: [
            'fatigue',
            'tired',
            'exhausted',
            'sleepy',
            'drowsy',
            'groggy',
            'low energy',
            'energy drop',
            'sluggish',
            'brain fog',
          ],
          sleep: null,
        ),
        (
          symptom: 'Brain Fog',
          family: 'brain-fog',
          aliases: ['brain fog', 'difficulty concentrating', 'trouble concentrating'],
          sleep: null,
        ),
        (
          symptom: 'Bloating',
          family: 'bloating',
          aliases: ['bloat', 'bloated', 'bloating'],
          sleep: null,
        ),
        (
          symptom: 'Headache',
          family: 'headache',
          aliases: ['headache', 'headaches', 'head pain'],
          sleep: null,
        ),
        (
          symptom: 'Migraine',
          family: 'migraine',
          aliases: ['migraine', 'migraines'],
          sleep: null,
        ),
        (
          symptom: 'Ear Pain',
          family: 'ear-pain',
          aliases: ['earache', 'ear pain', 'my ear hurts', 'my ear aches'],
          sleep: null,
        ),
        (
          symptom: 'Tooth Pain',
          family: 'tooth-pain',
          aliases: ['toothache', 'tooth pain', 'dental pain', 'my tooth hurts'],
          sleep: null,
        ),
        (
          symptom: 'Dizziness',
          family: 'dizziness',
          aliases: [
            'dizzy',
            'dizziness',
            'lightheaded',
            'light headed',
            'vertigo',
            'room spinning',
          ],
          sleep: null,
        ),
        (
          symptom: 'Weakness',
          family: 'weakness',
          aliases: ['weak', 'weakness', 'muscle weakness'],
          sleep: null,
        ),
        (
          symptom: 'Numbness',
          family: 'numbness',
          aliases: ['numb', 'numbness'],
          sleep: null,
        ),
        (
          symptom: 'Tingling',
          family: 'tingling',
          aliases: ['tingling', 'pins and needles'],
          sleep: null,
        ),
        (
          symptom: 'Muscle Pain',
          family: 'muscle-pain',
          aliases: [
            'muscle pain',
            'muscle ache',
            'muscle aches',
            'my muscles hurt',
            'my muscles ache',
            'my muscles feel sore',
            'sore muscles',
            'muscle soreness',
            'body ache',
            'body aches',
          ],
          sleep: null,
        ),
        (
          symptom: 'Joint Pain',
          family: 'joint-pain',
          aliases: [
            'joint pain',
            'joint ache',
            'joint aches',
            'sore joints',
            'my joints hurt',
            'my joints ache',
            'my joints feel sore',
          ],
          sleep: null,
        ),
        (
          symptom: 'Back Pain',
          family: 'back-pain',
          aliases: [
            'back pain',
            'backache',
            'lower back pain',
            'my back hurts',
            'my back aches',
            'my back is sore',
          ],
          sleep: null,
        ),
        (
          symptom: 'Neck Pain',
          family: 'neck-pain',
          aliases: [
            'neck pain',
            'stiff neck',
            'my neck hurts',
            'my neck aches',
            'my neck is stiff',
            'my neck feels stiff',
          ],
          sleep: null,
        ),
        (
          symptom: 'Gas',
          family: 'gas',
          aliases: ['gas', 'gassy', 'flatulence'],
          sleep: null,
        ),
        (
          symptom: 'Nausea',
          family: 'nausea',
          aliases: [
            'nausea',
            'nauseous',
            'queasy',
            'sick to my stomach',
            'feel like throwing up',
          ],
          sleep: null,
        ),
        (
          symptom: 'Vomiting',
          family: 'vomiting',
          aliases: ['vomit', 'vomiting', 'throwing up', 'threw up', 'puking'],
          sleep: null,
        ),
        (
          symptom: 'Belching',
          family: 'belching',
          aliases: ['burping', 'belching', 'burps'],
          sleep: null,
        ),
        (
          symptom: 'Cramps',
          family: 'cramps',
          aliases: [
            'cramp',
            'cramps',
            'cramping',
            'abdominal cramps',
            'period cramps',
            'menstrual cramps',
          ],
          sleep: null,
        ),
        (
          symptom: 'Heartburn',
          family: 'heartburn',
          aliases: ['heartburn', 'acid reflux', 'reflux'],
          sleep: null,
        ),
        (
          symptom: 'Indigestion',
          family: 'indigestion',
          aliases: ['indigestion', 'upset stomach'],
          sleep: null,
        ),
        (
          symptom: 'Constipation',
          family: 'constipation',
          aliases: ['constipation', 'constipated'],
          sleep: null,
        ),
        (
          symptom: 'Diarrhea',
          family: 'diarrhea',
          aliases: [
            'diarrhea',
            'diarrhoea',
            'loose stools',
            'watery stool',
            'watery stools',
            'loose bowel movements',
          ],
          sleep: null,
        ),
        (
          symptom: 'Abdominal Pain',
          family: 'abdominal-pain',
          aliases: [
            'stomach pain',
            'stomach ache',
            'stomachache',
            'abdominal pain',
            'belly pain',
            'my stomach hurts',
            'my stomach aches',
            'my stomach feels upset',
            'my belly hurts',
            'my abdomen hurts',
            'my head is pounding',
          ],
          sleep: null,
        ),
        (
          symptom: 'Appetite Loss',
          family: 'appetite-loss',
          aliases: [
            'loss of appetite',
            'no appetite',
            'reduced appetite',
            'lack of appetite',
          ],
          sleep: null,
        ),
        (
          symptom: 'Thirst',
          family: 'thirst',
          aliases: ['thirsty', 'excessive thirst'],
          sleep: null,
        ),
        (
          symptom: 'Dry Mouth',
          family: 'dry-mouth',
          aliases: ['dry mouth', 'mouth feels dry'],
          sleep: null,
        ),
        (
          symptom: 'Swelling',
          family: 'swelling',
          aliases: ['swelling', 'swollen', 'water retention'],
          sleep: null,
        ),
        (
          symptom: 'Fever',
          family: 'fever',
          aliases: ['fever', 'feverish', 'high temperature'],
          sleep: null,
        ),
        (
          symptom: 'Chills',
          family: 'chills',
          aliases: ['chills', 'shivering'],
          sleep: null,
        ),
        (
          symptom: 'Cough',
          family: 'cough',
          aliases: ['cough', 'coughing'],
          sleep: null,
        ),
        (
          symptom: 'Sore Throat',
          family: 'sore-throat',
          aliases: [
            'sore throat',
            'throat pain',
            'my throat hurts',
            'my throat is sore',
          ],
          sleep: null,
        ),
        (
          symptom: 'Nasal Congestion',
          family: 'nasal-congestion',
          aliases: [
            'congestion',
            'nasal congestion',
            'stuffy nose',
            'blocked nose',
            'my nose is stuffy',
          ],
          sleep: null,
        ),
        (
          symptom: 'Sinus Pressure',
          family: 'sinus-pressure',
          aliases: ['sinus pressure', 'sinus pain', 'sinus headache'],
          sleep: null,
        ),
        (
          symptom: 'Sneezing',
          family: 'sneezing',
          aliases: ['sneezing', 'sneeze', 'sneezes'],
          sleep: null,
        ),
        (
          symptom: 'Runny Nose',
          family: 'runny-nose',
          aliases: ['runny nose', 'my nose is running'],
          sleep: null,
        ),
        (
          symptom: 'Shortness of Breath',
          family: 'shortness-of-breath',
          aliases: [
            'shortness of breath',
            'short of breath',
            'breathless',
            'trouble breathing',
            'difficulty breathing',
            'can’t catch my breath',
            "can't catch my breath",
          ],
          sleep: null,
        ),
        (
          symptom: 'Chest Pain',
          family: 'chest-pain',
          aliases: [
            'chest pain',
            'chest tightness',
            'my chest hurts',
            'my chest feels tight',
          ],
          sleep: null,
        ),
        (
          symptom: 'Palpitations',
          family: 'palpitations',
          aliases: [
            'palpitations',
            'heart racing',
            'racing heart',
            'heart pounding',
            'my heart is racing',
          ],
          sleep: null,
        ),
        (
          symptom: 'Rash',
          family: 'rash',
          aliases: ['rash', 'skin rash', 'hives', 'skin irritation'],
          sleep: null,
        ),
        (
          symptom: 'Itching',
          family: 'itching',
          aliases: ['itchy', 'itching', 'itchiness', 'my skin is itchy'],
          sleep: null,
        ),
        (
          symptom: 'Eye Strain',
          family: 'eye-strain',
          aliases: [
            'eye strain',
            'eyes are strained',
            'my eyes hurt',
            'my eyes feel strained',
            'eye pain',
          ],
          sleep: null,
        ),
        (
          symptom: 'Eye Irritation',
          family: 'eye-irritation',
          aliases: ['itchy eyes', 'watery eyes', 'eye irritation', 'dry eyes'],
          sleep: null,
        ),
        (
          symptom: 'Urinary Discomfort',
          family: 'urinary-discomfort',
          aliases: [
            'painful urination',
            'pain when urinating',
            'burning when i pee',
            'burning urination',
            'urinary discomfort',
          ],
          sleep: null,
        ),
        (
          symptom: 'Urinary Frequency',
          family: 'urinary-frequency',
          aliases: [
            'frequent urination',
            'urinary urgency',
            'peeing frequently',
            'urinating frequently',
          ],
          sleep: null,
        ),
        (
          symptom: 'Pelvic Pain',
          family: 'pelvic-pain',
          aliases: ['pelvic pain', 'pelvic cramps', 'my pelvis hurts'],
          sleep: null,
        ),
        (
          symptom: 'Dry Skin',
          family: 'dry-skin',
          aliases: ['dry skin', 'skin feels dry'],
          sleep: null,
        ),
        (
          symptom: 'Bruising',
          family: 'bruising',
          aliases: ['bruising', 'bruises', 'easy bruising'],
          sleep: null,
        ),
        (
          symptom: 'Menstrual Symptoms',
          family: 'menstrual-symptoms',
          aliases: [
            'pms',
            'premenstrual symptoms',
            'breast tenderness',
            'period symptoms',
          ],
          sleep: null,
        ),
        (
          symptom: 'Hot Flashes',
          family: 'hot-flashes',
          aliases: ['hot flash', 'hot flashes', 'night sweats'],
          sleep: null,
        ),
        (
          symptom: 'Anxiety',
          family: 'anxiety',
          aliases: ['anxious', 'anxiety', 'panic attack', 'panicking'],
          sleep: null,
        ),
        (
          symptom: 'Stress',
          family: 'stress',
          aliases: ['stressed', 'stress'],
          sleep: null,
        ),
        (
          symptom: 'Malaise',
          family: 'malaise',
          aliases: ['unwell', 'under the weather', 'generally unwell'],
          sleep: null,
        ),
        (
          symptom: 'Hunger',
          family: 'hunger',
          aliases: ['hungry', 'hunger'],
          sleep: null,
        ),
        (
          symptom: 'Fullness',
          family: 'fullness',
          aliases: ['stuffed', 'too full', 'fullness', 'full'],
          sleep: null,
        ),
        (
          symptom: 'Sleep Shift',
          family: 'sleep',
          aliases: [
            'poor sleep',
            'bad sleep',
            'restless sleep',
            'insomnia',
            'sleep disruption',
            'slept poorly',
            'slept badly',
          ],
          sleep: 'Poor',
        ),
        (
          symptom: 'Sleep Shift',
          family: 'sleep',
          aliases: ['rested', 'good sleep', 'great sleep'],
          sleep: 'Good',
        ),
        (
          symptom: 'Skin breakout',
          family: 'skin',
          aliases: ['skin breakout', 'skin flare-up', 'acne breakout'],
          sleep: null,
        ),
        (
          symptom: 'Cravings',
          family: 'cravings',
          aliases: ['craving', 'cravings'],
          sleep: null,
        ),
        (
          symptom: 'Digestive Shift',
          family: 'digestive-shift',
          aliases: [
            'digestive shift',
            'stool change',
            'stool changes',
            'bowel change',
            'bowel changes',
          ],
          sleep: null,
        ),
      ];

  static final _firstPersonReporter = RegExp(
    r"\bI(?:['’](?:m|ve)|\s+(?:am|have|had|got|get|feel|felt|slept|experience|experienced|notice|noticed|suffer))\b|"
    // Casual chat often drops the subject: "Got a headache", "Feeling
    // bloated", or "Having cramps". Anchor these forms to the sentence start
    // so a report about another person ("my friend got a headache") is not
    // saved as the current user's symptom.
    r'^\s*(?:(?:just|still|currently|really|very|also|today|yesterday|suddenly|now|a bit|quite|so)\s+)*(?:got|have|had|feel|feeling|having|experiencing|suffering\s+from|dealing\s+with|struggling\s+with)\b',
    caseSensitive: false,
  );
  static final _negatedReport = RegExp(
    r"\b(?:not|never|no|without|don't|do not|doesn't|does not|didn't|did not|can't|cannot|won't|will not|no longer)\b",
    caseSensitive: false,
  );
  static final _symptomInquiryReporter = RegExp(
    r'\bwhy\s+am\s+i\s+(?:(?:currently|really|very|so|badly|mildly|feeling)\s+)*$|\bwhy\s+do\s+i\s+(?:(?:currently|keep)\s+)?(?:have|get|feel|experience)\s+(?:(?:a|an|the)\s+)?$',
    caseSensitive: false,
  );

  /// Returns unique directly-reported symptom categories in message order.
  static List<ExplicitSymptomReport> extract(String userText) {
    final text = userText.replaceAll('’', "'").trim();
    if (text.isEmpty) return const [];

    final positionedReports =
        <({int position, ExplicitSymptomReport report})>[];
    final foundFamilies = <String>{};
    final standalone = _isStandaloneSymptom(text);
    for (final definition in _definitions) {
      final aliases = definition.aliases.map(RegExp.escape).join('|');
      final termPattern = RegExp('\\b(?:$aliases)\\b', caseSensitive: false);
      var reported = standalone && termPattern.hasMatch(text);
      var reportPosition = reported
          ? termPattern.firstMatch(text)!.start
          : text.length;

      for (final match in termPattern.allMatches(text)) {
        if (reported) break;
        final sentenceStart = _sentenceStart(text, match.start);
        final before = text.substring(sentenceStart, match.start);
        final matchedAlias = definition.aliases.firstWhere(
          (alias) => RegExp(
            '\\b${RegExp.escape(alias)}\\b',
            caseSensitive: false,
          ).hasMatch(match.group(0)!),
          orElse: () => '',
        );
        final directBodyPartReport = matchedAlias.toLowerCase().startsWith(
          'my ',
        );
        final directPossessiveReport = RegExp(
          r'\bmy(?:\s+(?:head|headache|migraine|stomach|belly|abdomen|gut|skin))?\s+(?:(?:currently|really|very|bad|mild|severe|terrible)\s+)?$',
          caseSensitive: false,
        ).hasMatch(before);
        final directSymptomInquiry = _symptomInquiryReporter.hasMatch(before);
        if ((directBodyPartReport ||
                directPossessiveReport ||
                directSymptomInquiry) &&
            !_negatedReport.hasMatch(before)) {
          reported = true;
          reportPosition = match.start;
          break;
        }
        if (!_firstPersonReporter.hasMatch(before)) continue;
        final reporter = _firstPersonReporter.allMatches(before).last;
        final reportTail = before.substring(reporter.end);
        if (_negatedReport.hasMatch(reportTail)) continue;
        reported = true;
        reportPosition = match.start;
      }

      // Common first-person body-part wording does not name the symptom
      // itself (for example, "my head hurts").
      if (!reported && definition.family == 'headache') {
        final match = RegExp(
          r'\bmy head (?:hurts?|aches?)\b',
          caseSensitive: false,
        ).firstMatch(text);
        reported = match != null && !_negatedReport.hasMatch(text);
        if (reported) reportPosition = match.start;
      }
      if (!reported && definition.family == 'sleep') {
        final match = RegExp(
          r"\bI(?:['’](?:m|ve)|\s+(?:am|have|had))\s+(?:been\s+)?(?:sleeping\s+)?(?:badly|poorly|restlessly)\b|\bI\s+slept\s+(?:badly|poorly)\b",
          caseSensitive: false,
        ).firstMatch(text);
        reported = match != null;
        if (reported) reportPosition = match.start;
      }
      if (!reported || !foundFamilies.add(definition.family)) continue;
      positionedReports.add((
        position: reportPosition,
        report: ExplicitSymptomReport(
          symptom: definition.symptom,
          family: definition.family,
          sleep: definition.sleep,
        ),
      ));
    }
    positionedReports.sort((a, b) => a.position.compareTo(b.position));
    return positionedReports.map((item) => item.report).toList();
  }

  static bool hasExplicitReport(String userText) =>
      extract(userText).isNotEmpty;

  /// Maps AI-authored labels to the same family so explicit reports enrich
  /// rather than duplicate a structured symptom from the model.
  static String? familyForName(String name) {
    final normalized = name.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final definition in _definitions) {
      if (definition.symptom.toLowerCase() == normalized ||
          definition.aliases.any(
            (alias) => RegExp(
              '\\b${RegExp.escape(alias)}\\b',
              caseSensitive: false,
            ).hasMatch(normalized),
          )) {
        return definition.family;
      }
    }
    return null;
  }

  static bool _isStandaloneSymptom(String text) {
    final normalized = text
        .toLowerCase()
        .replaceAll(RegExp(r'[.!?,;:]+$'), '')
        .trim();
    return _definitions.any(
      (definition) =>
          definition.aliases.any((alias) => normalized == alias.toLowerCase()),
    );
  }

  static int _sentenceStart(String text, int matchStart) {
    final prefix = text.substring(0, matchStart);
    final boundaries = RegExp(r'[.!?\n]').allMatches(prefix).toList();
    final boundary = boundaries.isEmpty ? null : boundaries.last;
    return boundary == null ? 0 : boundary.end;
  }
}
