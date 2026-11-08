import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gutgood/core/constants/app_assets.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/gut_app_bar.dart';
import 'package:gutgood/features/profile/presentation/data/cycle_sync_data.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:provider/provider.dart';

class CycleSyncDetailsScreen extends StatefulWidget {
  const CycleSyncDetailsScreen({super.key, this.initialPhase});

  final String? initialPhase;

  @override
  State<CycleSyncDetailsScreen> createState() => _CycleSyncDetailsScreenState();
}

class _CycleSyncDetailsScreenState extends State<CycleSyncDetailsScreen> with WidgetsBindingObserver {
  Timer? _dayBoundaryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleDayBoundaryRefresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _scheduleDayBoundaryRefresh();
    }
  }

  void _scheduleDayBoundaryRefresh() {
    _dayBoundaryTimer?.cancel();
    final now = DateTime.now();
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    _dayBoundaryTimer = Timer(nextDay.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _scheduleDayBoundaryRefresh();
    });
  }

  @override
  void dispose() {
    _dayBoundaryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final profile = Provider.of<ProfileNotifier?>(context)?.profile;
    final phase = profile?.cyclePhase ?? widget.initialPhase;
    final hasPhase = phase?.trim().isNotEmpty == true;
    final phaseIndex = hasPhase ? cyclePhaseIndex(phase) : -1;
    final guidance = cycleGuidanceFor(phaseIndex);
    final lastConfirmedAt = profile?.cyclePhaseLastConfirmedAt?.toLocal();
    final today = DateUtils.dateOnly(DateTime.now());
    final daysSinceConfirmation = lastConfirmedAt == null ? null : today.difference(DateUtils.dateOnly(lastConfirmedAt)).inDays.clamp(0, 9999).toInt();
    final isCheckInDue = !hasPhase || daysSinceConfirmation == null || daysSinceConfirmation >= 7;
    final dismissedAt = profile?.cyclePhaseCheckInDismissedAt?.toLocal();
    final isDismissedToday = dismissedAt != null && DateUtils.isSameDay(today, dismissedAt);
    final shouldShowCheckIn = isCheckInDue && !isDismissedToday;
    final checkInLabel = !hasPhase
        ? 'SET YOUR PHASE'
        : daysSinceConfirmation == null
        ? 'PHASE CHECK-IN'
        : 'IT’S BEEN $daysSinceConfirmation ${daysSinceConfirmation == 1 ? 'DAY' : 'DAYS'}';

    return Scaffold(
      backgroundColor: colors.cardBackground,
      appBar: const GutAppBar(title: 'Cycle Sync', centerTitle: true),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 28.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CurrentPhaseCard(
                      phase: guidance.phase,
                      description: guidance.description,
                      checkInLabel: checkInLabel,
                      hasPhase: hasPhase,
                      showCheckIn: shouldShowCheckIn,
                      onStillSame: () => _dismissCyclePhaseCheckIn(context),
                      onUpdatePhase: () => _showCyclePhasePicker(context, phase),
                    ),
                    if (hasPhase) ...[Gap.h12, _CommonSymptomsSection(items: guidance.symptoms, phaseIndex: phaseIndex)],
                    Gap.h14,
                    _PhaseBenefits(items: guidance.benefits),
                    Gap.h20,
                    _NutritionFocusSection(items: guidance.focus),
                    Gap.h18,
                    _FoodSection(title: 'Foods to Include', items: guidance.include, accent: const Color(0xFF159B63), phaseIndex: phaseIndex),
                    Gap.h18,
                    _FoodSection(title: 'Foods to Limit', items: guidance.limit, accent: const Color(0xFFE98239), phaseIndex: phaseIndex, isLimit: true),
                    Gap.h16,
                    Text(
                      'General food guidance for your selected phase.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: colors.textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CurrentPhaseCard extends StatelessWidget {
  const _CurrentPhaseCard({
    required this.phase,
    required this.description,
    required this.checkInLabel,
    required this.hasPhase,
    required this.showCheckIn,
    required this.onStillSame,
    required this.onUpdatePhase,
  });

  final String phase;
  final String description;
  final String checkInLabel;
  final bool hasPhase;
  final bool showCheckIn;
  final VoidCallback onStillSame;
  final VoidCallback onUpdatePhase;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24.w),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: Theme.of(context).brightness == Brightness.dark ? const [Color(0xFF2B1D25), Color(0xFF211820)] : const [Color(0xFFFFF5F8), Color(0xFFFFEAF1)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.all(12.w),
            child: Stack(
              children: [
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) => Align(
                      alignment: Alignment.centerRight,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: 0.78,
                          child: Image.asset(AppAssets.cycleSync, height: constraints.maxHeight, fit: BoxFit.fitHeight),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40.w,
                      height: 40.w,
                      decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF4A2D3B) : const Color(0xFFFFDCE8), shape: BoxShape.circle),
                      alignment: Alignment.center,
                      child: Icon(AppIcons.flower, size: 24.w, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFF8FB5) : const Color(0xFFE84B83)),
                    ),
                    Gap.w14,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CYCLE SYNC',
                            style: AppTextStyles.resolve(AppTextRole.label, weight: AppTextWeight.bold, letterSpacing: 0.8).copyWith(color: context.appColorScheme.textSecondary),
                          ),
                          Text(
                            phase,
                            style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
                          ),
                          Gap.h2,
                          Padding(
                            padding: const EdgeInsets.only(right: 85.0),
                            child: Text(
                              description,
                              style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.45).copyWith(color: context.appColorScheme.textSecondary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (showCheckIn) _CyclePhaseCheckInCard(label: checkInLabel, hasPhase: hasPhase, onStillSame: onStillSame, onUpdatePhase: onUpdatePhase),
        ],
      ),
    ),
  );
}

