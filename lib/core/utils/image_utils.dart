import 'package:cached_network_image/cached_network_image.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/services/pexels_service.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';

const _pexelsPreferenceKey = 'debug_use_pexels_food_images';

/// Pexels food images are disabled by default; Remote Config and
/// local preferences can manage or override this setting across launches.
final ValueNotifier<bool> usePexelsFoodImages = ValueNotifier(false);
Future<void>? _imageSourcePreferenceLoad;

Future<void> loadImageSourcePreference() => _imageSourcePreferenceLoad ??= () async {
  try {
    usePexelsFoodImages.value = sl<SharedPreferences>().getBool(_pexelsPreferenceKey) ?? false;
  } catch (_) {
    // Keep the default image source if preferences are unavailable.
  }
}();

Future<void> setUsePexelsFoodImages(bool enabled) async {
  await loadImageSourcePreference();
  usePexelsFoodImages.value = enabled;
  try {
    await sl<SharedPreferences>().setBool(_pexelsPreferenceKey, enabled);
  } catch (_) {
    // Keep the current session choice even if persistence fails.
  }
}

/// Resolves a food image from Pexels, falling back to the existing image search.
Future<String> getDynamicImageUrl(String? keyword, {int fallbackWidth = 400, int fallbackHeight = 400, bool preferHighResolution = false}) async {
  await loadImageSourcePreference();
  if (usePexelsFoodImages.value) {
    final pexelsUrl = await PexelsService.getDynamicImageUrl(keyword, preferHighResolution: preferHighResolution);
    if (pexelsUrl != null) return pexelsUrl;
  }
  return getFallbackDynamicImageUrl(keyword, width: fallbackWidth, height: fallbackHeight);
}

/// Synchronous legacy URL fallback for non-widget callers.
String getFallbackFoodImageUrl(String? keyword) => getFallbackDynamicImageUrl(keyword);

/// Formats a search keyword to guarantee search engines (Bing, Pexels) return
/// actual food/fruit/dish photography instead of corporate brands (e.g. Apple Store,
/// Target, Subway station), live animals (e.g. live turkey, kiwi bird), or places.
String formatFoodSearchQuery(String? keyword) {
  final clean = (keyword ?? '').replaceAll('_', ' ').replaceAll(RegExp(r'[^\w\s-]'), '').trim();
  if (clean.isEmpty) return 'healthy food dish photo';

  final lower = clean.toLowerCase();

  // Explicit disambiguation map for brand, place, tech, or animal collisions.
  const disambiguationMap = <String, String>{
    'apple': 'apple fruit food photo',
    'apples': 'apple fruit food photo',
    'kiwi': 'kiwi fruit food photo',
    'kiwis': 'kiwi fruit food photo',
    'orange': 'orange fruit food photo',
    'oranges': 'orange fruit food photo',
    'blackberry': 'blackberry fruit food photo',
    'blackberries': 'blackberry fruit food photo',
    'turkey': 'cooked turkey meat food dish',
    'turkeys': 'cooked turkey meat food dish',
    'chicken': 'cooked chicken food dish',
    'duck': 'cooked duck food dish',
    'subway': 'subway sandwich food',
    'target': 'target food dish',
    'buffalo': 'buffalo wings food dish',
    'java': 'java coffee drink food',
    'shell': 'shell pasta food dish',
    'dates': 'date fruit food',
    'date': 'date fruit food',
    'fig': 'fig fruit food',
    'figs': 'fig fruit food',
    'plum': 'plum fruit food',
    'plums': 'plum fruit food',
    'guava': 'guava fruit food',
    'mango': 'mango fruit food',
    'papaya': 'papaya fruit food',
  };

  if (disambiguationMap.containsKey(lower)) {
    return disambiguationMap[lower]!;
  }

  // Check if the query already explicitly contains a food indicator.
  const foodTerms = {
    'food',
    'fruit',
    'vegetable',
    'veggie',
    'dish',
    'meal',
    'recipe',
    'drink',
    'beverage',
    'juice',
    'soup',
    'salad',
    'sandwich',
    'snack',
    'dessert',
    'bread',
    'pasta',
    'rice',
    'meat',
    'fish',
    'pie',
    'cake',
    'cookie',
    'curry',
    'stew',
    'smoothie',
    'tea',
    'coffee',
    'eating',
    'plate',
    'bowl',
  };

  final words = lower.split(RegExp(r'\s+'));
  final hasFoodContext = words.any((word) => foodTerms.contains(word));

  if (!hasFoodContext) {
    return '$clean food dish photo';
  }

  return clean;
}

