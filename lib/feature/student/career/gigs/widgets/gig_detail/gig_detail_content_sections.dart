import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/widgets/course_document_viewer.dart';
import 'package:msollaally/core/common/widgets/fullscreen_image_view.dart';
import 'package:msollaally/core/common/widgets/fullscreen_video_view.dart';
import 'package:msollaally/core/utils/responsive.dart';
import 'package:msollaally/feature/student/academics/qBank/screen/qbank_pdf_viewer.dart';
import 'package:shimmer/shimmer.dart';

import '../../model/gigs_model.dart';

class GigDetailContentSections extends StatelessWidget {
  const GigDetailContentSections({super.key, required this.gig});

  final GigsModel gig;

  static const List<String> _videoExts = [
    '.mp4',
    '.mov',
    '.avi',
    '.mkv',
    '.flv',
    '.wmv',
    '.webm',
  ];

  bool _isVideo(String url) {
    final lower = url.toLowerCase().split('?').first;
    return _videoExts.any(lower.endsWith);
  }

  String _extOf(String url) {
    final clean = url.toLowerCase().split('?').first;
    final dot = clean.lastIndexOf('.');
    if (dot == -1 || dot == clean.length - 1) return '';
    return clean.substring(dot + 1);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 20.height),
        Text(
          'Description',
          style: TextStyle(fontSize: 15.fontSize, fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 8.height),
        Text(
          gig.description,
          style: TextStyle(
            fontSize: 14.fontSize,
            color: Colors.black87,
            height: 1.5,
          ),
        ),
        if (gig.tags.isNotEmpty) ...[
          SizedBox(height: 20.height),
          Text(
            'Skills / Tags',
            style: TextStyle(
              fontSize: 15.fontSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 10.height),
          Wrap(
            spacing: 8.width,
            runSpacing: 6.height,
            children: gig.tags
                .map(
                  (tag) => Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 12.width,
                      vertical: 6.height,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.indigo.shade50,
                      borderRadius: BorderRadius.circular(20.radius),
                    ),
                    child: Text(
                      tag,
                      style: TextStyle(
                        fontSize: 12.fontSize,
                        color: Colors.indigo.shade700,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        if (gig.documents.isNotEmpty) ...[
          SizedBox(height: 20.height),
          Text(
            'Attached Media / Documents',
            style: TextStyle(
              fontSize: 15.fontSize,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 10.height),
          ...gig.documents.asMap().entries.map((entry) {
            final docUrl = entry.value;
            final ext = _extOf(docUrl);
            final isPdf = ext == 'pdf';
            final isOfficeDoc =
                ext == 'doc' ||
                ext == 'docx' ||
                ext == 'ppt' ||
                ext == 'pptx' ||
                ext == 'xls' ||
                ext == 'xlsx';
            final isVideo = _isVideo(docUrl);

            Widget documentTile() {
              final title = 'Document ${entry.key + 1}';
              return InkWell(
                onTap: () {
                  if (isPdf) {
                    Get.to(() => QbankPdfViewer(url: docUrl, title: title));
                  } else {
                    Get.to(
                      () => CourseDocumentViewer(
                        url: docUrl,
                        title: title,
                        fileType: ext.isNotEmpty ? ext : 'doc',
                      ),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(8.radius),
                child: Container(
                  margin: EdgeInsets.only(bottom: 8.height),
                  padding: EdgeInsets.symmetric(
                    horizontal: 12.width,
                    vertical: 11.height,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8.radius),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isPdf
                            ? Icons.picture_as_pdf_outlined
                            : Icons.insert_drive_file_outlined,
                        size: 18.fontSize,
                        color: Colors.blue,
                      ),
                      SizedBox(width: 10.width),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.fontSize,
                            fontWeight: FontWeight.w600,
                            color: Colors.blue.shade700,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 16.fontSize,
                        color: Colors.blue.shade700,
                      ),
                    ],
                  ),
                ),
              );
            }

            if (isPdf || isOfficeDoc) {
              return documentTile();
            }

            // Full-Screen Zoomable Lightbox / Video Preview on Tap
            return GestureDetector(
              onTap: () {
                if (isVideo) {
                  Get.to(() => FullscreenVideoView(videoUrl: docUrl));
                } else {
                  Get.to(
                    () => FullscreenImageView(
                      imageUrl: docUrl,
                      isNetworkImage: true,
                    ),
                  );
                }
              },
              child: Container(
                margin: EdgeInsets.only(bottom: 12.height),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12.radius),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.network(
                          docUrl,
                          fit: BoxFit.cover,
                          loadingBuilder: (context, child, loadingProgress) {
                            if (loadingProgress == null) return child;
                            return Shimmer.fromColors(
                              baseColor: Colors.grey.shade300,
                              highlightColor: Colors.grey.shade100,
                              child: Container(color: Colors.white),
                            );
                          },
                          errorBuilder: (context, error, stackTrace) =>
                              documentTile(),
                        ),
                        Positioned(
                          bottom: 8.height,
                          right: 8.width,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.width,
                              vertical: 4.height,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(8.radius),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isVideo
                                      ? Icons.play_circle_outline
                                      : Icons.zoom_in_rounded,
                                  color: Colors.white,
                                  size: 15.fontSize,
                                ),
                                SizedBox(width: 4.width),
                                Text(
                                  isVideo ? 'Play video' : 'Tap to zoom',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 11.fontSize,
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
              ),
            );
          }),
        ],
      ],
    );
  }
}
