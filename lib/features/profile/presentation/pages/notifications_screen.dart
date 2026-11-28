import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/di/di_instance.dart';
import 'package:gutgood/core/models/models.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/utils/model_utils.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:gutgood/infrastructure/firebase/firestore/auth_firestore_service.dart';
import 'package:gutgood/infrastructure/firebase/notification_ids.dart';
import 'package:gutgood/infrastructure/firebase/notification_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _loading = true;
  bool _enableAll = true;
  bool _patternAlerts = true;
  bool _postMealCheckIns = true;
  bool _insightSummaries = true;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final cloudProfile = await sl<AuthFirestoreService>().getUserMetadata();
    final cloudPrefs = cloudProfile?.notificationPreferences ?? const <String, dynamic>{};
    final local = await SharedPreferences.getInstance();

    if (!mounted) return;
    setState(() {
      _enableAll = ModelUtils.parseBool(cloudPrefs['enableAll'], defaultValue: local.getBool('notif_enable_all') ?? true);
      _patternAlerts = ModelUtils.parseBool(
        cloudPrefs['patternAlerts'],
        defaultValue: ModelUtils.parseBool(cloudPrefs['insightUpdates'], defaultValue: local.getBool('notif_pattern_alerts') ?? local.getBool('notif_insight_updates') ?? true),
      );
      _postMealCheckIns = ModelUtils.parseBool(
        cloudPrefs['postMealCheckIns'],
        defaultValue: ModelUtils.parseBool(cloudPrefs['mealReminders'], defaultValue: local.getBool('notif_post_meal_check_ins') ?? local.getBool('notif_meal_reminders') ?? true),
      );
      _insightSummaries = ModelUtils.parseBool(
        cloudPrefs['insightSummaries'],
        defaultValue: ModelUtils.parseBool(cloudPrefs['insightUpdates'], defaultValue: local.getBool('notif_insight_summaries') ?? local.getBool('notif_insight_updates') ?? true),
      );
      _loading = false;
    });
  }

  Future<void> _persistBool(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
    await _syncToFirestore();
  }

  Future<void> _syncToFirestore() async {
    await sl<AuthFirestoreService>().saveNotificationPreferences(
      NotificationPreferences(
        enableAll: _enableAll,
        patternAlerts: _patternAlerts,
        postMealCheckIns: _postMealCheckIns,
        insightSummaries: _insightSummaries,
      ),
    );
  }

  Future<void> _toggleEnableAll(bool enabled) async {
    setState(() => _enableAll = enabled);
    await _persistBool('notif_enable_all', enabled);
    if (!enabled) {
      await sl<NotificationService>().cancelAll();
    }
  }

  Future<void> _togglePatternAlerts(bool enabled) async {
    setState(() => _patternAlerts = enabled);
    await _persistBool('notif_pattern_alerts', enabled);
    if (!enabled) await sl<NotificationService>().cancelPatternAlerts();
  }

  Future<void> _togglePostMealCheckIns(bool enabled) async {
    setState(() => _postMealCheckIns = enabled);
    await _persistBool('notif_post_meal_check_ins', enabled);
    if (!enabled) await sl<NotificationService>().cancel(NotificationIds.postMealCheckIn);
  }

  Future<void> _toggleInsightSummaries(bool enabled) async {
    setState(() => _insightSummaries = enabled);
    await _persistBool('notif_insight_summaries', enabled);
    if (!enabled) await sl<NotificationService>().cancel(NotificationIds.insightSummary);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _NotificationsLoadingState();

    final disabledOpacity = _enableAll ? 1.0 : 0.45;
    return Scaffold(
      backgroundColor: context.appColorScheme.cardBackground,
      appBar: const GutAppBar(title: ''),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(AppSizes.p16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GutSection(
              showCard: false,
              topPadding: 0,
              children: [
                _SettingCard(
                  child: AppSwitchTile(
                    title: AppStrings.enableNotifications,
                    desc: AppStrings.receiveUpdates,
                    value: _enableAll,
                    onChanged: _toggleEnableAll,
                    showBottomBorder: false,
                  ),
                ),
              ],
            ),
            GutSection(
              title: AppStrings.reminders,
              showCard: false,
              opacity: disabledOpacity,
              children: [
                IgnorePointer(
                  ignoring: !_enableAll,
                  child: Column(
                    children: [
                      _SettingCard(
                        child: AppSwitchTile(
                          icon: AppIcons.zap,
                          title: AppStrings.patternAlertsLabel,
                          desc: AppStrings.patternAlertsDesc,
                          value: _patternAlerts,
                          onChanged: _enableAll ? _togglePatternAlerts : null,
                          showBottomBorder: false,
                        ),
                      ),
                      _SettingCard(
                        child: AppSwitchTile(
                          icon: AppIcons.utensils,
                          title: AppStrings.mealRemindersLabel,
                          desc: AppStrings.mealRemindersDesc,
                          value: _postMealCheckIns,
                          onChanged: _enableAll ? _togglePostMealCheckIns : null,
                          showBottomBorder: false,
                        ),
                      ),
                      _SettingCard(
                        child: AppSwitchTile(
                          icon: AppIcons.bell,
                          title: AppStrings.insightUpdatesLabel,
                          desc: AppStrings.insightUpdatesDesc,
                          value: _insightSummaries,
                          onChanged: _enableAll ? _toggleInsightSummaries : null,
                          showBottomBorder: false,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Gap.h40,
          ],
        ),
      ),
    );
  }
}

class _NotificationsLoadingState extends StatelessWidget {
  const _NotificationsLoadingState();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.appColorScheme.cardBackground,
    appBar: const GutAppBar(title: ''),
    body: SingleChildScrollView(
      padding: EdgeInsets.all(AppSizes.p16),
      child: Column(
        children: [
          for (var index = 0; index < 4; index++)
            Container(
              height: index == 0 ? 84 : 108,
              margin: EdgeInsets.only(bottom: AppSizes.p12),
              decoration: BoxDecoration(
                color: context.appColorScheme.elevatedSurface,
                borderRadius: BorderRadius.circular(AppSizes.r24),
                border: Border.all(color: context.appColorScheme.borderSubtle),
              ),
            ),
        ],
      ),
    ),
  );
}

class _SettingCard extends StatelessWidget {
  const _SettingCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.only(bottom: AppSizes.p12),
    padding: EdgeInsets.symmetric(horizontal: AppSizes.p20),
    decoration: BoxDecoration(
      color: context.appColorScheme.elevatedSurface,
      borderRadius: BorderRadius.circular(AppSizes.r24),
      border: Border.all(color: context.appColorScheme.borderSubtle),
    ),
    child: child,
  );
}
