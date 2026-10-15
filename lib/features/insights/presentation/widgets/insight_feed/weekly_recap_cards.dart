part of 'insights_feed.dart';

class _EmptyPatternsState extends StatelessWidget {
  const _EmptyPatternsState();

  @override
  Widget build(BuildContext context) => const Column(
    children: [
      Expanded(
        child: GuidedEmptyState(
          headline: 'Your meals.\nYour reactions.\nYour patterns.',
          description: 'Keep logging your food scans and symptoms to discover recurring body patterns and tailored triggers.',
          footerTitle: 'Patterns get smarter over time',
          footerDescription:
              'The more you log, the more personalized your insights become. Keep tracking to unlock deeper insights!',
          fillAvailableHeight: true,
        ),
      ),
      _PatternGenerationLogButton(),
    ],
  );
}

class _PatternGenerationLogButton extends StatelessWidget {
  const _PatternGenerationLogButton();

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: 12.w, bottom: 8.w),
    child: OutlinedButton.icon(
      onPressed: () => _showPatternGenerationLog(context),
      icon: Icon(Icons.receipt_long_outlined, size: 17.w),
      label: const Text('View pattern generation log'),
      style: OutlinedButton.styleFrom(
        foregroundColor: context.appColorScheme.textPrimary,
        side: BorderSide(color: context.appColorScheme.borderSubtle),
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.w),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.w)),
      ),
    ),
  );

  Future<void> _showPatternGenerationLog(BuildContext context) async {
    final report = await context.read<InsightsNotifier>().getPatternGenerationDebugReport();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.appColorScheme.cardBackground,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22.w))),
      builder: (_) => _PatternGenerationLogSheet(report: report),
    );
  }
}

class _PatternGenerationLogSheet extends StatelessWidget {
  const _PatternGenerationLogSheet({required this.report});

  final Map<String, dynamic>? report;

  Map<String, dynamic> _map(dynamic value) => value is Map<String, dynamic> ? value : const <String, dynamic>{};
  List<dynamic> _list(dynamic value) => value is List ? value : const [];
  String _value(Map<String, dynamic> data, String key, [String fallback = '—']) => (data[key] ?? fallback).toString();
  int _count(Map<String, dynamic> data, String key) => (data[key] as num?)?.toInt() ?? 0;

  String _statusTitle(String status) => switch (status) {
    'completed_with_patterns' => 'Patterns generated',
    'completed_no_patterns' => 'No pattern met the evidence rules',
    'skipped_readiness' => 'Waiting for enough data',
    'skipped' => 'Pattern generation was skipped',
    'failed' => 'Pattern generation failed',
    _ => 'No generation report yet',
  };

  String _stageLabel(String stage) => switch (stage) {
    'profile_check' => 'Profile check',
    'daily_refresh_guard' => 'Daily refresh guard',
    'readiness_counts' => 'Readiness counts',
    'readiness_gate' => 'Initial readiness gate',
    'pattern_detector' => 'Pattern detector',
    'generation_error' => 'Generation error',
    _ => stage,
  };

