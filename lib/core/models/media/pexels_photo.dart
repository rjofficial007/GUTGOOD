import 'package:equatable/equatable.dart';

/// Strongly-typed model representing Pexels image source resolution variants.
class PexelsPhotoSrc extends Equatable {
  const PexelsPhotoSrc({this.original, this.large2x, this.large, this.medium, this.small, this.portrait, this.landscape, this.tiny});

  factory PexelsPhotoSrc.fromMap(Map<String, dynamic> map) => PexelsPhotoSrc(
    original: map['original']?.toString(),
    large2x: map['large2x']?.toString(),
    large: map['large']?.toString(),
    medium: map['medium']?.toString(),
    small: map['small']?.toString(),
    portrait: map['portrait']?.toString(),
    landscape: map['landscape']?.toString(),
    tiny: map['tiny']?.toString(),
  );

  factory PexelsPhotoSrc.fromJson(Map<String, dynamic> json) => PexelsPhotoSrc.fromMap(json);

  final String? original;
  final String? large2x;
  final String? large;
  final String? medium;
  final String? small;
  final String? portrait;
  final String? landscape;
  final String? tiny;

  /// Returns the image URL for a specified size order preference list.
  String? urlForSizes(List<String> sizePreferences) {
    for (final size in sizePreferences) {
      final candidate = switch (size) {
        'large2x' => large2x,
        'large' => large,
        'medium' => medium,
        'small' => small,
        'portrait' => portrait,
        'landscape' => landscape,
        'tiny' => tiny,
        'original' => original,
        _ => null,
      };
      if (candidate != null && candidate.trim().isNotEmpty) {
        return candidate;
      }
    }
    return original ?? large2x ?? large ?? medium ?? small ?? portrait ?? landscape ?? tiny;
  }

  Map<String, dynamic> toMap() => {
    if (original != null) 'original': original,
    if (large2x != null) 'large2x': large2x,
    if (large != null) 'large': large,
    if (medium != null) 'medium': medium,
    if (small != null) 'small': small,
    if (portrait != null) 'portrait': portrait,
    if (landscape != null) 'landscape': landscape,
    if (tiny != null) 'tiny': tiny,
  };

  Map<String, dynamic> toJson() => toMap();

  PexelsPhotoSrc copyWith({String? original, String? large2x, String? large, String? medium, String? small, String? portrait, String? landscape, String? tiny}) => PexelsPhotoSrc(
    original: original ?? this.original,
    large2x: large2x ?? this.large2x,
    large: large ?? this.large,
    medium: medium ?? this.medium,
    small: small ?? this.small,
    portrait: portrait ?? this.portrait,
    landscape: landscape ?? this.landscape,
    tiny: tiny ?? this.tiny,
  );

  @override
  List<Object?> get props => [original, large2x, large, medium, small, portrait, landscape, tiny];
}

/// Strongly-typed model representing a Pexels photo result from the Pexels Search API.
class PexelsPhoto extends Equatable {
  const PexelsPhoto({this.id, this.width, this.height, this.url, this.photographer, this.photographerUrl, this.photographerId, this.avgColor, required this.src, this.liked, this.alt = ''});

  factory PexelsPhoto.fromMap(Map<String, dynamic> map) {
    final rawSrc = map['src'];
    final srcObj = rawSrc is Map ? PexelsPhotoSrc.fromMap(Map<String, dynamic>.from(rawSrc)) : const PexelsPhotoSrc();

    return PexelsPhoto(
      id: (map['id'] as num?)?.toInt(),
      width: (map['width'] as num?)?.toInt(),
      height: (map['height'] as num?)?.toInt(),
      url: map['url']?.toString(),
      photographer: map['photographer']?.toString(),
      photographerUrl: map['photographer_url']?.toString(),
      photographerId: (map['photographer_id'] as num?)?.toInt(),
      avgColor: (map['avg_color'] ?? map['avgColor'])?.toString(),
      src: srcObj,
      liked: map['liked'] as bool?,
      alt: map['alt']?.toString() ?? '',
    );
  }

  factory PexelsPhoto.fromJson(Map<String, dynamic> json) => PexelsPhoto.fromMap(json);

  final int? id;
  final int? width;
  final int? height;
  final String? url;
  final String? photographer;
  final String? photographerUrl;
  final int? photographerId;
  final String? avgColor;
  final PexelsPhotoSrc src;
  final bool? liked;
  final String alt;

  Map<String, dynamic> toMap() => {
    if (id != null) 'id': id,
    if (width != null) 'width': width,
    if (height != null) 'height': height,
    if (url != null) 'url': url,
    if (photographer != null) 'photographer': photographer,
    if (photographerUrl != null) 'photographer_url': photographerUrl,
    if (photographerId != null) 'photographer_id': photographerId,
    if (avgColor != null) 'avg_color': avgColor,
    'src': src.toMap(),
    if (liked != null) 'liked': liked,
    'alt': alt,
  };

  Map<String, dynamic> toJson() => toMap();

  PexelsPhoto copyWith({
    int? id,
    int? width,
    int? height,
    String? url,
    String? photographer,
    String? photographerUrl,
    int? photographerId,
    String? avgColor,
    PexelsPhotoSrc? src,
    bool? liked,
    String? alt,
  }) => PexelsPhoto(
    id: id ?? this.id,
    width: width ?? this.width,
    height: height ?? this.height,
    url: url ?? this.url,
    photographer: photographer ?? this.photographer,
    photographerUrl: photographerUrl ?? this.photographerUrl,
    photographerId: photographerId ?? this.photographerId,
    avgColor: avgColor ?? this.avgColor,
    src: src ?? this.src,
    liked: liked ?? this.liked,
    alt: alt ?? this.alt,
  );

  @override
  List<Object?> get props => [id, width, height, url, photographer, photographerUrl, photographerId, avgColor, src, liked, alt];
}