class _CyclePhaseCheckInCard extends StatelessWidget {
  const _CyclePhaseCheckInCard({required this.label, required this.hasPhase, required this.onStillSame, required this.onUpdatePhase});

  final String label;
  final bool hasPhase;
  final VoidCallback onStillSame;
  final VoidCallback onUpdatePhase;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: EdgeInsets.all(5.w),
    padding: EdgeInsets.fromLTRB(14.w, 16.h, 14.w, 12.h),
    decoration: BoxDecoration(color: context.appColorScheme.elevatedSurface, borderRadius: BorderRadius.circular(18.w)),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF302849) : const Color(0xFFF0ECFF), shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(AppIcons.calendar, size: 24.w, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFB6A7FF) : const Color(0xFF6545D8)),
                  Positioned(
                    bottom: 5.w,
                    child: Icon(AppIcons.refreshCw, size: 9.w, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFB6A7FF) : const Color(0xFF6545D8)),
                  ),
                ],
              ),
            ),
            Gap.w12,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.resolve(AppTextRole.label, weight: AppTextWeight.bold, letterSpacing: 0.8).copyWith(color: context.appColorScheme.textMuted),
                  ),
                  Gap.h2,
                  Text(
                    hasPhase ? 'Has your cycle phase changed?' : 'Choose your cycle phase',
                    style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
                  ),
                  Gap.h2,
                  Text(
                    hasPhase ? 'Make sure your insights stay personalized.' : 'Choose a phase to personalize your food guidance.',
                    style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold, height: 1.35).copyWith(color: context.appColorScheme.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        Gap.h12,
        if (hasPhase)
          Row(
            children: [
              Expanded(
                child: _CyclePhaseActionButton(label: 'Still the same', isPrimary: false, onTap: onStillSame),
              ),
              Gap.w8,
              Expanded(
                child: _CyclePhaseActionButton(label: 'Update phase', onTap: onUpdatePhase),
              ),
            ],
          )
        else
          SizedBox(
            width: double.infinity,
            child: _CyclePhaseActionButton(label: 'Update phase', onTap: onUpdatePhase),
          ),
      ],
    ),
  );
}

class _CyclePhaseActionButton extends StatelessWidget {
  const _CyclePhaseActionButton({required this.label, required this.onTap, this.isPrimary = true, this.isEnabled = true});

