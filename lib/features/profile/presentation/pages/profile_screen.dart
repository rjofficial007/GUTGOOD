import 'dart:async';
import 'dart:io';

import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/theme/app_color_scheme.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/theme/theme_provider.dart';
import 'package:gutgood/core/utils/bottom_sheet_helper.dart';
import 'package:gutgood/core/utils/logger_service.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/widgets.dart';
import 'package:gutgood/features/auth/data/utils/auth_error_handler.dart';
import 'package:gutgood/features/auth/domain/repositories/auth_repository.dart';
import 'package:gutgood/features/auth/presentation/providers/auth_provider.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:gutgood/features/profile/presentation/widgets/profile_sections.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _pickAndUploadImage(ProfileNotifier profileNotifier) async {
    try {
      final image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
      if (image != null) {
        await profileNotifier.uploadProfilePicture(File(image.path));
      }
    } catch (e) {
      AppLogger.error('Error picking image: $e');
    }
  }

  void _showEditProfileBottomSheet(ProfileNotifier profileNotifier) {
    final controller = TextEditingController(text: profileNotifier.profile?.displayName);

    BottomSheetHelper.showGutBottomSheet(
      context: context,
      title: AppStrings.editProfile,
      padding: EdgeInsets.only(left: AppSizes.p24, right: AppSizes.p24, bottom: MediaQuery.of(context).viewInsets.bottom + AppSizes.p32),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(AppStrings.whatShouldWeCallYou, style: context.bodyBold.copyWith(color: context.appColorScheme.textPrimary)),
            Gap.h12,
            GutTextField(controller: controller, autofocus: true, hintText: AppStrings.enterYourNameHint, borderRadius: AppSizes.r16),
            Gap.h32,
            GutButton(
              label: AppStrings.saveChanges,
              onTap: () {
                unawaited(profileNotifier.updateDisplayName(controller.text.trim()));
                context.pop();
              },
            ),
          ],
        ),
      ],
    );
  }

  void _showAppearancePicker(BuildContext context, ThemeNotifier themeNotifier) {
    BottomSheetHelper.showGutBottomSheet(
      context: context,
      title: AppStrings.appearance,
      children: [
        Padding(
          padding: EdgeInsets.only(bottom: AppSizes.p24),
          child: Text(AppStrings.selectVisualStyle, style: context.bodySm.copyWith(color: context.appColorScheme.textSecondary)),
        ),
        AppearanceOption(
          icon: AppIcons.sun,
          title: AppStrings.system,
          isSelected: themeNotifier.themeMode == ThemeMode.system,
          onTap: () {
            context.pop();
            unawaited(Future.delayed(Duration.zero, () => themeNotifier.setThemeMode(ThemeMode.system)));
          },
        ),
        AppearanceOption(
          icon: AppIcons.sun,
          title: AppStrings.light,
          isSelected: themeNotifier.themeMode == ThemeMode.light,
          onTap: () {
            context.pop();
            unawaited(Future.delayed(Duration.zero, () => themeNotifier.setThemeMode(ThemeMode.light)));
          },
        ),
        AppearanceOption(
          icon: AppIcons.moon,
          title: AppStrings.dark,
          isSelected: themeNotifier.themeMode == ThemeMode.dark,
          onTap: () {
            context.pop();
            unawaited(Future.delayed(Duration.zero, () => themeNotifier.setThemeMode(ThemeMode.dark)));
          },
        ),
        Gap.h12,
      ],
    );
  }

  Future<void> _showLogoutBottomSheet(GutAuthNotifier authNotifier) async {
    await BottomSheetHelper.showLogoutSheet(
      context: context,
      isAnonymous: authNotifier.isAnonymous,
      onConfirm: () async {
        try {
          await authNotifier.signOut();
        } catch (error) {
          AppLogger.auth('Sign out failed: $error');
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text(AppStrings.logoutFailed), behavior: SnackBarBehavior.floating, backgroundColor: context.appColorScheme.error));
        }
      },
    );
  }

  Future<void> _showDeleteAccountConfirmation(GutAuthNotifier authNotifier) async {
    final profileNotifier = context.read<ProfileNotifier>();
    await BottomSheetHelper.showDeleteAccountSheet(context: context, onConfirm: () => _attemptDeleteAccount(authNotifier, profileNotifier));
  }

  Future<void> _attemptDeleteAccount(GutAuthNotifier authNotifier, ProfileNotifier profileNotifier) async {
    try {
      await authNotifier.deleteAccount();
    } on ReauthenticationRequiredException catch (e) {
      if (!mounted) return;
      await _showReauthAndRetryDelete(authNotifier, profileNotifier, provider: e.provider);
    } catch (e) {
      if (mounted) {
        final message = AuthErrorHandler.mapException(e);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, backgroundColor: context.appColorScheme.error));

        unawaited(profileNotifier.refresh());
      }
    }
  }

  Future<void> _showReauthAndRetryDelete(GutAuthNotifier authNotifier, ProfileNotifier profileNotifier, {String? provider}) async {
    final isPasswordProvider = provider == 'password' || provider == null;

    await BottomSheetHelper.showReauthenticateSheet(
      context: context,
      isPasswordProvider: isPasswordProvider,
      onConfirmPassword: (password) async {
        try {
          await authNotifier.reauthenticateWithPassword(password);
          await _attemptDeleteAccount(authNotifier, profileNotifier);
        } catch (e) {
          if (mounted) {
            final message = AuthErrorHandler.mapException(e);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, backgroundColor: context.appColorScheme.error));
          }
        }
      },
      onConfirmProvider: () async {
        try {
          await authNotifier.reauthenticateWithProvider(provider!);
          await _attemptDeleteAccount(authNotifier, profileNotifier);
        } catch (e) {
          if (mounted) {
            final message = AuthErrorHandler.mapException(e);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating, backgroundColor: context.appColorScheme.error));
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.appColorScheme.cardBackground,
    body: _ProfileContent(
      onImageTap: _pickAndUploadImage,
      onEditTap: _showEditProfileBottomSheet,
      onLogoutTap: _showLogoutBottomSheet,
      onDeleteTap: _showDeleteAccountConfirmation,
      onAppearanceTap: (t) => _showAppearancePicker(context, t),
    ),
  );
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent({required this.onImageTap, required this.onEditTap, required this.onLogoutTap, required this.onDeleteTap, required this.onAppearanceTap});

  final Function(ProfileNotifier) onImageTap;
  final Function(ProfileNotifier) onEditTap;
  final Function(GutAuthNotifier) onLogoutTap;
  final Function(GutAuthNotifier) onDeleteTap;
  final Function(ThemeNotifier) onAppearanceTap;

  @override
  Widget build(BuildContext context) {
    final profileNotifier = context.watch<ProfileNotifier>();
    if (profileNotifier.isLoading) {
      return const _ProfileLoadingState();
    }

    return CustomScrollView(
      slivers: [
        const GutSliverAppBar(title: AppStrings.profile),
        SliverPadding(
          padding: EdgeInsets.all(AppSizes.p16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              ProfileHeaderSection(onImageTap: onImageTap, onEditTap: onEditTap),
              const StreakAndUsageSection(),
              const PersonalizationSection(),
              AppSettingsSection(onAppearanceTap: onAppearanceTap),
              const BodyRhythmSection(),
              AccountSection(onEditTap: onEditTap, onLogoutTap: onLogoutTap, onDeleteTap: onDeleteTap),
              const SupportSection(),
              const DebugToolsSection(),
              const AppVersionInfo(),
              Gap.h10,
            ]),
          ),
        ),
      ],
    );
  }
}

