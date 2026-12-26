import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/common/widgets/fullscreen_image_view.dart';
import 'package:msollaally/core/common/widgets/fullscreen_video_view.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/core/services/user_role_service.dart';
import 'package:msollaally/core/utils/responsive.dart';

import '../../controller/gigs_controller.dart';
import '../../model/gigs_model.dart';
import '../../screen/create_gig_screen.dart';
import '../../screen/gig_details.dart';

class GigCard extends StatelessWidget {
  const GigCard({
    super.key,
    required this.gig,
    this.isMyGig = false,
  });

  final GigsModel gig;
  final bool isMyGig;

  static const List<String> _videoExtensions = [
    '.mp4',
    '.mov',
    '.avi',
    '.mkv',
    '.flv',
    '.wmv',
    '.webm',
  ];

  static const List<String> _docOnlyExtensions = [
    '.pdf',
    '.doc',
    '.docx',
    '.ppt',
    '.pptx',
    '.xls',
    '.xlsx',
  ];

  bool _isVideoUrl(String url) {
    final lower = url.toLowerCase().split('?').first;
    return _videoExtensions.any(lower.endsWith);
  }

  bool _isDocumentOnlyUrl(String url) {
    final lower = url.toLowerCase().split('?').first;
    return _docOnlyExtensions.any(lower.endsWith);
  }

  String? _firstVisualMediaUrl(List<String> docs) {
    for (final d in docs) {
      if (d.trim().isNotEmpty && !_isDocumentOnlyUrl(d)) {
        return d.trim();
      }
    }
    return null;
  }

  void _showDeleteDialog(BuildContext context, GigsController controller) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Gig'),
        content: const Text(
          'Are you sure you want to delete this gig? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              if (gig.gigId != null) {
                controller.deleteGig(gig.gigId!);
              }
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<GigsController>()
        ? Get.find<GigsController>()
        : Get.put(GigsController());

    final currentUserId = controller.currentUserId.value;
    final isStudentRole = UserRoleService.isStudent;
    final isOwner =
        isStudentRole &&
        ((currentUserId != -1 &&
                gig.author != null &&
                gig.author!.id == currentUserId) ||
            isMyGig ||
            (gig.gigId != null &&
                controller.myGigs.any((g) => g.gigId == gig.gigId)));

    final status = (gig.status ?? 'active').toLowerCase();
    final isActive = status == 'active';
    final mediaUrl = _firstVisualMediaUrl(gig.documents);
    final hasVisualMedia = mediaUrl != null;
    final isVideo = hasVisualMedia && _isVideoUrl(mediaUrl);

