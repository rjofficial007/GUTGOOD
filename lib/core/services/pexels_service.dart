import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:gutgood/core/models/media/pexels_photo.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/logger_service.dart';

/// Pexels image lookup using Firebase Remote Config for dynamic API key management
/// and direct food image fetching.
abstract final class PexelsService {
  static const _defaultApiKey = 'fQYf3AGCuysBkcPzXuO1e5DFNjPwlzS8SJPcE6RuSXsJn0PWQzrzaWDi';
  static String? _remoteApiKey;
  static final Map<String, String> _imageCache = {};
  static final Map<String, Future<String?>> _imageRequests = {};
  static final Dio _dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 8), receiveTimeout: const Duration(seconds: 8)));

  /// Dynamic API Key fetched from Firebase Remote Config or fallback.
  static String get apiKey => _remoteApiKey?.trim().isNotEmpty == true ? _remoteApiKey! : _defaultApiKey;

  /// Fetches and initializes Firebase Remote Config parameters for Pexels.
  static Future<void> initializeRemoteConfig() async {
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      await remoteConfig.setConfigSettings(RemoteConfigSettings(fetchTimeout: const Duration(seconds: 10), minimumFetchInterval: kDebugMode ? Duration.zero : const Duration(hours: 1)));
      await remoteConfig.setDefaults(const {'pexels_api_key': _defaultApiKey, 'use_pexels_food_images': true});

      final updated = await remoteConfig.fetchAndActivate();
      AppLogger.info('PexelsService: Remote Config initialized (updated=$updated)');

      _applyRemoteConfigValues(remoteConfig);

      // Listen for real-time Remote Config updates published from Firebase Console
      remoteConfig.onConfigUpdated.listen((event) async {
        await remoteConfig.activate();
        _applyRemoteConfigValues(remoteConfig);
        AppLogger.info('PexelsService: Live Remote Config update applied (${event.updatedKeys})');
      });
    } catch (e, st) {
      AppLogger.warning('PexelsService: Remote Config initialization skipped ($e)', error: e, stackTrace: st);
    }
  }

  static void _applyRemoteConfigValues(FirebaseRemoteConfig remoteConfig) {
    final key = remoteConfig.getString('pexels_api_key');
    if (key.trim().isNotEmpty) {
      _remoteApiKey = key.trim();
    }
    final enabled = remoteConfig.getBool('use_pexels_food_images');
    usePexelsFoodImages.value = enabled;
  }

  /// Sets an explicit API key dynamically.
  static void setApiKey(String key) {
    if (key.trim().isNotEmpty) {
      _remoteApiKey = key.trim();
    }
  }

  /// Returns the first matching Pexels image URL, or null if unavailable.
  static Future<String?> getDynamicImageUrl(String? keyword, {bool isIngredient = false, bool preferHighResolution = false}) {
    final query = formatFoodSearchQuery(keyword, isIngredient: isIngredient);
    final activeKey = apiKey;
    if (activeKey.isEmpty) return Future.value(null);
    final resolution = preferHighResolution ? 'high' : 'standard';
    final cacheKey = '${query.toLowerCase()}:$resolution';
    final cached = _imageCache[cacheKey];
    if (cached != null) return Future.value(cached);
    return _imageRequests.putIfAbsent(cacheKey, () async {
      try {
        final imageUrl = await _fetchImage(query, activeKey, preferHighResolution: preferHighResolution);
        if (imageUrl != null) {
          if (_imageCache.length >= 100) _imageCache.remove(_imageCache.keys.first);
          _imageCache[cacheKey] = imageUrl;
        }
        return imageUrl;
      } finally {
        _imageRequests.remove(cacheKey)?.ignore();
      }
    });
  }

  static final _peopleKeywords = RegExp(
    r'\b(person|people|man|men|woman|women|girl|boy|guy|model|face|portrait|smile|smiling|holding|hand|hands|feet|selfie|chef|waiter|crowd|sitting|eating)\b',
    caseSensitive: false,
  );

  static Future<String?> _fetchImage(String query, String activeKey, {required bool preferHighResolution}) async {
    try {
      final searchQuery = query;
      final response = await _dio.get<Object?>(
        'https://api.pexels.com/v1/search',
        queryParameters: {'query': searchQuery, 'per_page': 5},
        options: Options(headers: {'Authorization': activeKey}),
      );
      final body = response.data;
      if (body is! Map<String, dynamic>) return null;

      final Object? photosValue = body['photos'];
      if (photosValue is! List || photosValue.isEmpty) return null;

      final photos = photosValue.whereType<Map>().map((m) => PexelsPhoto.fromMap(Map<String, dynamic>.from(m))).toList();
      if (photos.isEmpty) return null;

      PexelsPhoto? selectedPhoto;
      for (final photo in photos) {
        final alt = photo.alt.toLowerCase();
        if (alt.isNotEmpty && _peopleKeywords.hasMatch(alt)) {
          continue; // Filter out lifestyle photos containing people or portraits
        }
        selectedPhoto = photo;
        break;
      }

      // Fallback to first photo if all 5 had alt keywords
      selectedPhoto ??= photos.first;

      final sizes = preferHighResolution ? ['large2x', 'large', 'medium', 'small', 'tiny'] : ['medium', 'small', 'tiny', 'large', 'large2x'];
      final candidateUrl = selectedPhoto.src.urlForSizes(sizes);
      if (candidateUrl != null) {
        final uri = Uri.tryParse(candidateUrl);
        if (uri != null && uri.scheme == 'https' && uri.host.isNotEmpty) {
          return candidateUrl;
        }
      }
    } on DioException {
      return null;
    } catch (_) {
      return null;
    }

    return null;
  }
}