class _ProfileLoadingState extends StatelessWidget {
  const _ProfileLoadingState();

  @override
  Widget build(BuildContext context) {
    final scheme = context.appColorScheme;
    final placeholder = scheme.borderSubtle;
    final card = scheme.elevatedSurface;

    return CustomScrollView(
      slivers: [
        const GutSliverAppBar(title: AppStrings.profile),
        SliverPadding(
          padding: EdgeInsets.all(AppSizes.p16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              Semantics(
                label: 'Loading profile',
                liveRegion: true,
                child: ExcludeSemantics(
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.fromLTRB(AppSizes.p20, AppSizes.p24, AppSizes.p20, AppSizes.p24),
                        decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(AppSizes.r28)),
                        child: Column(
                          children: [
                            Container(
                              width: 88.w,
                              height: 88.w,
                              decoration: BoxDecoration(color: Colors.white.withAlpha(24), shape: BoxShape.circle),
                            ),
                            Gap.h16,
                            _ProfileSkeletonBar(width: 110.w, height: 20.w, color: Colors.white.withAlpha(45)),
                            Gap.h8,
                            _ProfileSkeletonBar(width: 150.w, height: 11.w, color: Colors.white.withAlpha(28)),
                            Gap.h24,
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                for (var i = 0; i < 7; i++)
                                  Container(
                                    width: 26.w,
                                    height: 26.w,
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.white.withAlpha(35)),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            SizedBox(height: 28.w),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 34.w,
                                      height: 34.w,
                                      decoration: BoxDecoration(color: Colors.white.withAlpha(30), shape: BoxShape.circle),
                                    ),
                                    Gap.w8,
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _ProfileSkeletonBar(width: 68.w, height: 15.w, color: Colors.white.withAlpha(50)),
                                        Gap.h6,
                                        _ProfileSkeletonBar(width: 76.w, height: 9.w, color: Colors.white.withAlpha(28)),
                                      ],
                                    ),
                                  ],
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _ProfileSkeletonBar(width: 50.w, height: 18.w, color: Colors.white.withAlpha(50)),
                                    Gap.h6,
                                    _ProfileSkeletonBar(width: 80.w, height: 9.w, color: Colors.white.withAlpha(28)),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Gap.h16,
                      _ProfileUsageSkeleton(card: card, border: scheme.borderSubtle, placeholder: placeholder),
                      Gap.h20,
                      for (final rowCount in [3, 3, 2, 3]) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: _ProfileSkeletonBar(width: 100.w, height: 11.w, color: placeholder),
                        ),
                        Gap.h10,
                        _ProfileSectionSkeleton(rowCount: rowCount, card: card, border: scheme.borderSubtle, placeholder: placeholder),
                        Gap.h20,
                      ],
                    ],
                  ),
                ),
              ),
            ]),
          ),
        ),
      ],
    );
  }
}

