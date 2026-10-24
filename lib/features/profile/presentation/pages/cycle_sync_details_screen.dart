import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:gutgood/core/constants/app_icons.dart';
import 'package:gutgood/core/constants/app_sizes.dart';
import 'package:gutgood/core/constants/app_strings.dart';
import 'package:gutgood/core/router/app_routes.dart';
import 'package:gutgood/core/theme/app_text_styles.dart';
import 'package:gutgood/core/utils/image_utils.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:provider/provider.dart';

class CycleSyncDetailsScreen extends StatelessWidget {
  const CycleSyncDetailsScreen({super.key, this.initialPhase});

  final String? initialPhase;

  @override
  Widget build(BuildContext context) {
    final profile = Provider.of<ProfileNotifier?>(context)?.profile;
    final phase = profile?.cyclePhase ?? initialPhase;
    final hasPhase = phase?.trim().isNotEmpty == true;
    final phaseIndex = hasPhase ? _phaseIndex(phase) : -1;
    final guidance = _guidanceFor(phaseIndex);

    return Scaffold(
      backgroundColor: const Color(0xFFFFFCFD),
      body: SafeArea(
        child: Column(
          children: [
            _CycleSyncHeader(onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 28.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CyclePhaseTimeline(activeIndex: phaseIndex),
                    Gap.h18,
                    _CurrentPhaseCard(phase: guidance.phase, description: guidance.description, progress: (phaseIndex + 1) / 4),
                    Gap.h14,
                    _PhaseBenefits(items: guidance.benefits),
                    Gap.h20,
                    _NutritionFocusSection(items: guidance.focus),
                    Gap.h18,
                    _FoodSection(title: 'Foods to Include', items: guidance.include, accent: const Color(0xFF159B63)),
                    Gap.h18,
                    _FoodSection(title: 'Foods to Limit', items: guidance.limit, accent: const Color(0xFFE98239)),
                    Gap.h16,
                    Text(
                      'General food guidance for your selected phase.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: const Color(0xFF85808A)),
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

class _CycleSyncHeader extends StatelessWidget {
  const _CycleSyncHeader({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 88.h,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          left: 16.w,
          child: Material(
            color: Colors.white,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onBack,
              child: SizedBox(width: 44.w, height: 44.w, child: Icon(AppIcons.chevronLeft, size: 24.w, color: const Color(0xFF14131A))),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 64.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('Cycle Sync', style: AppTextStyles.resolve(AppTextRole.titleLarge, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF11111A))),
              Gap.h2,
              Text('Food insights for your current cycle.', textAlign: TextAlign.center, style: AppTextStyles.resolve(AppTextRole.bodySmall).copyWith(color: const Color(0xFF777582))),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CyclePhaseTimeline extends StatelessWidget {
  const _CyclePhaseTimeline({required this.activeIndex});

  final int activeIndex;
  static const _labels = ['Menstrual', 'Follicular', 'Ovulation', 'Luteal'];

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 54.h,
    child: CustomPaint(
      painter: _PhaseTimelinePainter(activeIndex: activeIndex),
      child: Row(
        children: [
          for (var index = 0; index < _labels.length; index++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: 27.h),
                child: Text(
                  _labels[index],
                  maxLines: 1,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.resolve(AppTextRole.caption, weight: index == activeIndex ? AppTextWeight.bold : AppTextWeight.medium)
                      .copyWith(color: index == activeIndex ? const Color(0xFFE84B83) : const Color(0xFF777582)),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _PhaseTimelinePainter extends CustomPainter {
  const _PhaseTimelinePainter({required this.activeIndex});

  final int activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final y = 9.h;
    final startX = 14.w;
    final endX = size.width - 14.w;
    canvas.drawLine(Offset(startX, y), Offset(endX, y), Paint()..color = const Color(0xFFECE8EB)..strokeWidth = 3.w..strokeCap = StrokeCap.round);
    if (activeIndex >= 0) {
      final activeX = size.width * (activeIndex + 0.5) / 4;
      canvas.drawLine(Offset(startX, y), Offset(activeX, y), Paint()..color = const Color(0xFFF1A6C0)..strokeWidth = 3.w..strokeCap = StrokeCap.round);
    }
    for (var index = 0; index < 4; index++) {
      final x = size.width * (index + 0.5) / 4;
      final active = activeIndex >= 0 && index == activeIndex;
      canvas.drawCircle(Offset(x, y), active ? 7.w : 6.w, Paint()..color = active ? const Color(0xFFE84B83) : const Color(0xFFE9E5E9));
    }
  }

  @override
  bool shouldRepaint(covariant _PhaseTimelinePainter oldDelegate) => oldDelegate.activeIndex != activeIndex;
}

class _CurrentPhaseCard extends StatelessWidget {
  const _CurrentPhaseCard({required this.phase, required this.description, required this.progress});

  final String phase;
  final String description;
  final double progress;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24.w),
    child: Container(
      padding: EdgeInsets.all(18.w),
      decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFE8F0), Color(0xFFFFF3F6)])),
      child: Stack(
        children: [
          Positioned(right: -14.w, top: 22.h, child: Icon(AppIcons.flower, size: 142.w, color: const Color(0xFFE84B83).withValues(alpha: 0.11))),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 54.w,
                    height: 54.w,
                    decoration: const BoxDecoration(color: Color(0xFFFFF8FA), shape: BoxShape.circle),
                    child: Icon(AppIcons.flower, size: 31.w, color: const Color(0xFFE84B83)),
                  ),
                  Gap.w14,
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('YOUR CURRENT PHASE', style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF777582), letterSpacing: 0.5)),
                        Gap.h3,
                        Text(phase, style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF11111A))),
                      ],
                    ),
                  ),
                ],
              ),
              Gap.h16,
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: progress, minHeight: 7.h, backgroundColor: const Color(0xFFF9D5E1), valueColor: const AlwaysStoppedAnimation(Color(0xFFE84B83))),
              ),
              Gap.h14,
              Text(description, style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.medium).copyWith(color: const Color(0xFF5D5966), height: 1.45)),
            ],
          ),
        ],
      ),
    ),
  );
}

