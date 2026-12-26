import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'controller/dialogbox_controller.dart';
import 'fursa_content_social_bar.dart';

class DigitalBrochureDialog extends StatefulWidget {
  final int? competitionId;
  final String? competitionName;
  final String? brochureUrl;

  const DigitalBrochureDialog({
    super.key,
    this.competitionId,
    this.competitionName,
    this.brochureUrl,
  });

  @override
  State<DigitalBrochureDialog> createState() => _DigitalBrochureDialogState();
}

class _DigitalBrochureDialogState extends State<DigitalBrochureDialog> {
  late PdfViewerController _pdfViewerController;
  int _pageCount = 1;
  int _currentPage = 1;
  bool _isPdfLoaded = false;

  @override
  void initState() {
    super.initState();
    _pdfViewerController = PdfViewerController();
    Get.find<DialogboxController>().startBrochureTimer();
  }

  @override
  void dispose() {
    _pdfViewerController.dispose();
    if (Get.isRegistered<DialogboxController>()) {
      Get.find<DialogboxController>().cancelBrochureTimer();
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
    final url = widget.brochureUrl ?? controller.partnerInfoFileLink.value;
    final isZeroPts =
        campusCtrl?.activeStudentState.value?.isPostQualificationNonQualifier ==
        true;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.84,
        constraints: const BoxConstraints(maxWidth: 450),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade300, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context, controller, isZeroPts),
            const SizedBox(height: 12),
            _buildReadingProgress(controller),
            const SizedBox(height: 10),
            Expanded(child: _buildMainContent(url)),
            const SizedBox(height: 10),
            if (compId > 0) ...[
              FursaContentSocialBar(
                competitionId: compId,
                competitionTitle: compTitle,
                targetType: 'BROCHURE',
                mediaUrl: url,
              ),
              const SizedBox(height: 8),
            ],
            _buildTimerFooter(controller),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    DialogboxController controller,
    bool isZeroPts,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Digital Brochure',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 3),
              Text(
                isZeroPts
                    ? 'Post-Qualification Study Mode (0 points)'
                    : 'Read the brochure to earn ${controller.brochurePoints.value} points',
                style: const TextStyle(color: Colors.grey, fontSize: 12.5),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close, color: Colors.grey),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
        ),
      ],
    );
  }

  Widget _buildReadingProgress(DialogboxController controller) {
    double progress = _pageCount > 1 ? (_currentPage / _pageCount) : 0.0;
    if (_isPdfLoaded && _pageCount == 1) progress = 1.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Reading Progress',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            if (_isPdfLoaded)
              Text(
                'Page $_currentPage of $_pageCount',
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.grey.shade300,
            color: AppColors.blueViolet9333EA,
            minHeight: 7,
          ),
        ),
      ],
    );
  }

  Widget _buildMainContent(String url) {
    if (url.isEmpty) {
      return const Center(child: Text('No brochure available.'));
    }
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.todaysQuickPicContainerBGColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: SfPdfViewer.network(
          url,
          controller: _pdfViewerController,
          onDocumentLoaded: (PdfDocumentLoadedDetails details) {
            if (mounted) {
              setState(() {
                _isPdfLoaded = true;
                _pageCount = details.document.pages.count;
              });
            }
          },
          onPageChanged: (PdfPageChangedDetails details) {
            if (mounted) {
              setState(() {
                _currentPage = details.newPageNumber;
              });
            }
          },
        ),
      ),
    );
  }

  Widget _buildTimerFooter(DialogboxController controller) {
    return Obx(() {
      final remaining = controller.brochureSecondsLeft.value;
      final String timeStr = controller.formatTime(remaining);
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.ghostWhiteFAF5FF,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              remaining == 0 ? Icons.check_circle : Icons.timer_outlined,
              size: 18,
              color: remaining == 0
                  ? AppColors.seaGreen16A34A
                  : Colors.deepOrange,
            ),
            const SizedBox(width: 6),
            Text(
              remaining == 0
                  ? 'Brochure reading recorded ✓'
                  : 'Keep reading... $timeStr remaining',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      );
    });
  }
}
