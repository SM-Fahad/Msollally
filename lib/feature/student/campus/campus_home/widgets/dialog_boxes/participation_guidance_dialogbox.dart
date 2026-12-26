import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/student_campus_fursa_zone_model.dart';

class ParticipationGuidanceDialogbox extends StatelessWidget {
  final CompetitionModel? competition;
  final FursaStudentStateModel? studentState;

  const ParticipationGuidanceDialogbox({
    super.key,
    this.competition,
    this.studentState,
  });

  String _formatWindow(DateTime? start, DateTime? end) {
    final fmt = DateFormat('EEE, MMM d • HH:mm');
    // Display in EAT (UTC+3)
    DateTime toEat(DateTime dt) => dt.toUtc().add(const Duration(hours: 3));
    if (start != null && end != null) {
      return '${fmt.format(toEat(start))} – ${fmt.format(toEat(end))} EAT';
    }
    if (start != null) {
      return 'Starts ${fmt.format(toEat(start))} EAT';
    }
    if (end != null) {
      return 'Ends ${fmt.format(toEat(end))} EAT';
    }
    return 'Schedule TBD';
  }

  @override
  Widget build(BuildContext context) {
    final guidance = studentState?.participationGuidance;
    final schedule = studentState?.schedule;

    final overview = (guidance != null && guidance.overview.isNotEmpty)
        ? guidance.overview
        : '';

    final steps = (guidance != null && guidance.steps.isNotEmpty)
        ? guidance.steps
        : (competition?.howToParticipateOverride?.isNotEmpty == true
              ? competition!.howToParticipateOverride!
              : <String>[
                  'Register during Registration or Learning Phase',
                  'Watch the product video and read the digital brochure',
                  'Ask questions in the private 1-on-1 Q&A chat with the Pro-Partner',
                  'Earn bonus points through daily check-in, sharing, and friend referrals',
                  'Pass the 1-attempt Qualification Quiz to advance as a finalist',
                  'Compete in the Weekly Final to win Gift-of-the-Week prizes',
                ]);

    final rules = (guidance != null && guidance.rules.isNotEmpty)
        ? guidance.rules
        : <String>[
            '1st App Minimize during any quiz = Immediate Cycle Disqualification',
            'Qualification Quiz is strictly 1 attempt only',
            'Q&A live chat allows text and emojis only (no links or attachments)',
          ];

    final notes = (guidance != null && guidance.importantNotes.isNotEmpty)
        ? guidance.importantNotes
        : (competition?.importantNotesOverride?.isNotEmpty == true
              ? competition!.importantNotesOverride!
              : <String>[
                  'All schedule windows run in East Africa Time (EAT, UTC+3)',
                  'During Post-Qualification Prep, non-qualifiers can study materials for 0 points',
                  'Leaderboard tie-breaker: Coins DESC → Percentage DESC → Fastest Time',
                ]);

    final windows = schedule?.windows ?? const <FursaScheduleWindow>[];
    final hasExplicitWindows = windows.any(
      (w) => w.start != null || w.end != null,
    );

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.all(20),
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 620),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Participation Guidance',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black1D1D1D,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          competition?.competitionName.isNotEmpty == true
                              ? competition!.competitionName
                              : 'Fursa Zone Weekly Competition (EAT / UTC+3)',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Icon(
                      Icons.close,
                      size: 20,
                      color: Colors.grey,
                    ),
                  ),
                ],
              ),
              if (overview.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.ghostWhiteFAF5FF,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    overview,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.black1D1D1D,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _buildSectionHeader('📅 5-Window Schedule (EAT)'),
              const SizedBox(height: 10),
              if (hasExplicitWindows)
                ...windows.map(
                  (w) => _buildTimelineBox(
                    '${w.label}: ${_formatWindow(w.start, w.end)}',
                    studentState?.currentStage == w.key
                        ? AppColors.lavenderF3E8FF
                        : AppColors.aliceBlueEFF6FF,
                    isCurrent: studentState?.currentStage == w.key,
                  ),
                )
              else ...[
                _buildTimelineBox(
                  '${competition?.learningPhaseRange ?? 'Mon – Wed'}: Learning Phase',
                  AppColors.ghostWhiteFAF5FF,
                ),
                _buildTimelineBox(
                  '${competition?.qualificationQuizRange ?? 'Thursday'}: Qualification Quiz',
                  AppColors.aliceBlueEFF6FF,
                ),
                _buildTimelineBox(
                  'Fri – Sat: Post-Qualification Prep',
                  AppColors.honeydewF0FDF4,
                ),
                _buildTimelineBox(
                  '${competition?.weeklyFinalsRange ?? 'Sunday'}: Weekly Final',
                  AppColors.seaShellFFF7ED,
                ),
              ],
              const SizedBox(height: 20),
              _buildSectionHeader('🎯 How to Participate'),
              const SizedBox(height: 10),
              ...steps.asMap().entries.map(
                (entry) => _buildNumberedItem(entry.key + 1, entry.value),
              ),
              if (rules.isNotEmpty) ...[
                const SizedBox(height: 20),
                _buildSectionHeader('🛡 Official Rules'),
                const SizedBox(height: 10),
                ...rules.map(_buildBulletItem),
              ],
              if (notes.isNotEmpty) ...[
                const SizedBox(height: 20),
                _buildSectionHeader('⚠ Important Notes'),
                const SizedBox(height: 10),
                ...notes.map(_buildBulletItem),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.blueViolet9333EA,
        fontWeight: FontWeight.w600,
        fontSize: 15,
      ),
    );
  }

  Widget _buildTimelineBox(
    String text,
    Color bgColor, {
    bool isCurrent = false,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
        border: isCurrent
            ? Border.all(color: AppColors.blueViolet9333EA, width: 1.2)
            : null,
      ),
      child: Row(
        children: [
          if (isCurrent) ...[
            const Icon(
              Icons.radio_button_checked,
              size: 15,
              color: AppColors.blueViolet9333EA,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: isCurrent
                    ? AppColors.black1D1D1D
                    : AppColors.secondaryTextColor,
                fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNumberedItem(int index, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$index. ',
            style: const TextStyle(
              color: AppColors.blueViolet9333EA,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.secondaryTextColor,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBulletItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '• ',
            style: TextStyle(color: AppColors.secondaryTextColor),
          ),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.secondaryTextColor,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
