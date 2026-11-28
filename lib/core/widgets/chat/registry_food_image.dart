import 'package:cached_network_image/cached_network_image.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Displays the canonical stored food image in the chat strip.
class RegistryFoodImage extends StatelessWidget {
  const RegistryFoodImage({super.key, required this.fullUrl, required this.size, required this.dark});

  final String fullUrl;
  final double size;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(height: size, width: size, color: dark ? AppPalette.white15 : context.appColorScheme.elevatedSurface);
    return CachedNetworkImage(
      imageUrl: fullUrl,
      height: size,
      width: size,
      fit: BoxFit.cover,
      memCacheWidth: (size * 2).round(),
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => Container(
        height: size,
        width: size,
        color: context.appColorScheme.elevatedSurface,
        child: Icon(AppIcons.image, color: context.appColorScheme.textMuted),
      ),
    );
  }
}
