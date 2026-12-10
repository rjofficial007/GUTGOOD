import 'package:cached_network_image/cached_network_image.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/services/pexels_service.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';

const _pexelsPreferenceKey = 'debug_use_pexels_food_images';
const _mealDbPreferenceKey = 'debug_use_themealdb_ingredient_images';

/// Pexels food images are disabled by default; Remote Config and
/// local preferences can manage or override this setting across launches.
final ValueNotifier<bool> usePexelsFoodImages = ValueNotifier(false);

/// TheMealDB ingredient images preference setting (enabled by default).
/// STRICTLY used for individual ingredient cutouts (e.g. Milk, Avocado, Tomatoes).
/// Complete food dishes, meal cards, and swap cards use Pexels/dish image search.
final ValueNotifier<bool> useTheMealDbIngredientImages = ValueNotifier(true);

Future<void>? _imageSourcePreferenceLoad;

Future<void> loadImageSourcePreference() => _imageSourcePreferenceLoad ??= () async {
  try {
    final prefs = sl<SharedPreferences>();
    usePexelsFoodImages.value = prefs.getBool(_pexelsPreferenceKey) ?? false;
    useTheMealDbIngredientImages.value = prefs.getBool(_mealDbPreferenceKey) ?? true;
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

Future<void> setUseTheMealDbIngredientImages(bool enabled) async {
  await loadImageSourcePreference();
  useTheMealDbIngredientImages.value = enabled;
  try {
    await sl<SharedPreferences>().setBool(_mealDbPreferenceKey, enabled);
  } catch (_) {
    // Keep the current session choice even if persistence fails.
  }
}

/// Generates a TheMealDB ingredient image URL if enabled.
/// STRICTLY for individual ingredient cutouts (e.g. Avocado, Tomatoes, Milk).
/// Never used for complete food dishes, meals, or swap cards.
String? getTheMealDbIngredientImageUrl(String ingredientName, {bool isSmall = true}) {
  if (!useTheMealDbIngredientImages.value) return null;
  final cleanName = ingredientName.trim().replaceAll(RegExp(r'\s+'), '%20');
  if (cleanName.isEmpty) return null;
  final suffix = isSmall ? '-Small.png' : '.png';
  return 'https://www.themealdb.com/images/ingredients/$cleanName$suffix';
}

/// Resolves a food image from Pexels, falling back to the existing image search.
Future<String> getDynamicImageUrl(String? keyword, {bool isIngredient = false, int fallbackWidth = 400, int fallbackHeight = 400, bool preferHighResolution = false}) async {
  await loadImageSourcePreference();
  if (usePexelsFoodImages.value) {
    final pexelsUrl = await PexelsService.getDynamicImageUrl(keyword, isIngredient: isIngredient, preferHighResolution: preferHighResolution);
    if (pexelsUrl != null) return pexelsUrl;
  }
  return getFallbackDynamicImageUrl(keyword, isIngredient: isIngredient, width: fallbackWidth, height: fallbackHeight);
}

/// Synchronous legacy URL fallback for non-widget callers.
String getFallbackFoodImageUrl(String? keyword) => getFallbackDynamicImageUrl(keyword);

/// Combines a dish name and an optional imageKeyword into an explicit, specific search term.
String resolveFoodImageKeyword({required String name, String? imageKeyword}) {
  final cleanName = name.trim();
  final cleanKeyword = (imageKeyword ?? '').replaceAll('_', ' ').trim();
  const junkKeywords = {'string', 'null', 'undefined', 'swap', 'swaps', 'item', 'card', 'none', 'unknown', 'image', 'photo', 'picture', 'foodid', 'alternative', 'placeholder'};

  final lowerKeyword = cleanKeyword.toLowerCase();
  if (cleanKeyword.isEmpty || junkKeywords.contains(lowerKeyword)) {
    return cleanName.isNotEmpty ? cleanName : 'healthy food dish photo';
  }

  final keywordWords = lowerKeyword.split(RegExp(r'\s+'));
  if (keywordWords.length <= 1) {
    if (cleanName.toLowerCase().contains(lowerKeyword)) {
      return cleanName;
    }
    return cleanName.isNotEmpty ? '$cleanName $cleanKeyword' : cleanKeyword;
  }

  return cleanKeyword;
}

/// Formats a search keyword to guarantee search engines (Bing, Pexels) return
/// actual food/fruit/dish/ingredient photography instead of corporate brands (e.g. Apple Store,
/// Target, Subway station), live animals (e.g. live turkey, kiwi bird), or places.
String formatFoodSearchQuery(String? keyword, {bool isIngredient = false}) {
  final clean = (keyword ?? '').replaceAll('_', ' ').replaceAll(RegExp(r'[^\w\s-]'), '').trim();
  final defaultFallback = isIngredient ? 'food ingredient photo' : 'healthy food dish photo';
  if (clean.isEmpty) return defaultFallback;

  final lower = clean.toLowerCase();
  const junkKeywords = {'string', 'null', 'undefined', 'swap', 'swaps', 'item', 'card', 'none', 'unknown', 'image', 'photo', 'picture', 'foodid', 'alternative', 'placeholder'};
  if (junkKeywords.contains(lower)) {
    return defaultFallback;
  }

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
    'sardine': 'canned sardine fish food',
    'sardines': 'canned sardine fish food',
    'grape': 'fresh grapes fruit photo',
    'grapes': 'fresh grapes fruit photo',
    'egg': 'cooked egg food dish',
    'eggs': 'cooked egg food dish',
    'upma': 'indian oats upma food dish',
    'khichdi': 'moong dal khichdi food dish',
    'oats': 'oatmeal porridge food dish',
    'sorbet': 'fruit sorbet dessert photo',
    'chia': 'chia seed pudding dessert photo',
    'taco': 'taco food dish',
    'tacos': 'tacos food dish',
    'paella': 'spanish paella rice dish photo',
    'falafel': 'falafel food dish photo',
    'hummus': 'hummus dip food photo',
    'smoothie': 'fruit smoothie drink photo',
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
    'herb',
    'herbs',
    'spice',
    'spices',
    'ingredient',
    'ingredients',
  };

  final words = lower.split(RegExp(r'\s+'));
  final hasFoodContext = words.any((word) => foodTerms.contains(word));

  if (!hasFoodContext) {
    return isIngredient ? '$clean ingredient photo' : '$clean food dish photo';
  }

  return clean;
}

/// Existing search URL retained as a graceful fallback if Pexels is unavailable.
String getFallbackDynamicImageUrl(String? keyword, {bool isIngredient = false, int width = 400, int height = 400}) {
  final query = formatFoodSearchQuery(keyword, isIngredient: isIngredient);
  return 'https://tse2.mm.bing.net/th?q=${Uri.encodeComponent(query)}&w=$width&h=$height&c=7&rs=1&p=0&dpr=2&pid=1.7';
}

/// Loads a supplied food image first, otherwise resolves one through Pexels.
class DynamicFoodImage extends StatefulWidget {
  const DynamicFoodImage({
    super.key,
    required this.keyword,
    this.isIngredient = false,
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
  final bool isIngredient;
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
  String? _fallbackPexelsUrl;
  bool _isFetchingPexelsFallback = false;
  bool _hasAttemptedPexelsFallback = false;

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
        oldWidget.isIngredient != widget.isIngredient ||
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
    _fallbackPexelsUrl = null;
    _isFetchingPexelsFallback = false;
    _hasAttemptedPexelsFallback = false;
    _imageUrlFuture = _hasUsableImageUrl(widget.imageUrl)
        ? null
        : getDynamicImageUrl(
            widget.keyword,
            isIngredient: widget.isIngredient,
            fallbackWidth: widget.fallbackWidth,
            fallbackHeight: widget.fallbackHeight,
            preferHighResolution: widget.preferHighResolution,
          );
  }

  Future<void> _tryPexelsFallback() async {
    if (_hasAttemptedPexelsFallback || _isFetchingPexelsFallback || !mounted) return;
    _isFetchingPexelsFallback = true;
    _hasAttemptedPexelsFallback = true;

    try {
      final pexelsUrl = await PexelsService.getDynamicImageUrl(widget.keyword, isIngredient: widget.isIngredient, preferHighResolution: widget.preferHighResolution);
      if (mounted && pexelsUrl != null && pexelsUrl.isNotEmpty) {
        setState(() {
          _fallbackPexelsUrl = pexelsUrl;
          _isFetchingPexelsFallback = false;
        });
      } else if (mounted) {
        setState(() {
          _isFetchingPexelsFallback = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isFetchingPexelsFallback = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final suppliedUrl = widget.imageUrl?.trim();
    if (suppliedUrl != null && suppliedUrl.isNotEmpty && !_isPlaceholderUrl(suppliedUrl)) {
      return _networkImage(context, suppliedUrl);
    }

    if (_fallbackPexelsUrl != null && _fallbackPexelsUrl!.isNotEmpty) {
      return _networkImage(context, _fallbackPexelsUrl!);
    }

    return FutureBuilder<String>(
      future: _imageUrlFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done || _isFetchingPexelsFallback) {
          return _placeholder(context);
        }
        final primaryUrl = snapshot.data ?? getFallbackDynamicImageUrl(widget.keyword, width: widget.fallbackWidth, height: widget.fallbackHeight);
        return _networkImage(context, primaryUrl);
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
    errorWidget: (_, _, _) {
      if (!_hasAttemptedPexelsFallback && !_isFetchingPexelsFallback) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _tryPexelsFallback());
        return _placeholder(context);
      }
      return GestureDetector(
        onTap: () {
          _hasAttemptedPexelsFallback = false;
          _tryPexelsFallback();
        },
        child: widget.errorWidget ?? const Icon(AppIcons.fastfoodOutlined),
      );
    },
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
    if (host == 'example.com' || host?.endsWith('.example.com') == true) return true;
    if (host == 'source.unsplash.com') return true; // Deprecated random Unsplash placeholder
    if (url.contains('via.placeholder.com') || url.contains('placeholder.com')) return true;
    return false;
  }

  bool _hasUsableImageUrl(String? url) {
    final value = url?.trim();
    return value != null && value.isNotEmpty && !_isPlaceholderUrl(value);
  }
}