    return Padding(
      padding: EdgeInsets.only(bottom: 16.height),
      child: GestureDetector(
        onTap: () => Get.to(() => GigDetailScreen(gig: gig), arguments: gig),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(
              color: (isOwner && gig.needsModerationAttention)
                  ? Colors.red.shade200
                  : AppColors.gainsboroE5E5E5,
            ),
            borderRadius: BorderRadius.circular(18.radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Flush 16:9 Cover Image (zero inner padding or awkward white space)
              if (hasVisualMedia)
                GestureDetector(
                  onTap: () {
                    if (isVideo) {
                      Get.to(() => FullscreenVideoView(videoUrl: mediaUrl));
                    } else {
                      Get.to(
                        () => FullscreenImageView(
                          imageUrl: mediaUrl,
                          isNetworkImage: true,
                        ),
                      );
                    }
                  },
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          mediaUrl,
                          fit: BoxFit.cover,
                          width: double.infinity,
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.grey.shade100,
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.image_not_supported_outlined,
                              color: Colors.grey.shade400,
                              size: 32,
                            ),
                          ),
                        ),
                        if (isVideo)
                          Center(
                            child: Container(
                              height: 48.height,
                              width: 48.height,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 32.fontSize,
                              ),
                            ),
                          )
                        else
                          Positioned(
                            top: 10.height,
                            right: 10.width,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8.width,
                                vertical: 4.height,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(8.radius),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.zoom_out_map_rounded,
                                    color: Colors.white,
                                    size: 13.fontSize,
                                  ),
                                  SizedBox(width: 4.width),
                                  Text(
                                    'Zoom',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5.fontSize,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

              // Card Content Body
              Padding(
                padding: EdgeInsets.all(16.width),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // TCRA / EPOCA Moderation Banner on My Gigs
                    if (isOwner && gig.needsModerationAttention) ...[
                      _GigModerationBanner(gig: gig),
                      SizedBox(height: 12.height),
                    ],

                    // Header: Title & Status Badge
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            gig.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: appTextStyleHeading1(
                              fontSize: 17.5.fontSize,
                              fontWeight: FontWeight.w600,
                              color: AppColors.black1F1F1F,
                            ),
                          ),
                        ),
                        SizedBox(width: 8.width),
                        _buildStatusBadge(isOwner, isActive),
                      ],
                    ),

                    // Sender Avatar, Name & University (Tappable -> Student Profile)
                    if (gig.author != null) ...[
                      SizedBox(height: 8.height),
                      InkWell(
                        onTap: () => controller.openAuthorProfile(gig.author),
                        borderRadius: BorderRadius.circular(8.radius),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 2.height),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircleAvatar(
                                radius: 11.radius,
                                backgroundColor: Colors.blue.shade100,
                                backgroundImage:
                                    (gig.author!.profilePicture != null &&
                                        gig.author!.profilePicture!.startsWith(
                                          'http',
                                        ))
                                    ? NetworkImage(gig.author!.profilePicture!)
                                    : null,
                                child:
                                    (gig.author!.profilePicture == null ||
                                        !gig.author!.profilePicture!.startsWith(
                                          'http',
                                        ))
                                    ? Text(
                                        gig.author!.displayName[0]
                                            .toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 10.fontSize,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue.shade700,
                                        ),
                                      )
                                    : null,
                              ),
                              SizedBox(width: 6.width),
                              Flexible(
                                child: Text(
                                  gig.author!.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5.fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey.shade800,
                                  ),
                                ),
                              ),
                              if (gig.author!.university != null &&
                                  gig.author!.university!.name.isNotEmpty) ...[
                                SizedBox(width: 6.width),
                                Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 6.width,
                                    vertical: 2.height,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.indigo.shade50,
                                    borderRadius: BorderRadius.circular(
                                      6.radius,
                                    ),
                                  ),
                                  child: Text(
                                    gig.author!.university!.name,
                                    style: TextStyle(
                                      fontSize: 10.5.fontSize,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.indigo.shade700,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],

                    SizedBox(height: 6.height),
                    // Description
                    Text(
                      gig.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: appTextStyleHeading2(
                        fontSize: 13.5.fontSize,
                        color: AppColors.gray757575,
                      ),
                    ),

                    if (!hasVisualMedia && gig.documents.isNotEmpty) ...[
                      SizedBox(height: 10.height),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 10.width,
                          vertical: 6.height,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(8.radius),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.attach_file_rounded,
                              size: 14.fontSize,
                              color: Colors.blue.shade700,
                            ),
                            SizedBox(width: 4.width),
                            Text(
                              '${gig.documents.length} attached document(s)',
                              style: TextStyle(
                                fontSize: 11.5.fontSize,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    SizedBox(height: 12.height),
                    Divider(
                      color: AppColors.whiteSmokeEEEEEE,
                      height: 1.height,
                    ),
                    SizedBox(height: 10.height),

                    // Footer Row 1: Price Pill & Location
                    Wrap(
                      spacing: 8.width,
                      runSpacing: 6.height,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.width,
                            vertical: 5.height,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.honeydewEDF7ED,
                            borderRadius: BorderRadius.circular(50.radius),
                          ),
                          child: Text(
                            '${gig.currency} ${gig.price} / ${gig.pricingType == "hourly" ? "hr" : gig.pricingType}',
                            style: appTextStyleHeading2(
                              fontSize: 13.fontSize,
                              color: AppColors.mediumSeaGreen4CAF50,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (gig.locationType.isNotEmpty)
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.width,
                              vertical: 5.height,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8.radius),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.place_outlined,
                                  size: 13.fontSize,
                                  color: Colors.grey.shade700,
                                ),
                                SizedBox(width: 3.width),
                                Text(
                                  gig.locationType[0].toUpperCase() +
                                      gig.locationType.substring(1),
                                  style: TextStyle(
                                    fontSize: 11.fontSize,
                                    color: Colors.grey.shade700,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 12.height),

                    // Footer Row 2: Action Buttons
                    if (isOwner) ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  vertical: 8.height,
                                ),
                                side: BorderSide(
                                  color: isActive
                                      ? Colors.orange.shade400
                                      : Colors.green.shade400,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8.radius),
                                ),
                              ),
                              icon: Icon(
                                isActive
                                    ? Icons.pause_circle_outline
                                    : Icons.play_circle_outline,
                                size: 16.fontSize,
                                color: isActive
                                    ? Colors.orange.shade700
                                    : Colors.green.shade700,
                              ),
                              label: Text(
                                isActive ? 'Pause' : 'Activate',
                                style: TextStyle(
                                  fontSize: 12.fontSize,
                                  fontWeight: FontWeight.w600,
                                  color: isActive
                                      ? Colors.orange.shade700
                                      : Colors.green.shade700,
                                ),
                              ),
                              onPressed: () {
                                if (gig.gigId != null) {
                                  controller.toggleGigStatus(
                                    gig.gigId!,
                                    isActive ? 'paused' : 'active',
                                  );
                                }
                              },
                            ),
                          ),
                          SizedBox(width: 8.width),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(
                                  vertical: 8.height,
                                ),
                                side: BorderSide(color: Colors.blue.shade300),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8.radius),
                                ),
                              ),
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 16.fontSize,
                                color: Colors.blue,
                              ),
                              label: Text(
                                'Edit',
                                style: TextStyle(
                                  fontSize: 12.fontSize,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.blue,
                                ),
                              ),
                              onPressed: () {
                                controller.populateFormForEdit(gig);
                                Get.to(() => const CreateGigScreen());
                              },
                            ),
                          ),
                          SizedBox(width: 8.width),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            tooltip: 'Delete Gig',
                            onPressed: () =>
                                _showDeleteDialog(context, controller),
                          ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          OutlinedButton(
                            onPressed: () => Get.to(
                              () => GigDetailScreen(gig: gig),
                              arguments: gig,
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: AppColors.gainsboroE0E0E0,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.radius),
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: 16.width,
                                vertical: 8.height,
                              ),
                            ),
                            child: Text(
                              'View Details',
                              style: appTextStyleHeading2(
                                fontSize: 13.fontSize,
                                color: AppColors.primaryButtonColor,
                              ),
                            ),
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryButtonColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.radius),
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: 16.width,
                                vertical: 8.height,
                              ),
                            ),
                            icon: Icon(
                              Icons.chat_bubble_outline,
                              size: 15.fontSize,
                            ),
                            label: Text(
                              'Contact Me',
                              style: TextStyle(
                                fontSize: 13.fontSize,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            onPressed: () =>
                                controller.startOrOpenGigChat(gig),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(bool isOwner, bool isActive) {
    if (isOwner && gig.needsModerationAttention) {
      final isRejected =
          gig.normalizedModerationStatus == 'REJECTED' ||
          gig.normalizedModerationStatus == 'FLAGGED';
      final fg = isRejected ? Colors.red.shade700 : Colors.orange.shade800;
      final bg = isRejected ? Colors.red.shade50 : Colors.orange.shade50;
      final shortLabel = gig.normalizedModerationStatus == 'REJECTED'
          ? 'Rejected'
          : 'TCRA Review';
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 8.width, vertical: 3.height),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(8.radius),
          border: Border.all(color: fg.withValues(alpha: 0.35)),
        ),
        child: Text(
          shortLabel,
          style: TextStyle(
            fontSize: 11.fontSize,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.width, vertical: 3.height),
      decoration: BoxDecoration(
        color: isActive ? Colors.green.shade50 : Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8.radius),
        border: Border.all(
          color: isActive ? Colors.green.shade300 : Colors.orange.shade300,
        ),
      ),
      child: Text(
        isActive ? 'Active' : 'Paused',
        style: TextStyle(
          fontSize: 11.fontSize,
          fontWeight: FontWeight.w600,
          color: isActive ? Colors.green.shade700 : Colors.orange.shade800,
        ),
      ),
    );
  }
}