class _PhaseBenefits extends StatelessWidget {
  const _PhaseBenefits({required this.items});

  final List<_Benefit> items;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var index = 0; index < items.length; index++) ...[
        if (index > 0) Gap.w8,
        Expanded(
          child: Container(
            height: 92.h,
            padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 10.h),
            decoration: BoxDecoration(color: items[index].background, borderRadius: BorderRadius.circular(18.w)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(items[index].icon, size: 24.w, color: items[index].color),
                Gap.h6,
                Text(items[index].label, textAlign: TextAlign.center, maxLines: 2, style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF22212A))),
              ],
            ),
          ),
        ),
      ],
    ],
  );
}

class _NutritionFocusSection extends StatelessWidget {
  const _NutritionFocusSection({required this.items});

  final List<_GuidanceItem> items;

  @override
  Widget build(BuildContext context) => _SectionCard(
    title: 'Nutrition Focus',
    items: items,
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
                    Text(items[index].title, style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF17161E))),
                    Text(items[index].description, style: AppTextStyles.resolve(AppTextRole.bodySmall).copyWith(color: const Color(0xFF777582))),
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
  const _FoodSection({required this.title, required this.items, required this.accent});

  final String title;
  final List<_FoodItem> items;
  final Color accent;

  @override
  Widget build(BuildContext context) => _SectionCard(
    title: title,
    foods: items,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < items.length; index++) ...[
          if (index > 0) Gap.w8,
          Expanded(child: _FoodTile(item: items[index], accent: accent)),
        ],
      ],
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child, this.items, this.foods});

  final String title;
  final Widget child;
  final List<_GuidanceItem>? items;
  final List<_FoodItem>? foods;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(14.w),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22.w), boxShadow: [BoxShadow(color: const Color(0xFF4A3440).withValues(alpha: 0.035), blurRadius: 14.w, offset: Offset(0, 4.h))]),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: AppTextStyles.resolve(AppTextRole.titleSmall, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF17161E)))),
            TextButton(
              onPressed: () => _showAll(context),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFF2856CE), padding: EdgeInsets.symmetric(horizontal: 4.w), minimumSize: Size(48.w, 34.h)),
              child: Text('See all', style: AppTextStyles.resolve(AppTextRole.bodySmall, weight: AppTextWeight.bold)),
            ),
          ],
        ),
        Gap.h8,
        child,
      ],
    ),
  );

  void _showAll(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: const Color(0xFFFFFCFD),
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 24.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: AppTextStyles.resolve(AppTextRole.titleMedium, weight: AppTextWeight.bold)),
              Gap.h14,
              if (items != null)
                for (final item in items!) ...[
                  Row(children: [_GuidanceIcon(item: item), Gap.w12, Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.title, style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold)), Text(item.description, style: AppTextStyles.resolve(AppTextRole.bodySmall).copyWith(color: const Color(0xFF777582)))]))]),
                  Gap.h12,
                ],
              if (foods != null)
                for (final food in foods!) ...[
                  Row(children: [Text(food.emoji, style: TextStyle(fontSize: 28.sp)), Gap.w12, Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(food.name, style: AppTextStyles.resolve(AppTextRole.body, weight: AppTextWeight.bold)), Text(food.note, style: AppTextStyles.resolve(AppTextRole.bodySmall).copyWith(color: const Color(0xFF777582)))]))]),
                  Gap.h12,
                ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FoodTile extends StatelessWidget {
  const _FoodTile({required this.item, required this.accent});

  final _FoodItem item;
  final Color accent;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: double.infinity,
        height: 68.h,
        decoration: BoxDecoration(color: accent.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(14.w)),
        clipBehavior: Clip.antiAlias,
        child: DynamicFoodImage(
          keyword: item.name,
          height: 68.h,
          fit: BoxFit.cover,
          placeholder: Center(child: Text(item.emoji, style: TextStyle(fontSize: 34.sp))),
          errorWidget: Center(child: Text(item.emoji, style: TextStyle(fontSize: 34.sp))),
        ),
      ),
      Gap.h6,
      Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.resolve(AppTextRole.caption, weight: AppTextWeight.bold).copyWith(color: const Color(0xFF17161E))),
      Text(item.note, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTextStyles.resolve(AppTextRole.caption).copyWith(color: const Color(0xFF777582))),
    ],
  );
}

