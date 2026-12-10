import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:gutgood/core/models/scans/scanner_mode.dart';

/// Strongly-typed result produced by the super scanner flow.
class ScannerCaptureResult extends Equatable {
  const ScannerCaptureResult({required this.type, required this.bytes});

  factory ScannerCaptureResult.fromMap(Map<String, dynamic> map) {
    final rawType = map['type'];
    ScannerMode mode;
    if (rawType is ScannerMode) {
      mode = rawType;
    } else if (rawType is String) {
      mode = ScannerMode.values.firstWhere((m) => m.name == rawType, orElse: () => ScannerMode.food);
    } else {
      mode = ScannerMode.food;
    }

    final rawBytes = map['bytes'];
    Uint8List bytesList;
    if (rawBytes is Uint8List) {
      bytesList = rawBytes;
    } else if (rawBytes is List<int>) {
      bytesList = Uint8List.fromList(rawBytes);
    } else {
      bytesList = Uint8List(0);
    }

    return ScannerCaptureResult(type: mode, bytes: bytesList);
  }

  factory ScannerCaptureResult.fromJson(Map<String, dynamic> json) => ScannerCaptureResult.fromMap(json);

  final ScannerMode type;
  final Uint8List bytes;

  Map<String, dynamic> toMap() => {'type': type.name, 'bytes': bytes};

  Map<String, dynamic> toJson() => {'type': type.name, 'bytes': bytes};

  ScannerCaptureResult copyWith({ScannerMode? type, Uint8List? bytes}) => ScannerCaptureResult(type: type ?? this.type, bytes: bytes ?? this.bytes);

  @override
  List<Object?> get props => [type, bytes];
}
