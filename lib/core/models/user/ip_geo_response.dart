import 'package:equatable/equatable.dart';

/// Strongly-typed response from IP geolocation service (e.g. ip-api.com).
class IpGeoResponse extends Equatable {
  const IpGeoResponse({required this.status, this.countryCode = 'US'});

  factory IpGeoResponse.fromMap(Map<String, dynamic> map) => IpGeoResponse(status: map['status']?.toString() ?? '', countryCode: (map['countryCode'] as String?)?.toUpperCase() ?? 'US');

  factory IpGeoResponse.fromJson(Map<String, dynamic> json) => IpGeoResponse.fromMap(json);

  final String status;
  final String countryCode;

  bool get isSuccess => status == 'success';

  Map<String, dynamic> toMap() => {'status': status, 'countryCode': countryCode};

  Map<String, dynamic> toJson() => toMap();

  IpGeoResponse copyWith({String? status, String? countryCode}) => IpGeoResponse(status: status ?? this.status, countryCode: countryCode ?? this.countryCode);

  @override
  List<Object?> get props => [status, countryCode];
}