class _GigModerationBanner extends StatelessWidget {
  final GigsModel gig;
  const _GigModerationBanner({required this.gig});

  @override
  Widget build(BuildContext context) {
    final isRejected =
        gig.normalizedModerationStatus == 'REJECTED' ||
        gig.normalizedModerationStatus == 'FLAGGED';
    final color = isRejected ? Colors.red.shade700 : Colors.orange.shade800;
    final bgColor = isRejected ? Colors.red.shade50 : Colors.orange.shade50;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 10.width, vertical: 8.height),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10.radius),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(Icons.shield_outlined, size: 16.fontSize, color: color),
          ),
          SizedBox(width: 8.width),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  gig.moderationBadgeLabel,
                  style: TextStyle(
                    fontSize: 12.fontSize,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                if (gig.moderationReason != null &&
                    gig.moderationReason!.isNotEmpty) ...[
                  SizedBox(height: 2.height),
                  Text(
                    '${gig.moderationReason!} — Edit this gig to resolve.',
                    style: TextStyle(
                      fontSize: 11.5.fontSize,
                      color: color.withValues(alpha: 0.9),
                      height: 1.3,
                    ),
                  ),
                ],
                if (gig.moderationCategories.isNotEmpty) ...[
                  SizedBox(height: 4.height),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: gig.moderationCategories
                        .map(
                          (cat) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              cat,
                              style: TextStyle(
                                fontSize: 10.fontSize,
                                fontWeight: FontWeight.w600,
                                color: color,
                              ),
                            ),
                          ),
                        )
                        .toList(),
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
