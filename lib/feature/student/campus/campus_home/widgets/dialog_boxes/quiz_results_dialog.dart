import 'package:flutter/material.dart';
import 'package:msollaally/core/const/appcolors.dart';

class QuizResultsDialog extends StatelessWidget {
  final int correctAnswers;
  final int totalQuestions;
  final int timeLimit;
  final double? serverPercentage;
  final bool? serverQualified;
  final int? coinsEarned;
  final String quizType;
  final VoidCallback? onClose;

  const QuizResultsDialog({
    super.key,
    required this.correctAnswers,
    required this.totalQuestions,
    required this.timeLimit,
    this.serverPercentage,
    this.serverQualified,
    this.coinsEarned,
    this.quizType = 'QUALIFICATION',
    this.onClose,
  });

  String _formatDuration(int seconds) {
    if (seconds <= 0) return '--';
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return mins > 0 ? '${mins}m ${secs}s' : '${secs}s';
  }

  @override
  Widget build(BuildContext context) {
    final double score =
        serverPercentage ??
        (totalQuestions > 0 ? (correctAnswers / totalQuestions) * 100 : 0.0);
    final bool isWeeklyFinal = quizType.toUpperCase() == 'WEEKLY_FINAL';
    final bool qualified = serverQualified ?? (score >= 70);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 400),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              isWeeklyFinal ? 'Weekly Final Results' : 'Qualification Results',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Text(
              '${score.toStringAsFixed(1)}%',
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: (isWeeklyFinal || qualified)
                    ? AppColors.seaGreen16A34A
                    : Colors.red.shade600,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: (isWeeklyFinal || qualified)
                    ? AppColors.honeydewF0FDF4
                    : AppColors.seaShellFFF7ED,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (isWeeklyFinal || qualified)
                      ? AppColors.gainsboroD1FAE5
                      : AppColors.navajoWhiteFFD6A7,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    isWeeklyFinal
                        ? 'Final Attempt Recorded!'
                        : (qualified
                              ? 'Congratulations! You Qualified!'
                              : 'Attempt Completed'),
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.bold,
                      color: (isWeeklyFinal || qualified)
                          ? AppColors.teal059669
                          : AppColors.orangeRedEA580C,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isWeeklyFinal
                        ? 'Check the Weekly Final Leaderboard to track your rank and time-based tie-breaker.'
                        : (qualified
                              ? 'You have qualified for the Weekly Final round!'
                              : 'Qualification Quiz is 1 attempt per cycle. You can still study materials during Post-Qualification Prep.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: (isWeeklyFinal || qualified)
                          ? AppColors.teal047857
                          : AppColors.saddleBrown9A3412,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                children: [
                  if (totalQuestions > 0) ...[
                    _buildStatRow(
                      'Correct Answers:',
                      '$correctAnswers / $totalQuestions',
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (coinsEarned != null) ...[
                    _buildStatRow('Coins Earned:', '+$coinsEarned coins'),
                    const SizedBox(height: 8),
                  ],
                  _buildStatRow(
                    'Official Server Time:',
                    _formatDuration(timeLimit),
                  ),
                  if (!isWeeklyFinal) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Status:',
                          style: TextStyle(fontWeight: FontWeight.w500),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: qualified ? Colors.green : Colors.red,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            qualified ? 'QUALIFIED' : 'NOT QUALIFIED',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  onClose?.call();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.black020617,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Return to Fursa Zone',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500),
        ),
        Text(
          value,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
