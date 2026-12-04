import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/widgets/fullscreen_image_view.dart';
import 'package:msollaally/core/utils/device/device_utility.dart';
import 'package:msollaally/feature/student/academics/qBank/screen/qbank_pdf_viewer.dart';

String normalizeCourseFileUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return trimmed;
  final match = RegExp(
    r'^https://([^/]+\.[^/]+)\.s3\.([a-z0-9-]+)\.amazonaws\.com/(.*)$',
  ).firstMatch(trimmed);
  if (match != null) {
    return 'https://s3.${match.group(2)}.amazonaws.com/${match.group(1)}/${match.group(3)}';
  }
  return trimmed;
}

String _inferExtension(String source) {
  if (source.isEmpty) return '';
  final withoutQuery = source.split('?').first.split('#').first;
  final lastSegment = withoutQuery.split('/').last;
  if (!lastSegment.contains('.')) return '';
  return lastSegment.split('.').last.toLowerCase().trim();
}

/// Centralized utility to view files based on extension/type.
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

  final isPdf =
      normalizedType == 'pdf' ||
      normalizedType.contains('pdf') ||
      nameExt == 'pdf' ||
      urlExt == 'pdf';

  final isImage =
      normalizedType == 'img' ||
      normalizedType == 'image' ||
      normalizedType == 'png' ||
      normalizedType == 'jpg' ||
      normalizedType == 'jpeg' ||
      normalizedType == 'webp' ||
      const {'png', 'jpg', 'jpeg', 'webp'}.contains(nameExt) ||
      const {'png', 'jpg', 'jpeg', 'webp'}.contains(urlExt);

  final displayTitle = name.trim().isNotEmpty ? name.trim() : 'Document';

  if (isPdf) {
    // Open inside the app using syncfusion_flutter_pdfviewer
    Get.to(() => QbankPdfViewer(url: resolvedUrl, title: displayTitle));
  } else if (isImage) {
    // Open inside the app using FullscreenImageView with zoom capabilities
    Get.to(
      () => FullscreenImageView(imageUrl: resolvedUrl, isNetworkImage: true),
    );
  } else {
    // docx, doc, ppt, pptx, xlsx, etc. open via default system app / browser
    AppDeviceUtility.launchUrl(resolvedUrl);
  }
}
