import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/utils/accessibility_motion.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

class ThinkingIndicator extends StatefulWidget {
  const ThinkingIndicator({super.key, this.label = 'Thinking…', this.followupLabel, this.labels, this.stageDuration = const Duration(seconds: 2)});

  final String label;
  final String? followupLabel;
  final List<String>? labels;
  final Duration stageDuration;

  @override
  State<ThinkingIndicator> createState() => _ThinkingIndicatorState();
}

class _ThinkingIndicatorState extends State<ThinkingIndicator> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _controller;
  bool _reduceMotion = false;
  bool _motionPreferenceInitialized = false;
  int _currentStageIndex = 0;
  Timer? _stageTimer;

  List<String> get _activeLabels {
    if (widget.labels != null && widget.labels!.isNotEmpty) {
      return widget.labels!;
    }
    if (widget.followupLabel != null && widget.followupLabel != widget.label) {
      return [widget.label, widget.followupLabel!];
    }
    return [widget.label];
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
    _scheduleStageTimer();
  }

  @override
  void didUpdateWidget(covariant ThinkingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.labels, widget.labels) || oldWidget.label != widget.label || oldWidget.followupLabel != widget.followupLabel) {
      _currentStageIndex = 0;
      _scheduleStageTimer();
    }
  }

  void _scheduleStageTimer() {
    _stageTimer?.cancel();
    final labels = _activeLabels;
    if (labels.length <= 1) return;

    final interval = widget.labels == null ? const Duration(seconds: 4) : widget.stageDuration;

    _stageTimer = Timer.periodic(interval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_currentStageIndex < labels.length - 1) {
        setState(() {
          _currentStageIndex++;
        });
      } else {
        timer.cancel();
      }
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
    final labels = _activeLabels;
    final activeLabel = _currentStageIndex < labels.length ? labels[_currentStageIndex] : labels.last;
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
                  final offset = -4.0 * (progress > 0 && progress < 1 ? (progress * (1 - progress) * 4) : 0);

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Transform.translate(
                      offset: Offset(0, offset),
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(color: context.appColorScheme.textPrimary, shape: BoxShape.circle),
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
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.appColorScheme.textMuted, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
