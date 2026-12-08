import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/widgets/course_document_viewer.dart';
import 'package:msollaally/core/common/widgets/fullscreen_image_view.dart';
import 'package:msollaally/core/common/widgets/fullscreen_video_view.dart';
import 'package:msollaally/feature/student/academics/qBank/screen/qbank_pdf_viewer.dart';

String normalizeCourseFileUrl(String url) {
  var trimmed = url.trim();
  if (trimmed.isEmpty) return trimmed;
  final match = RegExp(
    r'^https://([^/]+\.[^/]+)\.s3\.([a-z0-9-]+)\.amazonaws\.com/(.*)$',
  ).firstMatch(trimmed);
  if (match != null) {
    trimmed =
        'https://s3.${match.group(2)}.amazonaws.com/${match.group(1)}/${match.group(3)}';
  }
  return trimmed.replaceAll(' ', '%20');
}

String _inferExtension(String source) {
  if (source.isEmpty) return '';
  final withoutQuery = source.split('?').first.split('#').first;
  final lastSegment = withoutQuery.split('/').last;
  if (!lastSegment.contains('.')) return '';
  return lastSegment.split('.').last.toLowerCase().trim();
}

/// Centralized utility to view course/module files in-app (PDF, DOC, DOCX,
/// PPT, PPTX, XLS, XLSX, CSV, TXT, images, videos, etc.).
void openCourseFile(
  BuildContext context, {
  required String url,
  required String name,
  required String type,
}) {
  final resolvedUrl = normalizeCourseFileUrl(url);
  if (resolvedUrl.isEmpty) {
    Get.snackbar(
      'Unavailable',
      'File URL is not available.',
      snackPosition: SnackPosition.BOTTOM,
    );
    return;
  }

  final normalizedType = type.toLowerCase().trim();
  final nameExt = _inferExtension(name);
  final urlExt = _inferExtension(resolvedUrl);
  final effectiveExt = nameExt.isNotEmpty
      ? nameExt
      : (urlExt.isNotEmpty ? urlExt : normalizedType);

  final isPdf =
      normalizedType == 'pdf' ||
      normalizedType.contains('pdf') ||
      nameExt == 'pdf' ||
      urlExt == 'pdf';

  const imageExts = {'png', 'jpg', 'jpeg', 'webp', 'gif'};
  final isImage =
      normalizedType == 'img' ||
      normalizedType == 'image' ||
      imageExts.contains(normalizedType) ||
      imageExts.contains(nameExt) ||
      imageExts.contains(urlExt);

  const videoExts = {'mp4', 'mov', 'avi', 'mkv', 'webm'};
  final isVideo =
      normalizedType == 'video' ||
      videoExts.contains(normalizedType) ||
      videoExts.contains(nameExt) ||
      videoExts.contains(urlExt);

  final displayTitle = name.trim().isNotEmpty ? name.trim() : 'Document';

  if (isPdf) {
    Get.to(() => QbankPdfViewer(url: resolvedUrl, title: displayTitle));
  } else if (isImage) {
    Get.to(
      () => FullscreenImageView(imageUrl: resolvedUrl, isNetworkImage: true),
    );
  } else if (isVideo) {
    Get.to(() => FullscreenVideoView(videoUrl: resolvedUrl));
  } else {
    // Open doc, docx, ppt, pptx, xls, xlsx, csv, txt, and other documents in-app
    Get.to(
      () => CourseDocumentViewer(
        url: resolvedUrl,
        title: displayTitle,
        fileType: effectiveExt,
      ),
    );
  }
}
