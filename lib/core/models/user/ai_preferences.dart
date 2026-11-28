import 'package:equatable/equatable.dart';

/// User-controlled preferences that shape how the AI responds across the app.
///
/// These are stored on the Firestore profile (`user_profiles/{uid}.aiPreferences`)
/// so the `aiProxy` Cloud Function can inject them into the system instruction
/// of every AI request — guaranteeing that all AI responses (chat, scans,
/// swaps, Insights) follow the user's chosen style, detail level, and standing
/// preferences.
class AiPreferences extends Equatable {
  const AiPreferences({
    this.detailLevel = defaultDetailLevel,
    this.tone = defaultTone,
    this.standingNotes = const [],
  });

  factory AiPreferences.fromMap(Map<String, dynamic> map) {
    final rawDetail = map['detailLevel'];
    final detailLevel =
        rawDetail is String && detailLevels.contains(rawDetail.trim().toLowerCase())
            ? rawDetail.trim().toLowerCase()
            : defaultDetailLevel;
    final rawTone = map['tone'];
    final tone =
        rawTone is String && rawTone.trim().isNotEmpty ? rawTone.trim() : defaultTone;

    final rawNotes = map['standingNotes'];
    final standingNotes = rawNotes is List
        ? rawNotes
            .map((entry) => entry.toString().trim())
            .where((note) => note.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    return AiPreferences(
      detailLevel: detailLevel,
      tone: tone,
      standingNotes: standingNotes,
    );
  }

  /// Allowed detail levels; anything else falls back to [defaultDetailLevel].
  static const List<String> detailLevels = ['concise', 'standard', 'detailed'];
  static const String defaultDetailLevel = 'standard';
  static const String defaultTone = 'friendly & supportive';

  /// Detail level for AI responses: 'concise' | 'standard' | 'detailed'.
  final String detailLevel;

  /// Response tone label (e.g. 'friendly & supportive').
  final String tone;

  /// Free-form instructions the user wants the AI to honor in responses,
  /// e.g. "Always mention fiber content" or "Prefer plant-based examples".
  final List<String> standingNotes;

  AiPreferences copyWith({
    String? detailLevel,
    String? tone,
    List<String>? standingNotes,
  }) =>
      AiPreferences(
        detailLevel: detailLevel ?? this.detailLevel,
        tone: tone ?? this.tone,
        standingNotes: standingNotes ?? this.standingNotes,
      );

  Map<String, dynamic> toMap() => {
    'detailLevel': detailLevel,
    'tone': tone,
    'standingNotes': standingNotes,
  };

  @override
  List<Object?> get props => [detailLevel, tone, standingNotes];
}
