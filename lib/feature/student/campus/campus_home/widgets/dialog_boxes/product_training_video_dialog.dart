import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:video_player/video_player.dart';
import 'controller/dialogbox_controller.dart';
import 'fursa_content_social_bar.dart';

class ProductTrainingVideoDialog extends StatefulWidget {
  final int? competitionId;
  final String? competitionName;
  final String? videoUrl;

  const ProductTrainingVideoDialog({
    super.key,
    this.competitionId,
    this.competitionName,
    this.videoUrl,
  });

  @override
  State<ProductTrainingVideoDialog> createState() =>
      _ProductTrainingVideoDialogState();
}

class _ProductTrainingVideoDialogState
    extends State<ProductTrainingVideoDialog> {
  VideoPlayerController? _videoPlayerController;
  bool _isVideoInitialized = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    final controller = Get.find<DialogboxController>();
    final url = widget.videoUrl ?? controller.promoVideoLink.value;

    if (url.isNotEmpty) {
      _videoPlayerController = VideoPlayerController.networkUrl(Uri.parse(url))
        ..initialize()
            .then((_) {
              if (mounted) {
                setState(() {
                  _isVideoInitialized = true;
                });
                _videoPlayerController?.play();
                controller.startVideoTimer();
              }
            })
            .catchError((_) {
              if (mounted) {
                setState(() => _hasError = true);
              }
            });
    }
  }

  @override
  void dispose() {
    _videoPlayerController?.dispose();
    if (Get.isRegistered<DialogboxController>()) {
      Get.find<DialogboxController>().cancelVideoTimer();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<DialogboxController>();
    final campusCtrl = Get.isRegistered<StudentCampusController>()
        ? Get.find<StudentCampusController>()
        : null;
    final compId =
        widget.competitionId ?? campusCtrl?.activeCompetition?.id ?? 0;
    final compTitle =
        widget.competitionName ??
        campusCtrl?.activeCompetition?.competitionName ??
        'Fursa Zone';
    final url = widget.videoUrl ?? controller.promoVideoLink.value;
    final isZeroPts =
        campusCtrl?.activeStudentState.value?.isPostQualificationNonQualifier ==
        true;

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
        constraints: const BoxConstraints(maxWidth: 420),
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
                          'Product Training Video',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: AppColors.black1D1D1D,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isZeroPts
                              ? 'Post-Qualification Study Mode (0 points)'
                              : 'Watch the complete video to earn ${controller.videoPoints.value} points',
                          style: const TextStyle(
                            fontSize: 12.5,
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
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AspectRatio(
                  aspectRatio:
                      _isVideoInitialized && _videoPlayerController != null
                      ? _videoPlayerController!.value.aspectRatio
                      : 16 / 9,
                  child: _hasError || url.isEmpty
                      ? Container(
                          color: Colors.grey.shade200,
                          alignment: Alignment.center,
                          child: const Text(
                            'Video unavailable',
                            style: TextStyle(color: Colors.black54),
                          ),
                        )
                      : _isVideoInitialized && _videoPlayerController != null
                      ? GestureDetector(
                          onTap: () {
                            final vp = _videoPlayerController!;
                            setState(() {
                              vp.value.isPlaying ? vp.pause() : vp.play();
                            });
                          },
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              VideoPlayer(_videoPlayerController!),
                              if (!_videoPlayerController!.value.isPlaying)
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                ),
                            ],
                          ),
                        )
                      : const Center(child: CircularProgressIndicator()),
                ),
              ),
              const SizedBox(height: 12),
              if (compId > 0) ...[
                FursaContentSocialBar(
                  competitionId: compId,
                  competitionTitle: compTitle,
                  targetType: 'VIDEO',
                  mediaUrl: url,
                ),
                const SizedBox(height: 12),
              ],
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.tagBackgroundColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Obx(
                      () => Icon(
                        controller.videoSecondsRemaining.value == 0
                            ? Icons.check_circle
                            : Icons.timer_outlined,
                        size: 18,
                        color: controller.videoSecondsRemaining.value == 0
                            ? AppColors.seaGreen16A34A
                            : AppColors.redFF0000,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Obx(
                        () => Text(
                          controller.videoSecondsRemaining.value == 0
                              ? 'Video activity recorded ✓'
                              : 'Keep watching... ${controller.formatTime(controller.videoSecondsRemaining.value)} remaining',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.black1D1D1D,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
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