class _GuidanceIcon extends StatelessWidget {
  const _GuidanceIcon({required this.item, this.size = 46});

  final _GuidanceItem item;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size.w,
    height: size.w,
    decoration: BoxDecoration(color: item.color.withValues(alpha: 0.1), shape: BoxShape.circle),
    alignment: Alignment.center,
    child: Icon(item.icon, size: (size * 0.48).w, color: item.color),
  );
}

class _PhaseGuidance {
  const _PhaseGuidance({required this.phase, required this.description, required this.benefits, required this.focus, required this.include, required this.limit});

  final String phase;
  final String description;
  final List<_Benefit> benefits;
  final List<_GuidanceItem> focus;
  final List<_FoodItem> include;
  final List<_FoodItem> limit;
}

class _Benefit {
  const _Benefit(this.label, this.icon, this.color, this.background);
  final String label;
  final IconData icon;
  final Color color;
  final Color background;
}

class _GuidanceItem {
  const _GuidanceItem(this.title, this.description, this.icon, this.color);
  final String title;
  final String description;
  final IconData icon;
  final Color color;
}

class _FoodItem {
  const _FoodItem(this.name, this.note, this.emoji);
  final String name;
  final String note;
  final String emoji;
}

int _phaseIndex(String? phase) {
  final value = phase?.toLowerCase() ?? '';
  if (value.contains('follicular')) return 1;
  if (value.contains('ovulat')) return 2;
  if (value.contains('luteal')) return 3;
  return 0;
}