  final String label;
  final VoidCallback onTap;
  final bool isPrimary;
  final bool isEnabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(10.w);
    return Material(
      color: Colors.transparent,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: isPrimary && isEnabled
            ? BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Color(0xFF714BE6), Color(0xFF6844DC)]),
                borderRadius: radius,
              )
            : BoxDecoration(color: isDark ? const Color(0xFF303039) : const Color(0xFFF0F0F0), borderRadius: radius),
        child: InkWell(
          borderRadius: radius,
          onTap: isEnabled ? onTap : null,
          child: SizedBox(
            height: 44.h,
            child: Center(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: isPrimary && isEnabled ? Colors.white : colors.textPrimary),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _dismissCyclePhaseCheckIn(BuildContext context) async {
  try {
    await context.read<ProfileNotifier>().dismissCyclePhaseCheckInForToday();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save your check-in. Please try again.')));
    }
  }
}

Future<void> _showCyclePhasePicker(BuildContext context, String? currentPhase) async {
  final selectedPhase = await showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CyclePhasePickerSheet(currentPhase: currentPhase),
  );
  if (selectedPhase == null || !context.mounted) return;

  try {
    await context.read<ProfileNotifier>().updateCyclePhase(selectedPhase);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not update your phase. Please try again.')));
    }
  }
}

class _CyclePhasePickerSheet extends StatefulWidget {
  const _CyclePhasePickerSheet({required this.currentPhase});

  final String? currentPhase;

  @override
  State<_CyclePhasePickerSheet> createState() => _CyclePhasePickerSheetState();
}

class _CyclePhasePickerSheetState extends State<_CyclePhasePickerSheet> {
  static const _phases = [AppStrings.phaseMenstrual, AppStrings.phaseFollicular, AppStrings.phaseOvulatory, AppStrings.phaseLuteal];

  String? _selectedPhase;

  @override
  void initState() {
    super.initState();
    final current = widget.currentPhase?.trim().toLowerCase();
    for (final phase in _phases) {
      if (phase.toLowerCase() == current) {
        _selectedPhase = phase;
        break;
      }
    }
  }

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.appColorScheme.elevatedSurface,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.w)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 20.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36.w,
                height: 4.h,
                decoration: BoxDecoration(color: context.appColorScheme.border, borderRadius: BorderRadius.circular(100.w)),
              ),
            ),
            Gap.h16,
            Text(
              'Update your phase',
              style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
            ),
            Gap.h4,
            Text(
              'Choose the phase that best reflects where you are today.',
              style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textSecondary),
            ),
            Gap.h14,
            for (final phase in _phases) ...[_CyclePhaseOption(label: phase, icon: _phaseIcon(phase), selected: _selectedPhase == phase, onTap: () => setState(() => _selectedPhase = phase)), Gap.h8],
            Gap.h6,
            SizedBox(
              width: double.infinity,
              child: _CyclePhaseActionButton(label: 'Save phase', isEnabled: _selectedPhase != null, onTap: () => Navigator.of(context).pop(_selectedPhase)),
            ),
          ],
        ),
      ),
    ),
  );
}

class _CyclePhaseOption extends StatelessWidget {
  const _CyclePhaseOption({required this.label, required this.icon, required this.selected, required this.onTap});

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFF302849) : const Color(0xFFF2EEFF)) : context.appColorScheme.cardBackground,
    borderRadius: BorderRadius.circular(14.w),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14.w),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14.w),
          border: Border.all(color: selected ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFFB6A7FF) : const Color(0xFF6844DC)) : context.appColorScheme.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20.w, color: selected ? (Theme.of(context).brightness == Brightness.dark ? const Color(0xFFB6A7FF) : const Color(0xFF6844DC)) : context.appColorScheme.textMuted),
            Gap.w10,
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
              ),
            ),
            if (selected) Icon(AppIcons.check, size: 18.w, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFB6A7FF) : const Color(0xFF6844DC)),
          ],
        ),
      ),
    ),
  );
}

IconData _phaseIcon(String phase) => switch (cyclePhaseIndex(phase)) {
  0 => AppIcons.droplet,
  1 => AppIcons.flower,
  2 => AppIcons.sparkles,
  _ => AppIcons.moon,
};

class _PhaseBenefits extends StatelessWidget {
  const _PhaseBenefits({required this.items});

  final List<CycleBenefit> items;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var index = 0; index < items.length; index++) ...[
        if (index > 0) Gap.w8,
        Expanded(
          child: Container(
            height: 92.h,
            padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? _darkTint(context.appColorScheme.elevatedSurface, items[index].color) : items[index].background,
              borderRadius: BorderRadius.circular(18.w),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(items[index].icon, size: 24.w, color: items[index].color),
                Gap.h6,
                Text(
                  items[index].label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
                ),
              ],
            ),
          ),
        ),
      ],
    ],
  );
}

