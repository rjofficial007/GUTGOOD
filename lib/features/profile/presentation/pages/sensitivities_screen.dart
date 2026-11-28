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

class SensitivitiesScreen extends StatefulWidget {
  const SensitivitiesScreen({super.key, required this.activeSensitivities});
  final List<String> activeSensitivities;

  @override
  State<SensitivitiesScreen> createState() => _SensitivitiesScreenState();
}

class _SensitivitiesScreenState extends State<SensitivitiesScreen> {
  final Set<String> _selectedSensitivities = {};
  bool _isSaving = false;

  final List<SelectionOption> _sensitivityOptions = AppConfigData.sensitivityOptions;

  @override
  void initState() {
    super.initState();
    _selectedSensitivities.addAll(widget.activeSensitivities);
  }

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    var saved = false;

    try {
      final notifier = context.read<ProfileNotifier>();
      final profile = notifier.profile;
      if (profile == null) throw StateError('The profile is not loaded yet.');
      final updatedProfile = profile.copyWith(sensitivities: _selectedSensitivities.toList(), updatedAt: DateTime.now());
      await notifier.updateUserProfile(updatedProfile);
      saved = true;
    } catch (error, stackTrace) {
      AppLogger.error('Failed to save sensitivities.', error: error, stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(AppStrings.errorGeneral)));
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }

    if (saved && mounted) context.pop();
  }

  void _toggleSensitivity(String label) {
    setState(() {
      if (_selectedSensitivities.contains(label)) {
        _selectedSensitivities.remove(label);
      } else {
        _selectedSensitivities.add(label);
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
                const ProfileSelectionHeader(title: AppStrings.onboardingSensitivitiesTitle, subtitle: AppStrings.updatePreferencesSubtitle),
                Gap.h32,
                ProfileSelectionOptions(options: _sensitivityOptions, selectedValues: _selectedSensitivities, onToggle: _toggleSensitivity),
              ],
            ),
          ),
        ),
        ProfileSelectionFooter(isLoading: _isSaving, onSave: _save),
      ],
    ),
  );
}
