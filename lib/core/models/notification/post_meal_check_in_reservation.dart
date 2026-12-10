import 'package:equatable/equatable.dart';

/// Strongly-typed model representing a scheduled post-meal check-in reservation.
class PostMealCheckInReservation extends Equatable {
  const PostMealCheckInReservation({required this.day, required this.scheduledAtMillis});

  factory PostMealCheckInReservation.fromMap(Map<String, dynamic> map) =>
      PostMealCheckInReservation(day: map['day']?.toString() ?? '', scheduledAtMillis: (map['scheduledAtMillis'] as num?)?.toInt() ?? 0);

  factory PostMealCheckInReservation.fromJson(Map<String, dynamic> json) => PostMealCheckInReservation.fromMap(json);

  final String day;
  final int scheduledAtMillis;

  DateTime get scheduledAt => DateTime.fromMillisecondsSinceEpoch(scheduledAtMillis);

  bool get isValid => day.isNotEmpty && scheduledAtMillis > 0;

  Map<String, dynamic> toMap() => {'day': day, 'scheduledAtMillis': scheduledAtMillis};

  Map<String, dynamic> toJson() => toMap();

  PostMealCheckInReservation copyWith({String? day, int? scheduledAtMillis}) => PostMealCheckInReservation(day: day ?? this.day, scheduledAtMillis: scheduledAtMillis ?? this.scheduledAtMillis);

  @override
  List<Object?> get props => [day, scheduledAtMillis];
}