Color _darkTint(Color surface, Color accent) => Color.alphaBlend(accent.withValues(alpha: 0.18), surface);

class _CommonSymptomsSection extends StatelessWidget {
  const _CommonSymptomsSection({required this.items, required this.phaseIndex});

  final List<CycleSymptom> items;
  final int phaseIndex;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const accent = Color(0xFFE84B83);

    return Container(
      padding: EdgeInsets.fromLTRB(14.w, 13.h, 14.w, 12.h),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: isDark ? const [Color(0xFF2B1D25), Color(0xFF211820)] : const [Color(0xFFFFF5F8), Color(0xFFFFEAF1)]),
        borderRadius: BorderRadius.circular(22.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Common Symptoms',
            style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
          ),
          Gap.h10,
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var index = 0; index < items.length; index++)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2.w),
                    child: Column(
                      children: [
                        Container(
                          width: 42.w,
                          height: 42.w,
                          decoration: BoxDecoration(color: isDark ? _darkTint(colors.elevatedSurface, accent) : accent.withValues(alpha: 0.09), shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Icon(items[index].icon, size: 22.w, color: accent),
                        ),
                        Gap.h6,
                        Text(
                          items[index].label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary, height: 1.15),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NutritionFocusSection extends StatelessWidget {
  const _NutritionFocusSection({required this.items});

  final List<CycleGuidanceItem> items;

  @override
  Widget build(BuildContext context) => _SectionCard(
    title: 'Nutrition Focus',
    child: Column(
      children: [
        for (var index = 0; index < items.length; index++) ...[
          if (index > 0) Gap.h10,
          Row(
            children: [
              _GuidanceIcon(item: items[index], size: 48),
              Gap.w12,
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      items[index].title,
                      style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
                    ),
                    Text(
                      items[index].description,
                      style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _FoodSection extends StatelessWidget {
  const _FoodSection({required this.title, required this.items, required this.accent, this.phaseIndex, this.isLimit = false});

  final String title;
  final List<CycleFoodItem> items;
  final Color accent;
  final int? phaseIndex;
  final bool isLimit;

  @override
  Widget build(BuildContext context) => _SectionCard(
    title: title,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < items.length; index++) ...[
          if (index > 0) Gap.w8,
          Expanded(
            child: _FoodTile(
              item: items[index],
              accent: accent,
              onTap: phaseIndex == null ? null : () => _showCycleFoodDetails(context, items[index], phaseIndex!, isLimit: isLimit),
            ),
          ),
        ],
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(14.w),
    decoration: BoxDecoration(
      color: context.appColorScheme.elevatedSurface,
      borderRadius: BorderRadius.circular(22.w),
      border: Border.all(color: context.appColorScheme.border.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.85 : 0.45)),
      boxShadow: Theme.of(context).brightness == Brightness.dark ? const [] : [BoxShadow(color: const Color(0xFF4A3440).withValues(alpha: 0.035), blurRadius: 14.w, offset: Offset(0, 4.h))],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
        ),
        Gap.h8,
        child,
      ],
    ),
  );
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.item, required this.accent, this.onTap});

  final CycleFoodItem item;
  final Color accent;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14.w),
      child: Padding(
        padding: EdgeInsets.only(bottom: 2.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              height: 68.h,
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark ? _darkTint(context.appColorScheme.elevatedSurface, accent) : accent.withValues(alpha: 0.09),
                borderRadius: BorderRadius.circular(14.w),
              ),
              clipBehavior: Clip.antiAlias,
              child: item.imageAsset == null
                  ? Center(
                      child: Text(item.emoji, style: TextStyle(fontSize: 34.sp)),
                    )
                  : Image.asset(
                      item.imageAsset!,
                      width: double.infinity,
                      height: 68.h,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Center(
                        child: Text(item.emoji, style: TextStyle(fontSize: 34.sp)),
                      ),
                    ),
            ),
            Gap.h6,
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: context.appColorScheme.textPrimary),
            ),
            Text(
              item.note,
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textSecondary),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _showCycleFoodDetails(BuildContext context, CycleFoodItem item, int phaseIndex, {bool isLimit = false}) async {
  final details = cycleFoodDetailFor(item.name, isLimit: isLimit);
  if (details == null) return;

  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _CycleFoodDetailsSheet(item: item, details: details, phase: cycleGuidanceFor(phaseIndex).phase, isLimit: isLimit),
  );
}

class _CycleFoodDetailsSheet extends StatelessWidget {
  const _CycleFoodDetailsSheet({required this.item, required this.details, required this.phase, this.isLimit = false});

  final CycleFoodItem item;
  final CycleFoodDetail details;
  final String phase;
  final bool isLimit;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final imageHeight = 238.h;
    final sheetHeight = MediaQuery.sizeOf(context).height * 0.9;

    return SizedBox(
      height: sheetHeight,
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26.w)),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: imageHeight,
              child: item.imageAsset == null
                  ? ColoredBox(
                      color: colors.softSuccess,
                      child: Center(
                        child: Text(item.emoji, style: TextStyle(fontSize: 72.sp)),
                      ),
                    )
                  : Image.asset(item.imageAsset!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
            ),
            Positioned(
              top: imageHeight - 26.h,
              left: 0,
              right: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.elevatedSurface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24.w)),
                ),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 24.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: AppTextStyles.resolve(AppTextRole.titleLarge, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                      ),
                      Gap.h4,
                      Text(
                        details.descriptionFor(phase),
                        style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.semibold).copyWith(color: colors.textSecondary, height: 1.4),
                      ),
                      Gap.h12,
                      Wrap(
                        spacing: 8.w,
                        runSpacing: 8.h,
                        children: [
                          for (final entry in details.nutrients.asMap().entries)
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 13.w, vertical: 7.h),
                              decoration: BoxDecoration(color: cycleTagBackground(entry.key), borderRadius: BorderRadius.circular(100.w)),
                              child: Text(
                                entry.value,
                                style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: cycleTagForeground(entry.key)),
                              ),
                            ),
                        ],
                      ),
                      Gap.h14,
                      Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                      Gap.h14,
                      Text(
                        isLimit ? 'Why to limit' : 'Why it helps',
                        style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                      ),
                      Gap.h8,
                      for (final reason in details.reasonsFor(phase)) ...[
                        Padding(
                          padding: EdgeInsets.only(bottom: 8.h),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(top: 2.h),
                                child: Icon(isLimit ? AppIcons.x : AppIcons.check, size: 18.w, color: isLimit ? const Color(0xFFEA4778) : const Color(0xFF21A45D)),
                              ),
                              Gap.w10,
                              Expanded(
                                child: Text(
                                  reason,
                                  style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: colors.textSecondary, height: 1.35),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Gap.h12,
                      Divider(height: 1, thickness: 1, color: colors.borderSubtle),
                      Gap.h14,
                      Text(
                        isLimit ? 'Better alternatives' : 'Ways to enjoy',
                        style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: colors.textPrimary),
                      ),
                      Gap.h8,
                      for (final way in details.ways)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 4.h),
                          child: Row(
                            children: [
                              Container(
                                width: 48.w,
                                height: 48.w,
                                decoration: BoxDecoration(color: const Color(0xFF159B63).withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12.w)),
                                alignment: Alignment.center,
                                clipBehavior: Clip.antiAlias,
                                child: Image.asset(
                                  way.imageAsset ?? item.imageAsset!,
                                  width: 48.w,
                                  height: 48.w,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Center(
                                    child: Text(way.emoji, style: TextStyle(fontSize: 23.sp)),
                                  ),
                                ),
                              ),
                              Gap.w12,
                              Expanded(
                                child: Text(
                                  way.label,
                                  style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.semibold).copyWith(color: colors.textPrimary),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 14.h,
              right: 16.w,
              child: Material(
                color: colors.elevatedSurface,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pop(),
                  child: SizedBox(
                    width: 42.w,
                    height: 42.w,
                    child: Icon(AppIcons.x, size: 21.w, color: colors.textPrimary),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuidanceIcon extends StatelessWidget {
  const _GuidanceIcon({required this.item, this.size = 46});

  final CycleGuidanceItem item;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size.w,
    height: size.w,
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark ? _darkTint(context.appColorScheme.elevatedSurface, item.color) : item.color.withValues(alpha: 0.1),
      shape: BoxShape.circle,
    ),
    alignment: Alignment.center,
    child: Icon(item.icon, size: (size * 0.48).w, color: item.color),
  );
}
