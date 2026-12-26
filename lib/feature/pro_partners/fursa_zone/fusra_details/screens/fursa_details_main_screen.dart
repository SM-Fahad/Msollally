import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/const/appcolors.dart';

import '../analytic/screens/analytics_screen.dart';
import '../details/controller/fusra_details_controller.dart';
import '../details/screens/details_screen.dart';
import '../qna/screens/pro_partner_qna_inbox_screen.dart';
import '../register/screens/registrations_screen.dart';
import '../widgets/fusra_details_app_bar.dart';

class FursaDetailsMainScreen extends StatefulWidget {
  final int initialTabIndex;
  final String? initialQnaThreadId;

  const FursaDetailsMainScreen({
    super.key,
    this.initialTabIndex = 0,
    this.initialQnaThreadId,
  });

  @override
  State<FursaDetailsMainScreen> createState() => _FursaDetailsMainScreenState();
}

class _FursaDetailsMainScreenState extends State<FursaDetailsMainScreen> {
  late final FusraDetailsController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.isRegistered<FusraDetailsController>()
        ? Get.find<FusraDetailsController>()
        : Get.put(FusraDetailsController());

    final rawArgs = Get.arguments;
    final String? argId = rawArgs is Map
        ? rawArgs['competitionId']?.toString()
        : rawArgs?.toString();
    if (argId != null && argId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.loadCompetitionWorkspace(argId);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DefaultTabController(
      length: controller.tabs.length,
      initialIndex: widget.initialTabIndex.clamp(0, controller.tabs.length - 1),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              Obx(
                () => FusraDetailsAppBar(
                  title: controller.competitionName.value.isNotEmpty
                      ? controller.competitionName.value
                      : controller.competitionTitle,
                ),
              ),
              Material(
                color: Colors.white,
                child: TabBar(
                  isScrollable: false,
                  labelColor: AppColors.primaryButtonColor,
                  unselectedLabelColor: AppColors.darkGray9CA3AF,
                  indicatorColor: AppColors.primaryButtonColor,
                  indicatorWeight: 2.4,
                  dividerColor: AppColors.sliderColorInboarding,
                  labelStyle: getTextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: getTextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                  overlayColor: WidgetStateProperty.all(
                    theme.colorScheme.primary.withValues(alpha: .06),
                  ),
                  tabs: controller.tabs
                      .map((tab) => Tab(text: tab))
                      .toList(growable: false),
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    const AnalyticsScreen(),
                    ProPartnerQnaInboxScreen(
                      initialThreadId: widget.initialQnaThreadId,
                    ),
                    const RegistrationsScreen(),
                    const DetailsScreen(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
