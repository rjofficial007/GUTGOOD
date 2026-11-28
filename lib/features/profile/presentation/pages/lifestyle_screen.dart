import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_config_data.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/models/user/selection_option.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/profile/presentation/widgets/profile_selection_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class LifestyleScreen extends StatefulWidget {
  const LifestyleScreen({super.key, required this.activeLifestyle});
  final List<String> activeLifestyle;

  @override
  State<LifestyleScreen> createState() => _LifestyleScreenState();
}

class _LifestyleScreenState extends State<LifestyleScreen> {
  final Set<String> _selectedLifestyle = {};
  bool _isSaving = false;

  final List<SelectionOption> _lifestyleOptions = AppConfigData.lifestyleOptions;

  @override
  void initState() {
    super.initState();
    _selectedLifestyle.addAll(widget.activeLifestyle);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    var saved = false;

    try {
      final notifier = context.read<ProfileNotifier>();
      final profile = notifier.profile;
      if (profile == null) throw StateError('The profile is not loaded yet.');
      final updatedProfile = profile.copyWith(lifestyle: _selectedLifestyle.toList(), updatedAt: DateTime.now());
      await notifier.updateUserProfile(updatedProfile);
      saved = true;
    } catch (error, stackTrace) {
      AppLogger.error('Failed to save lifestyle preferences.', error: error, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.errorGeneral)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }

    if (saved && mounted) context.pop();
  }

  void _toggleLifestyle(String label) {
    setState(() {
      if (_selectedLifestyle.contains(label)) {
        _selectedLifestyle.remove(label);
      } else {
        _selectedLifestyle.add(label);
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
                const ProfileSelectionHeader(title: AppStrings.onboardingLifestyleTitle, subtitle: AppStrings.updatePreferencesSubtitle),
                Gap.h32,
                ProfileSelectionOptions(options: _lifestyleOptions, selectedValues: _selectedLifestyle, onToggle: _toggleLifestyle),
              ],
            ),
          ),
        ),
        ProfileSelectionFooter(isLoading: _isSaving, onSave: _save),
      ],
    ),
  );
}
