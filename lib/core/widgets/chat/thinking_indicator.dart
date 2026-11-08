import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:shimmer/shimmer.dart';

class ThinkingIndicator extends StatefulWidget {
  const ThinkingIndicator({
    super.key,
    this.label = 'Thinking…',
    this.followupLabel,
  });

  final String label;
  final String? followupLabel;

  @override
  State<ThinkingIndicator> createState() => _ThinkingIndicatorState();
}

class _ThinkingIndicatorState extends State<ThinkingIndicator>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _controller;
  bool _reduceMotion = false;
  bool _motionPreferenceInitialized = false;
  bool _showFollowup = false;
  Timer? _stageTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _scheduleFollowup();
  }

  @override
  void didUpdateWidget(covariant ThinkingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label ||
        oldWidget.followupLabel != widget.followupLabel) {
      _showFollowup = false;
      _scheduleFollowup();
    }
  }

  void _scheduleFollowup() {
    _stageTimer?.cancel();
    if (widget.followupLabel == null || widget.followupLabel == widget.label) {
      return;
    }
    _stageTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _showFollowup = true);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotionPreference();
  }

  @override
  void didChangeAccessibilityFeatures() => _syncMotionPreference(rebuild: true);

  void _syncMotionPreference({bool rebuild = false}) {
    final reduceMotion = AccessibilityMotion.shouldReduceMotion(context);
    if (_motionPreferenceInitialized && reduceMotion == _reduceMotion) {
      return;
    }

    _motionPreferenceInitialized = true;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _controller
        ..stop()
        ..value = 0.0;
    } else {
      _controller.repeat();
    }
    if (rebuild && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _stageTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeLabel = _showFollowup ? widget.followupLabel! : widget.label;
    return Semantics(
      label: activeLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...List.generate(
              3,
              (index) => AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  final delay = index * 0.2;
                  final progress = (_controller.value - delay).clamp(0.0, 1.0);
                  final offset =
                      -4.0 *
                      (progress > 0 && progress < 1
                          ? (progress * (1 - progress) * 4)
                          : 0);

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Transform.translate(
                      offset: Offset(0, offset),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: context.appColorScheme.textPrimary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Shimmer.fromColors(
              baseColor: context.appColorScheme.textMuted,
              highlightColor: context.appColorScheme.textPrimary,
              enabled: !_reduceMotion,
              child: Text(
                activeLabel,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: context.appColorScheme.textMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
