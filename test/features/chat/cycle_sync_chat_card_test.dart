import 'package:flutter_test/flutter_test.dart';
import 'package:gutgood/app/theme/app_theme.dart';
import 'package:gutgood/core/models/scans/scan_result.dart';
import 'package:gutgood/core/models/scans/scan_result_details.dart';
import 'package:gutgood/core/models/user/user_profile.dart';
import 'package:gutgood/core/utils/responsive.dart';
import 'package:gutgood/core/widgets/chat/chat_bubble.dart';
import 'package:gutgood/features/chat/presentation/widgets/cycle_sync_chat_card.dart';
import 'package:gutgood/features/profile/presentation/providers/profile_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class TestProfileNotifier extends ChangeNotifier implements ProfileNotifier {
  TestProfileNotifier({required this.cycleSyncEnabled, this.cyclePhase});

  final bool cycleSyncEnabled;
  final String? cyclePhase;

  @override
  UserProfile? get profile => UserProfile(uid: 'test_user', createdAt: DateTime(2026, 1, 1), updatedAt: DateTime(2026, 1, 1), cycleSyncEnabled: cycleSyncEnabled, cyclePhase: cyclePhase);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('CycleSyncChatCard renders phase, description, tags and responds to tap', (tester) async {
    var tapped = false;
    const insight = CycleInsight(
      phase: 'Follicular phase',
      description: 'Good phase for lean proteins and leafy greens.',
      tags: [CycleTag(text: 'High Iron', icon: 'sparkle', color: 'purple')],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: MediaQuery(
          data: const MediaQueryData(size: Size(375, 812)),
          child: Builder(
            builder: (context) {
              Responsive.init(context);
              return Scaffold(
                body: CycleSyncChatCard(insight: insight, onTap: () => tapped = true),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('CYCLE SYNC'), findsOneWidget);
    expect(find.text('Follicular phase'), findsOneWidget);
    expect(find.text('Good phase for lean proteins and leafy greens.'), findsOneWidget);
    expect(find.text('High Iron'), findsOneWidget);

    await tester.tap(find.byType(CycleSyncChatCard));
    expect(tapped, isTrue);
  });

  testWidgets('ChatBubble displays CycleSyncChatCard when cycleSyncEnabled is true', (tester) async {
    final scanData = ScanResult(
      productName: 'Organic Greek Yogurt',
      brand: 'Chobani',
      score: 85,
      impactType: ImpactType.positive,
      impact: 'positive',
      createdAt: DateTime(2026, 1, 1),
      cycleInsight: const CycleInsight(phase: 'Luteal phase', description: 'Supports digestion during luteal phase.'),
    );

    final profileNotifier = TestProfileNotifier(cycleSyncEnabled: true, cyclePhase: 'Luteal phase');

    await tester.pumpWidget(
      ChangeNotifierProvider<ProfileNotifier>.value(
        value: profileNotifier,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(375, 812)),
            child: Builder(
              builder: (context) {
                Responsive.init(context);
                return Scaffold(
                  body: ChatBubble(text: 'Here is your product analysis.', isUser: false, createdAt: DateTime(2026, 1, 1), screenWidth: 375, scanData: scanData),
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.byType(CycleSyncChatCard), findsOneWidget);
    expect(find.text('Luteal phase'), findsOneWidget);
    expect(find.text('Supports digestion during luteal phase.'), findsOneWidget);
  });

  testWidgets('ChatBubble hides CycleSyncChatCard when cycleSyncEnabled is false', (tester) async {
    final scanData = ScanResult(
      productName: 'Organic Greek Yogurt',
      brand: 'Chobani',
      score: 85,
      impactType: ImpactType.positive,
      impact: 'positive',
      createdAt: DateTime(2026, 1, 1),
      cycleInsight: const CycleInsight(phase: 'Luteal phase', description: 'Supports digestion during luteal phase.'),
    );

    final profileNotifier = TestProfileNotifier(cycleSyncEnabled: false, cyclePhase: null);

    await tester.pumpWidget(
      ChangeNotifierProvider<ProfileNotifier>.value(
        value: profileNotifier,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(size: Size(375, 812)),
            child: Builder(
              builder: (context) {
                Responsive.init(context);
                return Scaffold(
                  body: ChatBubble(text: 'Here is your product analysis.', isUser: false, createdAt: DateTime(2026, 1, 1), screenWidth: 375, scanData: scanData),
                );
              },
            ),
          ),
        ),
      ),
    );

    expect(find.byType(CycleSyncChatCard), findsNothing);
  });
}
