import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';

import '../../details/controller/fusra_details_controller.dart';
import '../widgets/analytics_stat_card.dart';

class AnalyticsScreen extends GetView<FusraDetailsController> {
  const AnalyticsScreen({super.key});

  String _formatSeconds(int seconds) {
    if (seconds <= 0) return '0s';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return mins > 0 ? '${mins}m ${secs}s' : '${secs}s';
  }

  String _formatEatWindow(DateTime? start, DateTime? end) {
    final fmt = DateFormat('MMM d, HH:mm');
    DateTime toEat(DateTime dt) => dt.toUtc().add(const Duration(hours: 3));
    if (start != null && end != null) {
      return '${fmt.format(toEat(start))} – ${fmt.format(toEat(end))} EAT';
    }
    if (start != null) return 'Starts ${fmt.format(toEat(start))} EAT';
    if (end != null) return 'Ends ${fmt.format(toEat(end))} EAT';
    return 'TBD';
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final id = controller.competitionId.value;
      final analytics = controller.scopedAnalytics.value;

      if (controller.isLoading.value && analytics == null) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.isForbiddenAccess.value) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 52,
                  color: Color(0xFFDC2626),
                ),
                const SizedBox(height: 12),
                Text(
                  'Unauthorized Competition',
                  style: getTextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black1D1D1D,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  controller.errorMessage.value,
                  textAlign: TextAlign.center,
                  style: getTextStyle(
                    fontSize: 13.5,
                    color: AppColors.secondaryTextColor,
                  ),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  onPressed: () => Get.back(),
                  child: const Text('Back to My Competitions'),
                ),
              ],
            ),
          ),
        );
      }

      if (controller.errorMessage.value.isNotEmpty && analytics == null) {
        return _AnalyticsErrorState(
          message: controller.errorMessage.value,
          onRetry: () => controller.retryAnalytics(id),
        );
      }

      if (analytics == null) {
        return const Center(child: Text('No analytics available yet.'));
      }

      final eng = analytics.engagement;
      final qual = analytics.qualificationQuiz;
      final weeklyFinal = analytics.weeklyFinalQuiz;
      final scheduleWindows = analytics.schedule.windows
          .where((w) => w.start != null || w.end != null)
          .toList();

      return RefreshIndicator(
        onRefresh: () => controller.refreshAnalytics(id),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
          children: [
            // 1. Competition Overview, Stage, Reach & 5-Window Schedule
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Competition Overview',
                          style: getTextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (analytics.currentStage.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.aliceBlueEAF3FF,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            analytics.currentStage.replaceAll('_', ' '),
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.royalBlue2F6BFF,
                            ),
                          ),
                        ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => controller.refreshAnalytics(id),
                        icon: const Icon(Icons.refresh, size: 20),
                      ),
                    ],
                  ),
                  if (analytics.overview.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      analytics.overview,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade700,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    children: [
                      _infoBadge(
                        Icons.visibility_outlined,
                        'Reach: ${analytics.reachCount} students',
                        const Color(0xFF4F46E5),
                      ),
                      _infoBadge(
                        Icons.forum_outlined,
                        analytics.isQnaCleared
                            ? 'Q&A Cycle Closed'
                            : 'Q&A Active (${eng.qnaThreadCount} threads)',
                        analytics.isQnaCleared
                            ? Colors.grey.shade700
                            : AppColors.mediumSeaGreen25B75C,
                      ),
                    ],
                  ),
                  if (scheduleWindows.isNotEmpty) ...[
                    const Divider(height: 22),
                    const Text(
                      '5-Window Lifecycle Schedule (EAT)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black1D1D1D,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...scheduleWindows.map(
                      (w) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              w.label,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: analytics.currentStage == w.key
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: analytics.currentStage == w.key
                                    ? AppColors.royalBlue2F6BFF
                                    : Colors.black87,
                              ),
                            ),
                            Text(
                              _formatEatWindow(w.start, w.end),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 2. Core Funnel Grid
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.42,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                AnalyticsStatCard(
                  title: 'Total Registrations',
                  value: '${eng.totalRegistrations}',
                  icon: Icons.groups_rounded,
                  backgroundColor: AppColors.aliceBlueEAF3FF,
                  borderColor: AppColors.lightSkyBlue97C2FF,
                  iconColor: AppColors.royalBlue2F6BFF,
                ),
                AnalyticsStatCard(
                  title: 'Active / Disqualified',
                  value: '${eng.activeParticipants} / ${eng.disqualifiedCount}',
                  icon: Icons.verified_user_outlined,
                  backgroundColor: AppColors.oldLaceFFF5E7,
                  borderColor: AppColors.lightSalmonFFC27A,
                  iconColor: AppColors.darkOrangeFF6B1A,
                ),
                AnalyticsStatCard(
                  title: 'Completed All Learning',
                  value: '${eng.completedAllLearningCount}',
                  icon: Icons.menu_book_rounded,
                  backgroundColor: AppColors.honeydewEFFFF2,
                  borderColor: AppColors.mediumAquamarine81E7A4,
                  iconColor: AppColors.mediumSeaGreen25B75C,
                ),
                AnalyticsStatCard(
                  title: 'Finalists Qualified',
                  value: '${analytics.finalistCount}',
                  icon: Icons.emoji_events_outlined,
                  backgroundColor: AppColors.ghostWhiteF6ECFF,
                  borderColor: AppColors.plumD8AFFF,
                  iconColor: AppColors.blueVioletA127FF,
                ),
              ],
            ),

            const SizedBox(height: 18),

            // 3. Learning & Content Social Engagement
            _SectionCard(
              title: 'Learning & Social Content Engagement',
              child: Column(
                children: [
                  _metricRow('Watched Training Video', '${eng.watchedVideoCount}'),
                  _metricRow('Read Digital Brochure', '${eng.readBrochureCount}'),
                  _metricRow('Completed Q&A Activity', '${eng.completedQnaCount}'),
                  _metricRow(
                    '1-on-1 Q&A Threads / Messages',
                    '${eng.qnaThreadCount} threads • ${eng.qnaMessageCount} msgs',
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: _interactionBox(
                          label: 'Video Interactions',
                          icon: Icons.play_circle_outline,
                          stats: eng.videoInteractions,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _interactionBox(
                          label: 'Brochure Interactions',
                          icon: Icons.description_outlined,
                          stats: eng.brochureInteractions,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4. Quiz Participation (Qualification & Weekly Final)
            _SectionCard(
              title: 'Quiz Participation & Speed',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Qualification Quiz',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: AppColors.royalBlue2F6BFF,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _metricRow('Total Attempts', '${qual.totalAttempts}'),
                  _metricRow(
                    'Passed / Failed',
                    '${qual.passedCount} passed • ${qual.failedCount} failed (${qual.passRate.toStringAsFixed(1)}%)',
                  ),
                  _metricRow(
                    'Avg Score / Avg Time',
                    '${qual.averagePercentage.toStringAsFixed(1)}% • ${_formatSeconds(qual.averageTimeTakenSeconds)}',
                  ),
                  const Divider(height: 20),
                  const Text(
                    'Weekly Final',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: AppColors.darkOrangeFF6B1A,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _metricRow('Finalist Attempts', '${weeklyFinal.totalAttempts}'),
                  _metricRow(
                    'Avg Score / Avg Time',
                    '${weeklyFinal.averagePercentage.toStringAsFixed(1)}% • ${_formatSeconds(weeklyFinal.averageTimeTakenSeconds)}',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 5. Top 3 Winners & Prizes
            _SectionCard(
              title: 'Top 3 Finalists & Prizes',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (analytics.top3Winners.isEmpty)
                    Text(
                      'Top 3 winners will populate once finalists complete the Weekly Final.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    )
                  else
                    ...analytics.top3Winners.map((w) {
                      final medal = w.rank == 1
                          ? '🥇'
                          : (w.rank == 2 ? '🥈' : '🥉');
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Text(medal, style: const TextStyle(fontSize: 22)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    w.fullName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    w.university,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${w.coinsEarned} coins',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                    color: AppColors.blueViolet9333EA,
                                  ),
                                ),
                                Text(
                                  '${w.percentage.toStringAsFixed(1)}% • ${_formatSeconds(w.timeTakenSeconds)}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    }),
                  if (analytics.prizes.isNotEmpty) ...[
                    const Divider(height: 20),
                    const Text(
                      'Gift of the Week Slots',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...analytics.prizes.map(
                      (p) => _metricRow(p.title, p.prize),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 6. University Breakdown
            _SectionCard(
              title: 'University Breakdown',
              child: analytics.universityBreakdown.isEmpty
                  ? Text(
                      'No university registrations recorded yet.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Colors.grey.shade600,
                      ),
                    )
                  : Column(
                      children: analytics.universityBreakdown
                          .take(controller.visibleTopSchoolCount.value)
                          .map(
                            (u) => Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.university,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      _uniStat('Reg', u.registrations),
                                      _uniStat('Learned', u.learningCompletions),
                                      _uniStat('Qualified', u.qualifiers),
                                      _uniStat('Finalists', u.finalists),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
            ),
            if (controller.showTopSchoolLoadMore)
              Center(
                child: TextButton(
                  onPressed: controller.loadMoreTopSchools,
                  child: const Text('Load More Universities'),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _infoBadge(IconData icon, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.black1D1D1D,
            ),
          ),
        ],
      ),
    );
  }

  Widget _interactionBox({
    required String label,
    required IconData icon,
    required ProPartnerContentInteractionStats stats,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: AppColors.royalBlue2F6BFF),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '♥ ${stats.likes}   💬 ${stats.comments}   ↗ ${stats.shares}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _uniStat(String label, int count) {
    return Column(
      children: [
        Text(
          '$count',
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: AppColors.black1D1D1D,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: getTextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _AnalyticsErrorState extends StatelessWidget {
  const _AnalyticsErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 40),
            const SizedBox(height: 8),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 10),
            ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
