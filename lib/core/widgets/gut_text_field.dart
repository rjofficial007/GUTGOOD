import 'package:flutter/cupertino.dart' as cupertino;
import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_palette.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';

class GutTextField extends StatefulWidget {
  const GutTextField({
    super.key,
    this.controller,
    this.hintText,
    this.prefixIcon,
    this.keyboardType,
    this.autofocus = false,
    this.maxLines = 1,
    this.minLines,
    this.enabled = true,
    this.onChanged,
    this.onSubmitted,
    this.style,
    this.borderless = false,
    this.borderRadius = 12.0,
    this.contentPadding,
    this.textCapitalization = TextCapitalization.none,
    this.obscureText = false,
    this.cursorColor,
    this.hintColor,
    this.showClearButton = true,
  });

  final TextEditingController? controller;
  final String? hintText;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final bool autofocus;
  final int? maxLines;
  final int? minLines;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final TextStyle? style;
  final bool borderless;
  final double borderRadius;
  final EdgeInsetsGeometry? contentPadding;
  final TextCapitalization textCapitalization;
  final bool obscureText;
  final Color? cursorColor;
  final Color? hintColor;
  final bool showClearButton;

  @override
  State<GutTextField> createState() => _GutTextFieldState();
}

class _GutTextFieldState extends State<GutTextField> {
  TextEditingController? _internalController;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_internalController ??= TextEditingController());

  @override
  void didUpdateWidget(covariant GutTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != null && widget.controller == null) {
      _internalController ??= TextEditingController();
      _internalController!.value = oldWidget.controller!.value;
    }
  }

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final field = widget;
    final controller = _effectiveController;
    final inputStyle = field.style ?? context.body;

    if (Theme.of(context).platform == TargetPlatform.iOS) {
      final colors = context.appColorScheme;
      return cupertino.CupertinoTextField(
        controller: controller,
        autofocus: field.autofocus,
        keyboardType: field.keyboardType,
        textCapitalization: field.textCapitalization,
        maxLines: field.obscureText ? 1 : field.maxLines,
        minLines: field.obscureText ? null : field.minLines,
        obscureText: field.obscureText,
        enabled: field.enabled,
        onChanged: field.onChanged,
        onSubmitted: (_) => field.onSubmitted?.call(),
        style: inputStyle.copyWith(color: inputStyle.color ?? colors.textPrimary),
        placeholder: field.hintText,
        placeholderStyle: inputStyle.copyWith(
          color: field.hintColor ?? colors.textDisabled,
        ),
        prefix: field.prefixIcon == null
            ? null
            : Padding(
                padding: EdgeInsetsDirectional.only(
                  start: AppSizes.p12,
                  end: AppSizes.p8,
                ),
                child: Icon(
                  field.prefixIcon,
                  size: AppSizes.icon20,
                  color: colors.textMuted,
                ),
              ),
        clearButtonMode: cupertino.OverlayVisibilityMode.never,
        suffix: field.showClearButton && !field.obscureText
            ? ValueListenableBuilder<TextEditingValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  if (value.text.isEmpty) return const SizedBox.shrink();
                  return IconButton(
                    tooltip: 'Clear text',
                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    onPressed: field.enabled
                        ? () {
                            final hadText = controller.text.isNotEmpty;
                            controller.clear();
                            if (hadText) field.onChanged?.call(controller.text);
                          }
                        : null,
                    icon: Icon(
                      AppIcons.x,
                      size: 18,
                      color: colors.textMuted,
                    ),
                  );
                },
              )
            : null,
        padding: field.contentPadding ??
            EdgeInsets.symmetric(
              vertical: AppSizes.p18,
              horizontal: AppSizes.p18,
            ),
        cursorColor: field.cursorColor ?? colors.textPrimary,
        decoration: field.borderless
            ? null
            : BoxDecoration(
                color: colors.elevatedSurface,
                borderRadius: BorderRadius.circular(field.borderRadius.r),
                border: Border.all(color: colors.border),
              ),
      );
    }

    final colors = context.appColorScheme;
    final clearButton = field.showClearButton && !field.obscureText
        ? ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) {
              if (value.text.isEmpty) return const SizedBox.shrink();

              return IconButton(
                tooltip: 'Clear text',
                constraints: const BoxConstraints(
                  minWidth: 44,
                  minHeight: 44,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                onPressed: field.enabled
                    ? () {
                        final hadText = controller.text.isNotEmpty;
                        controller.clear();
                        if (hadText) field.onChanged?.call(controller.text);
                      }
                    : null,
                icon: Icon(
                  AppIcons.x,
                  size: 18,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white.withValues(alpha: 0.2)
                      : Colors.black.withValues(alpha: 0.2),
                ),
              );
            },
          )
        : null;

    return TextField(
      controller: controller,
      autofocus: field.autofocus,
      keyboardType: field.keyboardType,
      textCapitalization: field.textCapitalization,
      maxLines: field.obscureText ? 1 : field.maxLines,
      minLines: field.obscureText ? null : field.minLines,
      obscureText: field.obscureText,
      enabled: field.enabled,
      onChanged: field.onChanged,
      onSubmitted: (_) => field.onSubmitted?.call(),
      style: inputStyle.copyWith(color: inputStyle.color ?? colors.textPrimary),
      cursorColor: field.cursorColor ?? colors.textPrimary,
      decoration: InputDecoration(
        hintText: field.hintText,
        hintStyle: inputStyle.copyWith(
          color: field.hintColor ?? colors.textDisabled,
        ),
        prefixIcon: field.prefixIcon == null
            ? null
            : Padding(
                padding: EdgeInsetsDirectional.only(
                  start: AppSizes.p12,
                  end: AppSizes.p8,
                ),
                child: Icon(
                  field.prefixIcon,
                  size: AppSizes.icon20,
                  color: colors.textMuted,
                ),
              ),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 40,
          minHeight: 40,
        ),
        suffixIcon: clearButton,
        suffixIconConstraints: clearButton == null
            ? null
            : const BoxConstraints(minWidth: 0, minHeight: 0),
        filled: !field.borderless,
        fillColor: field.borderless ? AppPalette.transparent : colors.elevatedSurface,
        contentPadding: field.contentPadding ??
            EdgeInsets.symmetric(
              vertical: AppSizes.p18,
              horizontal: AppSizes.p18,
            ),
        border: _buildBorder(context, colors.border),
        enabledBorder: _buildBorder(context, colors.border),
        focusedBorder: _buildBorder(context, colors.border),
        disabledBorder: _buildBorder(context, colors.borderSubtle),
      ),
    );
  }

  InputBorder _buildBorder(BuildContext context, Color color, {double width = 1.0}) {
    if (widget.borderless) return InputBorder.none;

    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(widget.borderRadius.r),
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
