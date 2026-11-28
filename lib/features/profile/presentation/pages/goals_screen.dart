import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_config_data.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/profile/presentation/widgets/profile_selection_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key, required this.activeGoals});
  final List<String> activeGoals;

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  final Set<String> _selectedGoals = {};
  bool _isSaving = false;

  final List<SelectionOption> _goalOptions = AppConfigData.goalOptions;

  @override
  void initState() {
    super.initState();
    _selectedGoals.addAll(widget.activeGoals);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    var saved = false;

    try {
      final notifier = context.read<ProfileNotifier>();
      final profile = notifier.profile;
      if (profile == null) throw StateError('The profile is not loaded yet.');
      final updatedProfile = profile.copyWith(goals: _selectedGoals.toList(), updatedAt: DateTime.now());
      await notifier.updateUserProfile(updatedProfile);
      saved = true;
    } catch (error, stackTrace) {
      AppLogger.error('Failed to save goals.', error: error, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.errorGeneral)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }

    if (saved && mounted) context.pop();
  }

  void _toggleGoal(String label) {
    setState(() {
      if (_selectedGoals.contains(label)) {
        _selectedGoals.remove(label);
      } else {
        _selectedGoals.add(label);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    appBar: const GutAppBar(title: '', centerTitle: true),
    body: Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(AppSizes.p24, AppSizes.p16, AppSizes.p24, AppSizes.p24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const ProfileSelectionHeader(title: AppStrings.onboardingGoalsTitle, subtitle: AppStrings.updatePreferencesSubtitle),
                Gap.h32,
                ProfileSelectionOptions(options: _goalOptions, selectedValues: _selectedGoals, onToggle: _toggleGoal),
              ],
            ),
          ),
        ),
        ProfileSelectionFooter(isLoading: _isSaving, onSave: _save),
      ],
    ),
  );
}
