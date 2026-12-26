import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/qa_chat_assistant_dialog.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/leaderboard_widget.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/student_campus_fursa_zone/tabs/fursa_zone.dart';

class StudentCampusFursaZone extends StatefulWidget {
  final int? initialCompetitionId;
  final bool openQnaOnLoad;
  final String? initialThreadId;

  const StudentCampusFursaZone({
    super.key,
    this.initialCompetitionId,
    this.openQnaOnLoad = false,
    this.initialThreadId,
  });

  @override
  State<StudentCampusFursaZone> createState() => _StudentCampusFursaZoneState();
}

class _StudentCampusFursaZoneState extends State<StudentCampusFursaZone>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final StudentCampusController _controller;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _controller = Get.isRegistered<StudentCampusController>()
        ? Get.find<StudentCampusController>()
        : Get.put(StudentCampusController());

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final argCompId = Get.arguments is int
          ? Get.arguments as int
          : (Get.arguments is Map && Get.arguments['competitionId'] != null
                ? int.tryParse('${Get.arguments['competitionId']}')
                : null);
      final targetCompId = widget.initialCompetitionId ?? argCompId;

      await _controller.loadFursaZoneData(
        fetchStudentState: true,
        initialCompetitionId: targetCompId,
      );

      if (widget.openQnaOnLoad && mounted) {
        final comp = _controller.activeCompetition;
        if (comp != null) {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => QAChatAssistantDialog(
              competitionId: comp.id,
              competitionTitle: comp.competitionName,
              initialThreadId: widget.initialThreadId,
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Fursa Zone',
          style: TextStyle(
            color: AppColors.black1D1D1D,
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Refresh State',
            onPressed: () {
              _controller.loadFursaZoneData(
                fetchStudentState: true,
                initialCompetitionId: _controller.activeCompetition?.id,
              );
            },
            icon: const Icon(Icons.refresh, color: AppColors.black1D1D1D),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.blueViolet9333EA,
          unselectedLabelColor: Colors.grey.shade600,
          indicatorColor: AppColors.blueViolet9333EA,
          labelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
          tabs: const [
            Tab(text: 'Competition'),
            Tab(text: 'Leaderboard'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          const FursaZone(),
          _FursaLeaderboardTab(controller: _controller),
        ],
      ),
    );
  }
}

class _FursaLeaderboardTab extends StatelessWidget {
  final StudentCampusController controller;

  const _FursaLeaderboardTab({required this.controller});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final comp = controller.activeCompetition;
      if (comp == null) {
        return const Center(
          child: Text(
            'No active competition leaderboard available.',
            style: TextStyle(color: Colors.grey),
          ),
        );
      }

      final isWeeklyFinal = controller.isWeekly.value;
      final list = controller.currentList;

      return RefreshIndicator(
        onRefresh: () => controller.fetchLeaderboardData(comp.id),
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: controller.showWeekly,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isWeeklyFinal
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Weekly Final',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: isWeeklyFinal
                                  ? AppColors.blueViolet9333EA
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: controller.showAllTime,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: !isWeeklyFinal
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'Qualification',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: !isWeeklyFinal
                                  ? AppColors.blueViolet9333EA
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Ranked by Coins Earned → Accuracy % → Fastest Server Time',
                style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            if (controller.isLoadingLeaderboard.value)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  children: [
                    Icon(
                      Icons.emoji_events_outlined,
                      size: 48,
                      color: Colors.grey.shade400,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isWeeklyFinal
                          ? 'No Weekly Final results yet.'
                          : 'No Qualification Quiz results yet.',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              )
            else
              ...list.map(
                (item) => LeaderboardItemWidget(
                  model: item,
                  isCurrentUser: item.isCurrentUser,
                ),
              ),
          ],
        ),
      );
    });
  }
}
