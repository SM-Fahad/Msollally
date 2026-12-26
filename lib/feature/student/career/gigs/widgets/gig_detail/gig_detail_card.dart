import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/widgets/custom_button.dart';
import 'package:msollaally/core/services/user_role_service.dart';
import 'package:msollaally/core/utils/responsive.dart';

import '../../controller/gigs_controller.dart';
import '../../model/gigs_model.dart';
import 'gig_detail_content_sections.dart';
import 'gig_detail_header.dart';
import 'gig_detail_meta_sections.dart';

class GigDetailCard extends StatelessWidget {
  const GigDetailCard({super.key, required this.gig});

  final GigsModel gig;

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<GigsController>()
        ? Get.find<GigsController>()
        : Get.put(GigsController());

    return FutureBuilder<int>(
      future: controller.getCurrentUserId(),
      builder: (context, snapshot) {
        final currentUserId =
            (snapshot.hasData && snapshot.data != null && snapshot.data! > 0)
            ? snapshot.data!
            : controller.currentUserId.value;
        final isOwner =
            UserRoleService.isStudent &&
            ((currentUserId > 0 &&
                    gig.author != null &&
                    gig.author!.id == currentUserId) ||
                (gig.gigId != null &&
                    controller.myGigs.any((g) => g.gigId == gig.gigId)));

        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(18.width),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(14.radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(8),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isOwner && gig.needsModerationAttention) ...[
                _DetailModerationAlert(gig: gig),
                SizedBox(height: 14.height),
              ],
              GigDetailHeader(gig: gig),
              SizedBox(height: 14.height),
              Divider(color: Colors.grey.shade200),
              SizedBox(height: 14.height),
              GigDetailMetaSections(gig: gig),
              GigDetailContentSections(gig: gig),
              if (!isOwner) ...[
                SizedBox(height: 28.height),
                SizedBox(
                  width: double.infinity,
                  child: CustomButton(
                    text: 'Contact Me',
                    onPressed: () => controller.startOrOpenGigChat(gig),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _DetailModerationAlert extends StatelessWidget {
  final GigsModel gig;
  const _DetailModerationAlert({required this.gig});

  @override
  Widget build(BuildContext context) {
    final isRejected =
        gig.normalizedModerationStatus == 'REJECTED' ||
        gig.normalizedModerationStatus == 'FLAGGED';
    final color = isRejected ? Colors.red.shade700 : Colors.orange.shade800;
    final bgColor = isRejected ? Colors.red.shade50 : Colors.orange.shade50;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(12.width),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10.radius),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: color, size: 18.fontSize),
          SizedBox(width: 8.width),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gig.moderationBadgeLabel,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.fontSize,
                    color: color,
                  ),
                ),
                if (gig.moderationReason != null &&
                    gig.moderationReason!.isNotEmpty) ...[
                  SizedBox(height: 4.height),
                  Text(
                    gig.moderationReason!,
                    style: TextStyle(
                      fontSize: 12.fontSize,
                      color: color,
                      height: 1.35,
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
}
