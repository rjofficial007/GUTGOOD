import 'package:equatable/equatable.dart';

/// Strongly-typed model representing pending guest-to-permanent account merge conflict data.
class AuthMergeConflictData extends Equatable {
  const AuthMergeConflictData({required this.anonymousUid, required this.permanentUid, required this.email, this.attemptedProvider});

  factory AuthMergeConflictData.fromMap(Map<String, dynamic> map) => AuthMergeConflictData(
    anonymousUid: map['anonymousUid']?.toString() ?? '',
    permanentUid: map['permanentUid']?.toString() ?? '',
    email: map['email']?.toString() ?? '',
    attemptedProvider: map['attemptedProvider']?.toString(),
  );

  factory AuthMergeConflictData.fromJson(Map<String, dynamic> json) => AuthMergeConflictData.fromMap(json);

  final String anonymousUid;
  final String permanentUid;
  final String email;
  final String? attemptedProvider;

  bool get isValid => anonymousUid.isNotEmpty && permanentUid.isNotEmpty;

  /// Subscript operator fallback for backward-compatible string key access.
  String? operator [](String key) {
    switch (key) {
      case 'anonymousUid':
        return anonymousUid;
      case 'permanentUid':
        return permanentUid;
      case 'email':
        return email;
      case 'attemptedProvider':
        return attemptedProvider;
      default:
        return null;
    }
  }

  Map<String, String> toMap() => {'anonymousUid': anonymousUid, 'permanentUid': permanentUid, 'email': email, if (attemptedProvider != null) 'attemptedProvider': attemptedProvider as String};

  Map<String, String> toJson() => toMap();

  AuthMergeConflictData copyWith({String? anonymousUid, String? permanentUid, String? email, String? attemptedProvider}) => AuthMergeConflictData(
    anonymousUid: anonymousUid ?? this.anonymousUid,
    permanentUid: permanentUid ?? this.permanentUid,
    email: email ?? this.email,
    attemptedProvider: attemptedProvider ?? this.attemptedProvider,
  );

  @override
  List<Object?> get props => [anonymousUid, permanentUid, email, attemptedProvider];
}
