import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/chat/image_preview_dialog.dart';
import 'package:gutgood/features/chat/presentation/widgets/chat_components.dart';

const _onePixelPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0B, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x60, 0x00, 0x02, 0x00,
  0x00, 0x05, 0x00, 0x01, 0xA5, 0xF6, 0x45, 0x40, 0x00, 0x00, 0x00, 0x00,
  0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

void main() {
  testWidgets('iOS attachment remove target is 44pt and sits outside the image', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: AttachmentPreview(
                  bytes: Uint8List.fromList(_onePixelPng),
                  heroTag: 'attachment-test',
                  onRemove: () {},
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final removeTarget = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == AppStrings.removeAttachment &&
          widget.properties.button == true,
    );
    final targetRect = tester.getRect(removeTarget);
    final imageRect = tester.getRect(find.byType(Image));
    final previewTarget = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == AppStrings.openImagePreview &&
          widget.properties.button == true,
    );

    expect(targetRect.size, const Size(44, 44));
    expect(targetRect.left, greaterThanOrEqualTo(imageRect.right));
    expect(tester.getSize(previewTarget), const Size(60, 60));
    expect(tester.widget<Semantics>(previewTarget).properties.onTap, isNotNull);
    expect(tester.widget<Semantics>(previewTarget).excludeSemantics, isTrue);
    expect(tester.widget<Semantics>(removeTarget).properties.onTap, isNotNull);
    expect(tester.widget<Semantics>(removeTarget).excludeSemantics, isTrue);
  });

  testWidgets('image preview route is immediate when animations are disabled', (
    tester,
  ) async {
    final observer = _RouteObserver();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        navigatorObservers: [observer],
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(375, 667),
            disableAnimations: true,
          ),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: AttachmentPreview(
                  bytes: Uint8List.fromList(_onePixelPng),
                  heroTag: 'reduced-motion-preview',
                  onRemove: () {},
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Image).first);
    await tester.pump();

    final route = observer.lastPushed;
    expect(route, isA<PageRoute<dynamic>>());
    final previewRoute = route! as PageRoute<dynamic>;
    expect(previewRoute.transitionDuration, Duration.zero);
    expect(previewRoute.reverseTransitionDuration, Duration.zero);
    expect(find.byType(ImagePreviewDialog), findsOneWidget);
  });

  testWidgets('iOS image-preview close control has a 44pt target', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 667)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return ImagePreviewDialog(
                localImages: [Uint8List.fromList(_onePixelPng)],
                initialIndex: 0,
                heroTag: 'image-preview-test',
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final closeTarget = find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.label == AppStrings.close &&
          widget.properties.button == true,
    );
    expect(tester.getSize(closeTarget), const Size(44, 44));
  });
}

class _RouteObserver extends NavigatorObserver {
  Route<dynamic>? lastPushed;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    lastPushed = route;
    super.didPush(route, previousRoute);
  }
}