_PhaseGuidance _guidanceFor(int index) {
  const benefits = [
    _Benefit('Gentle\nnourishment', AppIcons.heart, Color(0xFFE84B83), Color(0xFFFFF0F4)),
    _Benefit('Energy\nsupport', AppIcons.zap, Color(0xFFECA51A), Color(0xFFFFF7E8)),
    _Benefit('Everyday\nfocus', AppIcons.brain, Color(0xFF29A66A), Color(0xFFECF9F3)),
    _Benefit('Strength\nsupport', AppIcons.dumbbell, Color(0xFF8060DF), Color(0xFFF3F0FF)),
  ];

  switch (index) {
    case -1:
      return _PhaseGuidance(
        phase: 'Choose your cycle phase',
        description: 'Select a phase in your profile to see food guidance tailored to that part of your cycle.',
        benefits: benefits,
        focus: const [
          _GuidanceItem('Balanced meals', 'Include a mix of foods that work for you.', AppIcons.salad, Color(0xFF24A568)),
          _GuidanceItem('Protein', 'Add a satisfying source to meals.', AppIcons.beef, Color(0xFFE84B83)),
          _GuidanceItem('Fiber-rich plants', 'Add fruits, vegetables, beans, or grains.', AppIcons.leaf, Color(0xFF24A568)),
        ],
        include: const [_FoodItem('Berries', 'Colorful fruit', '🫐'), _FoodItem('Beans', 'Fiber and protein', '🫘'), _FoodItem('Whole grains', 'A satisfying staple', '🌾'), _FoodItem('Leafy greens', 'Fiber-rich veg', '🥬')],
        limit: const [_FoodItem('Sugary drinks', 'Choose water often', '🥤'), _FoodItem('Fried foods', 'Balance with other foods', '🍟'), _FoodItem('Packaged snacks', 'Check how they suit you', '🥨'), _FoodItem('Fast food', 'Have less often', '🍔')],
      );
    case 1:
      return _PhaseGuidance(
        phase: AppStrings.phaseFollicular,
        description: 'A good time to build balanced meals with colorful plants, satisfying protein, and foods that support steady energy.',
        benefits: const [
          _Benefit('Energy\nsupport', AppIcons.zap, Color(0xFFECA51A), Color(0xFFFFF7E8)),
          _Benefit('Everyday\nfocus', AppIcons.brain, Color(0xFF29A66A), Color(0xFFECF9F3)),
          _Benefit('Mood\nsupport', AppIcons.heart, Color(0xFFE84B83), Color(0xFFFFF0F4)),
          _Benefit('Strength\nsupport', AppIcons.dumbbell, Color(0xFF8060DF), Color(0xFFF3F0FF)),
        ],
        focus: const [
          _GuidanceItem('Lean protein', 'Supports energy and muscle maintenance.', AppIcons.beef, Color(0xFFE84B83)),
          _GuidanceItem('Fruits and veggies', 'A simple way to add fiber and variety.', AppIcons.leaf, Color(0xFF24A568)),
          _GuidanceItem('Complex carbs', 'Can make meals satisfying and balanced.', AppIcons.wheat, Color(0xFFE5A51D)),
        ],
        include: const [_FoodItem('Berries', 'Colorful fruit', '🫐'), _FoodItem('Salmon', 'Omega-3s', '🐟'), _FoodItem('Sweet potato', 'Complex carbs', '🍠'), _FoodItem('Leafy greens', 'Fiber', '🥬')],
        limit: const [_FoodItem('Fast food', 'Have less often', '🍔'), _FoodItem('Sugary drinks', 'Choose water often', '🥤'), _FoodItem('Fried foods', 'Balance with other foods', '🍟'), _FoodItem('Packaged snacks', 'Check how they suit you', '🥨')],
      );
    case 2:
      return _PhaseGuidance(
        phase: AppStrings.phaseOvulatory,
        description: 'Keep meals varied and balanced. Add fiber-rich plants, a protein source, and fluids throughout the day.',
        benefits: benefits,
        focus: const [
          _GuidanceItem('Fiber-rich plants', 'Supports a varied, balanced plate.', AppIcons.leaf, Color(0xFF24A568)),
          _GuidanceItem('Protein', 'Add a satisfying source to meals.', AppIcons.beef, Color(0xFFE84B83)),
          _GuidanceItem('Hydration', 'Keep water nearby through the day.', AppIcons.droplet, Color(0xFF4B87D8)),
        ],
        include: const [_FoodItem('Berries', 'Colorful fruit', '🫐'), _FoodItem('Beans', 'Fiber and protein', '🫘'), _FoodItem('Broccoli', 'Fiber-rich veg', '🥦'), _FoodItem('Water', 'Stay hydrated', '💧')],
        limit: const [_FoodItem('Sugary drinks', 'Choose water often', '🥤'), _FoodItem('Fried foods', 'Balance with other foods', '🍟'), _FoodItem('Packaged snacks', 'Check how they suit you', '🥨'), _FoodItem('Large portions', 'Tune into comfort', '🍽️')],
      );
    case 3:
      return _PhaseGuidance(
        phase: AppStrings.phaseLuteal,
        description: 'Choose satisfying meals with fiber, protein, and complex carbohydrates to support a steady routine.',
        benefits: benefits,
        focus: const [
          _GuidanceItem('Complex carbs', 'Oats and whole grains add filling fiber.', AppIcons.wheat, Color(0xFFE5A51D)),
          _GuidanceItem('Protein', 'Pair with meals and snacks for balance.', AppIcons.beef, Color(0xFFE84B83)),
          _GuidanceItem('Fruits and veggies', 'Add color and variety to your plate.', AppIcons.leaf, Color(0xFF24A568)),
        ],
        include: const [_FoodItem('Oats', 'Whole-grain carbs', '🥣'), _FoodItem('Banana', 'Fruit and fiber', '🍌'), _FoodItem('Lentils', 'Fiber and protein', '🫘'), _FoodItem('Spinach', 'Leafy greens', '🥬')],
        limit: const [_FoodItem('Sugary snacks', 'Enjoy mindfully', '🍬'), _FoodItem('Sugary drinks', 'Choose water often', '🥤'), _FoodItem('Fast food', 'Have less often', '🍔'), _FoodItem('Salty snacks', 'Check how they suit you', '🥨')],
      );
    default:
      return _PhaseGuidance(
        phase: AppStrings.phaseMenstrual,
        description: 'Keep meals nourishing and varied. Include fiber-rich plants, protein, and fluids in a way that feels good for you.',
        benefits: benefits,
        focus: const [
          _GuidanceItem('Iron-containing foods', 'Beans and leafy greens are useful options.', AppIcons.leaf, Color(0xFF24A568)),
          _GuidanceItem('Protein', 'Build satisfying meals with a protein source.', AppIcons.beef, Color(0xFFE84B83)),
          _GuidanceItem('Hydration', 'Keep water nearby through the day.', AppIcons.droplet, Color(0xFF4B87D8)),
        ],
        include: const [_FoodItem('Lentils', 'Fiber and protein', '🫘'), _FoodItem('Spinach', 'Leafy greens', '🥬'), _FoodItem('Eggs', 'Protein', '🥚'), _FoodItem('Berries', 'Colorful fruit', '🫐')],
        limit: const [_FoodItem('Salty snacks', 'Check how they suit you', '🥨'), _FoodItem('Sugary drinks', 'Choose water often', '🥤'), _FoodItem('Fried foods', 'Balance with other foods', '🍟'), _FoodItem('Packaged snacks', 'Have less often', '🍿')],
      );
  }
}