/// Existing search URL retained as a graceful fallback if Pexels is unavailable.
String getFallbackDynamicImageUrl(String? keyword, {int width = 400, int height = 400}) {
  final query = formatFoodSearchQuery(keyword);
  return 'https://tse2.mm.bing.net/th?q=${Uri.encodeComponent(query)}&w=$width&h=$height&c=7&rs=1&p=0&dpr=2&pid=1.7';
}

/// Loads a supplied food image first, otherwise resolves one through Pexels.
class DynamicFoodImage extends StatefulWidget {
  const DynamicFoodImage({
    super.key,
    required this.keyword,
    this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.filterQuality = FilterQuality.low,
    this.fallbackWidth = 400,
    this.fallbackHeight = 400,
    this.preferHighResolution = false,
    this.placeholder,
    this.errorWidget,
  });

  final String keyword;
  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;
  final FilterQuality filterQuality;
  final int fallbackWidth;
  final int fallbackHeight;
  final bool preferHighResolution;
  final Widget? placeholder;
  final Widget? errorWidget;

  @override
  State<DynamicFoodImage> createState() => _DynamicFoodImageState();
}

class _DynamicFoodImageState extends State<DynamicFoodImage> {
  Future<String>? _imageUrlFuture;

  @override
  void initState() {
    super.initState();
    usePexelsFoodImages.addListener(_onImageSourceChanged);
    _refreshImageUrlIfNeeded();
  }

  @override
  void didUpdateWidget(covariant DynamicFoodImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.keyword != widget.keyword ||
        oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.fallbackWidth != widget.fallbackWidth ||
        oldWidget.fallbackHeight != widget.fallbackHeight ||
        oldWidget.preferHighResolution != widget.preferHighResolution) {
      _refreshImageUrlIfNeeded();
    }
  }

  @override
  void dispose() {
    usePexelsFoodImages.removeListener(_onImageSourceChanged);
    super.dispose();
  }

  void _onImageSourceChanged() {
    if (mounted && !_hasUsableImageUrl(widget.imageUrl)) setState(_refreshImageUrlIfNeeded);
  }

  void _refreshImageUrlIfNeeded() {
    _imageUrlFuture = _hasUsableImageUrl(widget.imageUrl)
        ? null
        : getDynamicImageUrl(widget.keyword, fallbackWidth: widget.fallbackWidth, fallbackHeight: widget.fallbackHeight, preferHighResolution: widget.preferHighResolution);
  }

  @override
  Widget build(BuildContext context) {
    final suppliedUrl = widget.imageUrl?.trim();
    if (suppliedUrl != null && suppliedUrl.isNotEmpty && !_isPlaceholderUrl(suppliedUrl)) {
      return _networkImage(context, suppliedUrl);
    }

    return FutureBuilder<String>(
      future: _imageUrlFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) return _placeholder(context);
        return _networkImage(context, snapshot.data ?? getFallbackDynamicImageUrl(widget.keyword, width: widget.fallbackWidth, height: widget.fallbackHeight));
      },
    );
  }

  Widget _networkImage(BuildContext context, String url) => CachedNetworkImage(
    imageUrl: url,
    width: widget.width,
    height: widget.height,
    fit: widget.fit,
    alignment: widget.alignment,
    filterQuality: widget.filterQuality,
    fadeInDuration: Duration.zero,
    placeholderFadeInDuration: Duration.zero,
    placeholder: (_, _) => _placeholder(context),
    errorWidget: (_, _, _) => widget.errorWidget ?? const Icon(AppIcons.fastfoodOutlined),
  );

  Widget _placeholder(BuildContext context) {
    if (widget.placeholder != null) return widget.placeholder!;
    final baseColor = AppPalette.shimmerBase(context);
    final highlightColor = AppPalette.shimmerHighlight(context);
    return Shimmer.fromColors(
      baseColor: baseColor,
      highlightColor: highlightColor,
      child: Container(width: widget.width, height: widget.height, color: baseColor),
    );
  }

  bool _isPlaceholderUrl(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase();
    return host == 'example.com' || host?.endsWith('.example.com') == true || url.contains('unsplash.com');
  }

  bool _hasUsableImageUrl(String? url) {
    final value = url?.trim();
    return value != null && value.isNotEmpty && !_isPlaceholderUrl(value);
  }
}
