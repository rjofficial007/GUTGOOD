import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/profile/presentation/widgets/profile_selection_widgets.dart';
import 'package:provider/provider.dart';

class CyclePhaseScreen extends StatefulWidget {
  const CyclePhaseScreen({super.key, this.currentPhase});
  final String? currentPhase;

  @override
  State<CyclePhaseScreen> createState() => _CyclePhaseScreenState();
}

class _CyclePhaseScreenState extends State<CyclePhaseScreen> {
  final Set<String> _selectedPhase = {};
  bool _isSaving = false;

  final List<SelectionOption> _phaseOptions = const [
    SelectionOption(label: AppStrings.phaseMenstrual, icon: AppIcons.droplet),
    SelectionOption(label: AppStrings.phaseFollicular, icon: AppIcons.flower),
    SelectionOption(label: AppStrings.phaseOvulatory, icon: AppIcons.sparkles),
    SelectionOption(label: AppStrings.phaseLuteal, icon: AppIcons.moon),
  ];

  @override
  void initState() {
    super.initState();
    if (widget.currentPhase != null) {
      _selectedPhase.add(widget.currentPhase!);
    }
  }

  Future<void> _save() async {
    if (_selectedPhase.isEmpty) return;

    setState(() => _isSaving = true);
    final phase = _selectedPhase.first;

    final notifier = context.read<ProfileNotifier>();
    if (notifier.profile != null) {
      final updatedProfile = notifier.profile!.copyWith(cyclePhase: phase, updatedAt: DateTime.now());
      await notifier.updateUserProfile(updatedProfile);
    }

    if (mounted) {
      setState(() => _isSaving = false);
      context.pop();
    }
  }

  void _togglePhase(String label) {
    setState(() {
      _selectedPhase
        ..clear()
        ..add(label);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const GutAppBar(title: AppStrings.cyclePhase, centerTitle: true),
    body: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AppSizes.p24, AppSizes.p16, AppSizes.p24, AppSizes.p24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ProfileSelectionHeader(title: AppStrings.bodyRhythm, subtitle: AppStrings.bodyRhythmSubtitle),
                Gap.h24,
                Text(AppStrings.selectCyclePhase, style: context.bodyBold),
                Gap.h12,
                for (final option in _phaseOptions) ...[SelectionOptionCard(option: option, selected: _selectedPhase.contains(option.label), onTap: () => _togglePhase(option.label)), Gap.h10],
                Gap.h10,
                Container(
                  padding: EdgeInsets.all(AppSizes.p14),
                  decoration: BoxDecoration(
                    color: context.appColorScheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(AppSizes.r16),
                    border: Border.all(color: context.appColorScheme.borderSubtle),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(AppIcons.info, size: AppSizes.icon16, color: context.appColorScheme.textMuted),
                      Gap.w10,
                      Expanded(
                        child: Text(AppStrings.cycleSyncHormonalPatterns, style: context.caption.copyWith(color: context.appColorScheme.textMuted)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _PhaseFooter(isLoading: _isSaving, isEnabled: _selectedPhase.isNotEmpty, onSave: _save),
      ],
    ),
  );
}

class _PhaseFooter extends StatelessWidget {
  const _PhaseFooter({required this.isLoading, required this.isEnabled, required this.onSave});

  final bool isLoading;
  final bool isEnabled;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(AppSizes.p24, AppSizes.p16, AppSizes.p24, AppSizes.p32),
    child: GutButton(label: AppStrings.saveChanges, isLoading: isLoading, onTap: isEnabled ? onSave : null),
  );
}
