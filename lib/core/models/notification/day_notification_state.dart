import 'package:equatable/equatable.dart';

/// Strongly-typed model representing daily notification budget state for a single day.
class DayNotificationState extends Equatable {
  const DayNotificationState({required this.count, required this.events});

  factory DayNotificationState.fromMap(Map<String, dynamic> map) {
    final events = map['events'] is List ? (map['events'] as List).map((e) => e.toString()).toSet() : <String>{};
    final rawCount = map['count'] is num ? (map['count'] as num).toInt() : events.length;
    final count = rawCount > events.length ? rawCount : events.length;
    return DayNotificationState(count: count, events: events);
  }

  factory DayNotificationState.fromJson(Map<String, dynamic> json) => DayNotificationState.fromMap(json);

  final int count;
  final Set<String> events;

  Map<String, dynamic> toMap() => {'count': count, 'events': events.toList()};

  Map<String, dynamic> toJson() => toMap();

  DayNotificationState copyWith({int? count, Set<String>? events}) => DayNotificationState(count: count ?? this.count, events: events ?? this.events);

  @override
  List<Object?> get props => [count, events];
}