  String _formatDate(String value) {
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return value;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)} ${two(date.hour)}:${two(date.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColorScheme;
    final data = report ?? const <String, dynamic>{};
    final status = _value(data, 'status', 'none');
    final readiness = _map(data['readiness']);
    final previousDetectorRun = _map(data['previousDetectorRun']);
    final previousDetectorResult = _map(previousDetectorRun['result']);
    final detector = _map(data['detector']);
    final detectorWasRun = detector.isNotEmpty && detector['status'] != 'not_run';
    final hasDetectorDetails = detector.containsKey('minimumFrequency');
    final detectorCounts = _map(detector['counts']);
    final inputSummary = _map(data['inputSummary']);
    final mealEvents = _list(detector['mealEvents']);
    final symptomEvents = _list(detector['symptomEvents']);
    final candidates = _list(detector['rawCandidates']);
    final groupedCandidates = _list(detector['groupedCandidates']);
    final detectorInputText = StringBuffer()
      ..writeln('Analysis window: ${_count(detector, 'analysisWindowDays') == 0 ? _count(data, 'analysisWindowDays') : _count(detector, 'analysisWindowDays')} days')
      ..writeln('Confirmed meals: ${_count(detectorCounts, 'confirmedMeals') == 0 ? _count(inputSummary, 'confirmedMealsInAnalysisWindow') : _count(detectorCounts, 'confirmedMeals')}')
      ..write('Eligible symptoms: ${_count(detectorCounts, 'eligibleSymptoms') == 0 ? _count(inputSummary, 'eligibleSymptomsInAnalysisWindow') : _count(detectorCounts, 'eligibleSymptoms')}');
    if (detectorWasRun) {
      detectorInputText
        ..writeln()
        ..writeln('Excluded unconfirmed meals: ${_count(detectorCounts, 'excludedUnconfirmedMeals')}')
        ..write('Excluded ineligible symptoms: ${_count(detectorCounts, 'excludedIneligibleSymptoms')}');
    }

    return FractionallySizedBox(
      heightFactor: 0.86,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 18.w, 16.w, 12.w),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Pattern generation log',
                    style: AppTextStyles.resolve(AppTextRole.title3, display: false, weight: AppTextWeight.semibold).copyWith(color: colors.textPrimary),
                  ),
                ),
                IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close), tooltip: 'Close'),
              ],
            ),
          ),
          Divider(height: 1, color: colors.borderSubtle),
          Expanded(
            child: report == null
                ? Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.w),
                      child: Text(
                        'No pattern-generation attempt has been recorded on this device yet. Open Insights after logging meals and symptoms to capture the next attempt.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.resolve(AppTextRole.body, display: false).copyWith(color: colors.textMuted),
                      ),
                    ),
                  )
                : ListView(
                    padding: EdgeInsets.fromLTRB(20.w, 16.w, 20.w, 28.w),
                    children: [
                      _PatternLogSection(
                        title: _statusTitle(status),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_value(data, 'reason'), style: AppTextStyles.resolve(AppTextRole.body, display: false).copyWith(color: colors.textPrimary)),
                            Gap.h8,
                            Text('Attempted: ${_formatDate(_value(data, 'attemptedAt', _value(data, 'recordedAt', 'Unknown')))}',
                                style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textMuted)),
                            if (data['stage'] != null) ...[
                              Gap.h4,
                              Text('Stage: ${_stageLabel(_value(data, 'stage'))}', style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textMuted)),
                            ],
                          ],
                        ),
                      ),
                      if (previousDetectorRun.isNotEmpty) ...[
                        Gap.h12,
                        _PatternLogSection(
                          title: 'Previous detector run',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(_value(previousDetectorRun, 'reason'), style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textPrimary)),
                              if (previousDetectorResult.isNotEmpty) ...[
                                Gap.h8,
                                Text(
                                  'Candidates: ${_count(previousDetectorResult, 'rawCandidates')} raw · '
                                  '${_count(previousDetectorResult, 'groupedCandidates')} grouped · '
                                  '${_count(previousDetectorResult, 'qualifiedPatterns')} passed',
                                  style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textMuted),
                                ),
                              ],
                              Gap.h4,
                              Text('Attempted: ${_formatDate(_value(previousDetectorRun, 'attemptedAt', 'Unknown'))}',
                                  style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textMuted)),
                            ],
                          ),
                        ),
                      ],
                      if (readiness.isNotEmpty) ...[
                        Gap.h12,
                        _PatternLogSection(
                          title: 'Initial readiness gate · ${_value(readiness, 'personalizedReady', 'false') == 'true' ? 'passed' : 'not met'}',
                          child: Text(
                            'Meals: ${_count(readiness, 'mealCount')}/${_count(readiness, 'mealTarget')}  ·  '
                            'Eligible symptom check-ins: ${_count(readiness, 'eligibleSymptomCount')}/${_count(readiness, 'symptomTarget')}\n'
                            'Readiness window: ${_count(readiness, 'windowDays')} days',
                            style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textPrimary),
                          ),
                        ),
                      ],
                      if (detectorWasRun || inputSummary.isNotEmpty) ...[
                        Gap.h12,
                        _PatternLogSection(
                          title: 'Detector inputs',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                detectorInputText.toString(),
                                style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textPrimary),
                              ),
                              if (hasDetectorDetails) ...[
                                Gap.h8,
                                Text(
                                  'Evidence rule: at least ${_count(detector, 'minimumFrequency')} matching observations on ${_count(detector, 'distinctDaysRequired')} distinct days. '
                                  'Timing windows: ${_timingWindows(_map(detector['symptomWindowsHours']))}.\n'
                                  '${_value(detector, 'timingMatchRule', '')}',
                                  style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textMuted),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                      if (detectorWasRun) ...[
                        Gap.h12,
                        _PatternLogSection(
                          title: 'Detection result',
                          child: Text(
                            'Raw candidates: ${_count(detector, 'rawCandidateCount')}\n'
                            'After grouping co-occurring foods: ${_count(detector, 'coOccurrenceCollapsedCount')}\n'
                            'Passed evidence rules: ${_count(detector, 'qualifiedPatternCount')}',
                            style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: colors.textPrimary),
                          ),
                        ),
                      ],
                      if (candidates.isNotEmpty) ...[
                        Gap.h12,
                        _PatternLogSection(
                          title: 'Raw candidates (up to 10)',
                          child: Column(
                            children: [for (final entry in candidates) _PatternCandidateRow(data: _map(entry))],
                          ),
                        ),
                      ],
                      if (groupedCandidates.isNotEmpty && groupedCandidates.length != candidates.length) ...[
                        Gap.h12,
                        _PatternLogSection(
                          title: 'After grouping co-occurring foods (up to 10)',
                          child: Column(
                            children: [for (final entry in groupedCandidates) _PatternCandidateRow(data: _map(entry))],
                          ),
                        ),
                      ],
                      if (mealEvents.isNotEmpty || symptomEvents.isNotEmpty) ...[
                        Gap.h12,
                        _PatternLogSection(
                          title: 'Recent detector events (up to 10 each)',
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final entry in mealEvents)
                                _PatternEventRow(title: 'Meal', detail: _list(_map(entry)['foods']).join(', '), time: _value(_map(entry), 'eventTime', '')),
                              for (final entry in symptomEvents)
                                _PatternEventRow(
                                  title: '${_value(_map(entry), 'eligible') == 'true' ? 'Eligible symptom' : 'Excluded symptom'} · ${_value(_map(entry), 'symptom')}',
                                  detail: 'Occurred-at source: ${_value(_map(entry), 'occurredAtProvenance', 'unknown')}',
                                  time: _value(_map(entry), 'eventTime', ''),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  String _timingWindows(Map<String, dynamic> windows) => windows.isEmpty
      ? 'not available'
      : windows.entries.map((entry) => '${entry.key} ${entry.value}h').join(', ');
}

class _PatternLogSection extends StatelessWidget {
  const _PatternLogSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.all(14.w),
    decoration: BoxDecoration(
      color: context.appColorScheme.cardBackground,
      border: Border.all(color: context.appColorScheme.borderSubtle),
      borderRadius: BorderRadius.circular(14.w),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppTextStyles.resolve(AppTextRole.subheadline, display: false, weight: AppTextWeight.semibold).copyWith(color: context.appColorScheme.textPrimary)),
        Gap.h8,
        child,
      ],
    ),
  );
}

class _PatternCandidateRow extends StatelessWidget {
  const _PatternCandidateRow({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 8.w),
    child: Text(
      '${data['trigger'] ?? 'Unknown food'} → ${data['reaction'] ?? 'Unknown reaction'}\n'
      '${data['frequency'] ?? 0} observations on ${data['distinctDays'] ?? 0} days · ${data['confidence'] ?? 'unknown'} confidence',
      style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: context.appColorScheme.textPrimary),
    ),
  );
}

class _PatternEventRow extends StatelessWidget {
  const _PatternEventRow({required this.title, required this.detail, required this.time});

  final String title;
  final String detail;
  final String time;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: 8.w),
    child: Text(
      '$title${detail.isEmpty ? '' : ': $detail'}\n${time.isEmpty ? '' : time}',
      style: AppTextStyles.resolve(AppTextRole.footnote, display: false).copyWith(color: context.appColorScheme.textPrimary),
    ),
  );
}
