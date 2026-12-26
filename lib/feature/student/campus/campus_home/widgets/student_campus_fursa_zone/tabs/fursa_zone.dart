import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:msollaally/core/common/widgets/shimmer_loading.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/student_campus_fursa_zone_model.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/competition_registration_dialogbox.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/controller/dialogbox_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/digital_brochure_dialog.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/final_quiz_dialog.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/participation_guidance_dialogbox.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/product_training_video_dialog.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/qa_chat_assistant_dialog.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/quiz_info_dialog.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/learning_phase_alert.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/student_campus_fursa_zone/fursa_zone_screen/widgets/bonus_points_card.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/student_campus_fursa_zone/fursa_zone_screen/widgets/participation_and_register.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/student_campus_fursa_zone/fursa_zone_screen/widgets/qualification_card.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/task_action_card.dart';

class FursaZone extends StatelessWidget {
  const FursaZone({super.key});

  String _formatEatShort(DateTime? dt) {
    if (dt == null) return 'TBD';
    final eat = dt.toUtc().add(const Duration(hours: 3));
    return '${DateFormat('MMM d, HH:mm').format(eat)} EAT';
  }

  Color _stageColor(String stage) {
    switch (stage) {
      case 'REGISTRATION':
        return AppColors.dodgerBlue155DFC;
      case 'LEARNING_PHASE':
        return AppColors.blueViolet9333EA;
      case 'QUALIFICATION_QUIZ':
        return AppColors.dodgerBlue1D61FF;
      case 'POST_QUALIFICATION_LEARNING':
        return const Color(0xFF0D9488);
      case 'WEEKLY_FINAL':
        return AppColors.orangeRedF54900;
      case 'COMPLETED':
        return AppColors.seaGreen16A34A;
      case 'CANCELLED':
        return Colors.red.shade600;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<DialogboxController>()) {
      Get.put(DialogboxController());
    }
    return GetBuilder<StudentCampusController>(
      builder: (controller) {
        return Obx(() {
          if (controller.isLoadingFursaZone.value) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  ShimmerLoading.card(height: 180, borderRadius: 16),
                  const SizedBox(height: 20),
                  ShimmerLoading.card(height: 80, borderRadius: 12),
                  const SizedBox(height: 28),
                  ShimmerLoading.list(
                    itemCount: 3,
                    height: 90,
                    borderRadius: 12,
                  ),
                ],
              ),
            );
          }

          if (controller.competitionsList.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.emoji_events_outlined,
                      size: 52,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No Active Competition',
                      style: TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Check back soon for the next weekly Fursa Zone cycle!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final activeComp = controller.activeCompetition!;
          final studentState = controller.activeStudentState.value;
          final currentStage =
              (studentState?.currentStage.isNotEmpty == true
                      ? studentState!.currentStage
                      : (activeComp.currentStage.isNotEmpty
                            ? activeComp.currentStage
                            : activeComp.status))
                  .toUpperCase();
          final isRegistered =
              studentState?.registration.isRegistered ?? activeComp.isRegistered;
          final canRegister = studentState != null
              ? studentState.effectiveCanRegister
              : (!isRegistered &&
                    (currentStage == 'REGISTRATION' ||
                        currentStage == 'LEARNING_PHASE' ||
                        currentStage == 'ACTIVE' ||
                        currentStage == 'ONGOING'));
          final isUpcomingBeforeReg =
              (studentState?.isBeforeRegistrationStart == true) ||
              currentStage == 'DRAFT' ||
              currentStage == 'UPCOMING';
          final resolvedPrizes =
              (studentState != null && studentState.prizes.isNotEmpty)
              ? studentState.prizes
              : (activeComp.prizes ?? const [])
                    .asMap()
                    .entries
                    .map(
                      (e) => FursaPrizeSlotModel.fromDynamic(e.value, e.key),
                    )
                    .toList();

          return RefreshIndicator(
            onRefresh: () => controller.loadFursaZoneData(
              fetchStudentState: true,
              initialCompetitionId: activeComp.id,
            ),
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Multi-competition selector if more than 1 active competition
                  if (controller.competitionsList.length > 1) ...[
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: controller.competitionsList.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, idx) {
                          final item = controller.competitionsList[idx];
                          final isSelected =
                              idx == controller.selectedCompetitionIndex.value;
                          return ChoiceChip(
                            label: Text(item.competitionName),
                            selected: isSelected,
                            selectedColor: AppColors.blueViolet9333EA,
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            onSelected: (_) => controller.selectCompetition(idx),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  // Banner Image
                  if (controller.fursaZoneBannerImage.value.isNotEmpty) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child:
                          controller.fursaZoneBannerImage.value.startsWith(
                            'http',
                          )
                          ? Image.network(
                              controller.fursaZoneBannerImage.value,
                              width: double.infinity,
                              height: 165,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                height: 165,
                                color: Colors.grey.shade200,
                                alignment: Alignment.center,
                                child: const Icon(Icons.image_outlined, size: 40),
                              ),
                            )
                          : Image.asset(
                              controller.fursaZoneBannerImage.value,
                              width: double.infinity,
                              height: 165,
                              fit: BoxFit.cover,
                            ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Header + Authoritative Stage Badge
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (controller.fursaZoneSponsorImage.value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(right: 12.0),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              controller.fursaZoneSponsorImage.value,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (c, e, s) =>
                                  const Icon(Icons.business, size: 36),
                            ),
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              activeComp.competitionName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 17,
                                color: Colors.black87,
                              ),
                            ),
                            if (activeComp.brandSlogan != null &&
                                activeComp.brandSlogan!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Text(
                                  activeComp.brandSlogan!,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _stageColor(
                                      currentStage,
                                    ).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: _stageColor(currentStage),
                                    ),
                                  ),
                                  child: Text(
                                    studentState?.stageLabel ??
                                        currentStage.replaceAll('_', ' '),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: _stageColor(currentStage),
                                    ),
                                  ),
                                ),
                                if (isRegistered)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.honeydewF0FDF4,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: AppColors.seaGreen16A34A,
                                      ),
                                    ),
                                    child: Text(
                                      studentState?.registration.isFinalist ==
                                              true
                                          ? 'Finalist 🏆'
                                          : 'Registered ✓',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.seaGreen16A34A,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  if (controller.isLoadingStudentState.value) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 2),
                  ],

                  // Disqualification Banner
                  if (studentState?.registration.isDisqualifiedFromCycle ==
                      true) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.gpp_bad_outlined,
                            color: Color(0xFFDC2626),
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Disqualified from Current Cycle',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: Color(0xFF991B1B),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatDisqualificationReason(
                                    studentState!
                                        .registration
                                        .disqualificationReason,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: Color(0xFFB91C1C),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Post-Qualification Prep Non-Qualifier Banner (0 Points notice)
                  if (studentState?.isPostQualificationNonQualifier == true &&
                      studentState?.registration.isDisqualifiedFromCycle !=
                          true) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFCD34D)),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Color(0xFFD97706),
                            size: 22,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Post-Qualification Prep: You can still watch the video, read the brochure, and ask Q&A for study purposes, but non-qualified students earn 0 points/rewards and are not eligible for the Weekly Final.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: Color(0xFF92400E),
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Participation Guidance + Registration CTA
                  ParticipationAndRegister(
                    isRegistered: isRegistered,
                    canRegister: canRegister,
                    disabledLabel: isUpcomingBeforeReg ? 'Upcoming' : 'Closed',
                    onParticipationTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => ParticipationGuidanceDialogbox(
                          competition: activeComp,
                          studentState: studentState,
                        ),
                      );
                    },
                    onRegisterTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => CompetitionRegistrationDialog(
                          competitionId: activeComp.id,
                          competitionName: activeComp.competitionName,
                        ),
                      );
                    },
                    onDisabledRegisterTap: () {
                      if (studentState?.registration.isDisqualifiedFromCycle ==
                          true) {
                        EasyLoading.showError(
                          'You are disqualified from this competition cycle.',
                        );
                      } else if (isUpcomingBeforeReg) {
                        final regStart =
                            studentState?.schedule.registrationStart ??
                            activeComp.startDate;
                        EasyLoading.showInfo(
                          regStart != null
                              ? 'Registration opens ${_formatEatShort(regStart)}.'
                              : 'Registration has not opened yet.',
                        );
                      } else {
                        EasyLoading.showInfo(
                          'Registration is only open during the Registration and Learning phases.',
                        );
                      }
                    },
                  ),

                  // 3 Gift-of-the-Week Prize Slots
                  if (resolvedPrizes.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _buildPrizesCard(resolvedPrizes),
                  ],

                  // Guidelines & Description
                  if ((activeComp.competitionGuidelines != null &&
                          activeComp.competitionGuidelines!.isNotEmpty) ||
                      (studentState
                              ?.participationGuidance
                              .overview
                              .isNotEmpty ==
                          true)) ...[
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Guidelines & Overview',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 6),
                          if (studentState
                                  ?.participationGuidance
                                  .overview
                                  .isNotEmpty ==
                              true)
                            Text(
                              studentState!.participationGuidance.overview,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.grey.shade700,
                                height: 1.4,
                              ),
                            )
                          else
                            Html(
                              data: activeComp.competitionGuidelines,
                              style: {
                                'body': Style(
                                  margin: Margins.zero,
                                  padding: HtmlPaddings.zero,
                                  fontSize: FontSize(13.5),
                                  color: Colors.grey.shade700,
                                ),
                              },
                            ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // Server-Authoritative Roadmap
                  ..._buildPhaseRoadmap(
                    context,
                    controller,
                    activeComp,
                    studentState,
                    currentStage,
                    isRegistered,
                  ),

                  const SizedBox(height: 30),
                ],
              ),
            ),
          );
        });
      },
    );
  }

  String _formatDisqualificationReason(String? reason) {
    if (reason == null || reason.trim().isEmpty) {
      return 'Your quiz attempt violated anti-cheat rules. You remain blocked for this weekly cycle.';
    }
    if (reason.toUpperCase() == 'QUIZ_MINIMIZED') {
      return 'Reason: App was minimized or backgrounded during an active quiz session (QUIZ_MINIMIZED).';
    }
    return 'Reason: $reason';
  }

  Widget _buildPrizesCard(List<FursaPrizeSlotModel> prizes) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFAF5FF), Color(0xFFEFF6FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE9D5FF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.card_giftcard_rounded,
                size: 18,
                color: AppColors.blueViolet9333EA,
              ),
              SizedBox(width: 6),
              Text(
                'Gift of the Week Prizes',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: AppColors.black1D1D1D,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: prizes.take(3).map((slot) {
              final badgeEmoji = slot.rank == 1
                  ? '🥇'
                  : (slot.rank == 2 ? '🥈' : '🥉');
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    children: [
                      Text(badgeEmoji, style: const TextStyle(fontSize: 18)),
                      const SizedBox(height: 4),
                      Text(
                        slot.title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        slot.prize,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.black1D1D1D,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildPhaseRoadmap(
    BuildContext context,
    StudentCampusController controller,
    CompetitionModel activeComp,
    FursaStudentStateModel? studentState,
    String currentStage,
    bool isRegistered,
  ) {
    final isDisqualified =
        studentState?.registration.isDisqualifiedFromCycle == true;

    // Server-computed authoritative button flags (with clean fallback if state is still loading)
    final canAccessLearning = studentState != null
        ? studentState.buttons.canAccessLearning
        : (isRegistered &&
              !isDisqualified &&
              (currentStage == 'LEARNING_PHASE' ||
                  currentStage == 'POST_QUALIFICATION_LEARNING'));
    final canUseQna = studentState != null
        ? studentState.buttons.canUseQna
        : (isRegistered &&
              !isDisqualified &&
              (currentStage == 'LEARNING_PHASE' ||
                  currentStage == 'POST_QUALIFICATION_LEARNING'));
    final canTakeQualificationQuiz = studentState != null
        ? studentState.buttons.canTakeQualificationQuiz
        : (isRegistered &&
              !isDisqualified &&
              currentStage == 'QUALIFICATION_QUIZ');
    final canTakeWeeklyFinal = studentState != null
        ? studentState.buttons.canTakeWeeklyFinal
        : (isRegistered && !isDisqualified && currentStage == 'WEEKLY_FINAL');

    final isZeroPointPostQual =
        studentState?.isPostQualificationNonQualifier == true;

    final isLearningCompleted =
        studentState?.registration.hasCompletedLearning ??
        (controller.taskCompleted['learning_phase_completed'] ?? false);
    final isQualCompleted =
        (studentState?.registration.hasPassedQualification == true ||
            studentState?.registration.hasAttemptedQualification == true) ||
        (controller.taskCompleted['qualification_phase_completed'] ?? false);
    final isFinalCompleted =
        studentState?.registration.hasCompletedWeeklyFinal ??
        (controller.taskCompleted['final_phase_completed'] ?? false);

    final isLearningLocked = !canAccessLearning && !canUseQna;

    final widgets = <Widget>[];

    if (isRegistered && !isDisqualified) {
      widgets.add(const BonusCard());
      widgets.add(const SizedBox(height: 16));
    }

    // Learning Phase & Post-Qualification Prep Card
    widgets.add(
      CustomPhaseCard(
        title: currentStage == 'POST_QUALIFICATION_LEARNING'
            ? 'Post-Qualification Prep & Q&A'
            : 'Learning Phase & Q&A',
        isLocked: isLearningLocked,
        isCompleted: isLearningCompleted,
        isActive: canAccessLearning || canUseQna,
        lockedMessage: isDisqualified
            ? 'You are disqualified from this competition cycle.'
            : (isRegistered
                  ? 'Learning & Q&A window is not currently open.'
                  : 'Register first to unlock learning materials and Q&A.'),
        child: Column(
          children: [
            Obx(
              () => LearningPhaseAlert(
                isCompleted:
                    controller.taskCompleted['learning_phase_completed'] ??
                    false,
              ),
            ),
            const SizedBox(height: 16),
            TaskActionCard(
              taskKey: 'video_task',
              title: 'Watch Product Clip',
              taskColor: const Color(0xFFA855F7),
              buttonText: 'WATCH CLIP',
              taskIcon: Icons.video_call_outlined,
              subtitle: 'Watch, like, comment & share training video',
              points: isZeroPointPostQual
                  ? '0 pts (Study)'
                  : '+${activeComp.videoPoints} pts',
              buttonColor: AppColors.black0F1117,
              isEnabled: canAccessLearning,
              onTaskCompleted: () {
                showDialog(
                  context: context,
                  builder: (_) => ProductTrainingVideoDialog(
                    competitionId: activeComp.id,
                    competitionName: activeComp.competitionName,
                    videoUrl: activeComp.promoVideoLink,
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            TaskActionCard(
              taskKey: 'brochure_task',
              title: 'Read Digital Brochure',
              taskColor: const Color(0xFF3B82F6),
              buttonText: 'READ CONTENTS',
              taskIcon: Icons.menu_book_outlined,
              subtitle: 'Read brochure, comment & share materials',
              points: isZeroPointPostQual
                  ? '0 pts (Study)'
                  : '+${activeComp.brochurePoints} pts',
              buttonColor: AppColors.black0F1117,
              isEnabled: canAccessLearning,
              onTaskCompleted: () {
                showDialog(
                  context: context,
                  builder: (_) => DigitalBrochureDialog(
                    competitionId: activeComp.id,
                    competitionName: activeComp.competitionName,
                    brochureUrl: activeComp.partnerInfoFileLink,
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            TaskActionCard(
              taskKey: 'chat_task',
              title: '1-on-1 Pro-Partner Q&A',
              taskColor: const Color(0xFFF97316),
              buttonText: 'OPEN Q&A',
              taskIcon: Icons.chat_outlined,
              subtitle: 'Private live chat with Pro-Partner (text & emoji)',
              points: isZeroPointPostQual
                  ? '0 pts (Study)'
                  : '+${activeComp.qnaPoints} pts',
              buttonColor: const Color(0xFFF97316),
              isEnabled: canUseQna,
              onTaskCompleted: () {
                if (!canUseQna) {
                  EasyLoading.showInfo('Q&A chat is currently unavailable.');
                  return;
                }
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => QAChatAssistantDialog(
                    competitionId: activeComp.id,
                    competitionTitle: activeComp.competitionName,
                    isQnaCleared: studentState?.isQnaCleared ?? false,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );

    // Qualification Quiz Card
    final qualStart =
        studentState?.schedule.qualificationQuizStart ??
        activeComp.qualificationDate;
    widgets.add(const SizedBox(height: 16));
    widgets.add(
      GestureDetector(
        onTap: !canTakeQualificationQuiz
            ? () {
                if (isDisqualified) {
                  EasyLoading.showError(
                    'You are disqualified from this competition cycle.',
                  );
                } else if (!isRegistered) {
                  EasyLoading.showInfo(
                    'Register first to unlock the Qualification Quiz.',
                  );
                } else if (isQualCompleted) {
                  EasyLoading.showInfo(
                    'Qualification Quiz allows 1 attempt only.',
                  );
                } else {
                  EasyLoading.showInfo(
                    'Qualification Quiz window is not currently open.',
                  );
                }
              }
            : null,
        child: QuizCard(
          isEnabled: canTakeQualificationQuiz,
          isCompleted: isQualCompleted,
          title: 'Qualification Quiz',
          subtitle: canTakeQualificationQuiz
              ? 'Live now • 1 attempt only • Do not minimize app'
              : (studentState?.registration.hasPassedQualification == true
                    ? 'Passed ✓ — Qualified for Weekly Final!'
                    : 'Window: ${_formatEatShort(qualStart)}'),
          tagText: 'Stage 2',
          tagColor: AppColors.dodgerBlue1D61FF,
          buttonActiveColor: AppColors.dodgerBlue1D61FF,
          borderColor: AppColors.dodgerBlue1D61FF,
          onTap: () {
            showDialog(
              context: context,
              builder: (_) => const QuizInfoDialog(),
            );
          },
        ),
      ),
    );

    // Weekly Final Card
    final finalStart =
        studentState?.schedule.weeklyFinalStart ??
        activeComp.finalCompetitionDate;
    widgets.add(const SizedBox(height: 16));
    widgets.add(
      GestureDetector(
        onTap: !canTakeWeeklyFinal
            ? () {
                if (isDisqualified) {
                  EasyLoading.showError(
                    'You are disqualified from this competition cycle.',
                  );
                } else if (!isRegistered) {
                  EasyLoading.showInfo('Register and qualify first.');
                } else if (studentState?.registration.isFinalist != true &&
                    studentState?.registration.hasPassedQualification != true) {
                  EasyLoading.showInfo(
                    'Only qualified finalists can enter the Weekly Final.',
                  );
                } else {
                  EasyLoading.showInfo(
                    'Weekly Final window is not currently open.',
                  );
                }
              }
            : null,
        child: QuizCard(
          isEnabled: canTakeWeeklyFinal,
          isCompleted: isFinalCompleted,
          title: 'Weekly Final',
          subtitle: canTakeWeeklyFinal
              ? 'Finalist round live • Do not minimize app'
              : 'Window: ${_formatEatShort(finalStart)}',
          tagText: 'Stage 3',
          tagColor: AppColors.orangeRedF54900,
          buttonActiveColor: AppColors.orangeRedF54900,
          bgColor: AppColors.navajoWhiteAlpha66FFD6A7,
          icon: Icons.emoji_events_outlined,
          iconColor: AppColors.orangeRedF54900,
          borderColor: AppColors.orangeRedF54900,
          buttonText: 'Start Weekly Final',
          onTap: () {
            showDialog(
              context: context,
              builder: (_) => const FinalQuizDialog(),
            );
          },
        ),
      ),
    );

    return widgets;
  }
}

class CustomPhaseCard extends StatefulWidget {
  final String title;
  final bool isLocked;
  final bool isCompleted;
  final bool isActive;
  final String lockedMessage;
  final Widget child;

  const CustomPhaseCard({
    super.key,
    required this.title,
    required this.isLocked,
    required this.isCompleted,
    required this.isActive,
    required this.child,
    this.lockedMessage = 'Register first to unlock this phase.',
  });

  @override
  State<CustomPhaseCard> createState() => _CustomPhaseCardState();
}

class _CustomPhaseCardState extends State<CustomPhaseCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.isActive;
  }

  @override
  void didUpdateWidget(CustomPhaseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      _expanded = widget.isActive;
    }
  }

  void _handleTap() {
    if (widget.isLocked) {
      EasyLoading.showInfo(widget.lockedMessage);
      return;
    }
    setState(() {
      _expanded = !_expanded;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: widget.isLocked ? Colors.grey.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.isActive
              ? AppColors.blueViolet9333EA
              : Colors.grey.shade200,
          width: widget.isActive ? 1.5 : 1.0,
        ),
        boxShadow: widget.isActive
            ? [
                BoxShadow(
                  color: AppColors.blueViolet9333EA.withValues(alpha: 0.1),
                  blurRadius: 8,
                ),
              ]
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: _handleTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Row(
                children: [
                  if (widget.isCompleted)
                    const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 24,
                    )
                  else if (widget.isLocked)
                    const Icon(Icons.lock, color: Colors.grey, size: 24)
                  else if (widget.isActive)
                    const Icon(
                      Icons.play_circle_fill,
                      color: AppColors.blueViolet9333EA,
                      size: 24,
                    )
                  else
                    const Icon(
                      Icons.circle_outlined,
                      color: Colors.grey,
                      size: 24,
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        color: widget.isLocked ? Colors.grey : Colors.black87,
                      ),
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: widget.isLocked ? Colors.grey : Colors.black54,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
              child: widget.child,
            ),
            crossFadeState: _expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 300),
          ),
        ],
      ),
    );
  }
}
