import 'package:equatable/equatable.dart';

/// Strongly-typed payload model for push and local notifications.
class NotificationPayload extends Equatable {
  const NotificationPayload({required this.type, this.details});

  factory NotificationPayload.fromMap(Map<String, dynamic> map) =>
      NotificationPayload(type: map['type']?.toString() ?? '', details: map['details'] is Map ? Map<String, dynamic>.from(map['details'] as Map) : null);

  factory NotificationPayload.fromJson(Map<String, dynamic> json) => NotificationPayload.fromMap(json);

  final String type;
  final Map<String, dynamic>? details;

  Map<String, dynamic> toMap() => {'type': type, if (details != null) 'details': details};

  Map<String, dynamic> toJson() => toMap();

  NotificationPayload copyWith({String? type, Map<String, dynamic>? details}) => NotificationPayload(type: type ?? this.type, details: details ?? this.details);

  @override
  List<Object?> get props => [type, details];
}