class _ProfileUsageSkeleton extends StatelessWidget {
  const _ProfileUsageSkeleton({required this.card, required this.border, required this.placeholder});

  final Color card;
  final Color border;
  final Color placeholder;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(AppSizes.p20),
    decoration: BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(AppSizes.r28),
      border: Border.all(color: border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ProfileSkeletonBar(width: 64.w, height: 10.w, color: placeholder),
                Gap.h6,
                _ProfileSkeletonBar(width: 100.w, height: 14.w, color: placeholder),
              ],
            ),
            _ProfileSkeletonBar(width: 72.w, height: 34.w, color: placeholder),
          ],
        ),
        Gap.h24,
        for (var i = 0; i < 2; i++) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _ProfileSkeletonBar(width: 84.w, height: 10.w, color: placeholder),
              _ProfileSkeletonBar(width: 34.w, height: 10.w, color: placeholder),
            ],
          ),
          Gap.h8,
          Container(
            height: 5.w,
            decoration: BoxDecoration(color: placeholder, borderRadius: BorderRadius.circular(100)),
          ),
          if (i == 0) Gap.h16,
        ],
      ],
    ),
  );
}

class _ProfileSectionSkeleton extends StatelessWidget {
  const _ProfileSectionSkeleton({required this.rowCount, required this.card, required this.border, required this.placeholder});

  final int rowCount;
  final Color card;
  final Color border;
  final Color placeholder;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: AppSizes.p16),
    decoration: BoxDecoration(
      color: card,
      borderRadius: BorderRadius.circular(AppSizes.r24),
      border: Border.all(color: border),
    ),
    child: Column(
      children: [
        for (var i = 0; i < rowCount; i++) ...[
          SizedBox(
            height: 64.w,
            child: Row(
              children: [
                Container(
                  width: 30.w,
                  height: 30.w,
                  decoration: BoxDecoration(color: placeholder, borderRadius: BorderRadius.circular(AppSizes.r10)),
                ),
                Gap.w12,
                Expanded(
                  child: _ProfileSkeletonBar(width: double.infinity, height: 12.w, color: placeholder),
                ),
                Gap.w12,
                Container(
                  width: 12.w,
                  height: 12.w,
                  decoration: BoxDecoration(color: placeholder, shape: BoxShape.circle),
                ),
              ],
            ),
          ),
          if (i < rowCount - 1) Divider(height: 1, color: border),
        ],
      ],
    ),
  );
}

class _ProfileSkeletonBar extends StatelessWidget {
  const _ProfileSkeletonBar({required this.width, required this.height, required this.color});

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppSizes.r8)),
  );
}
