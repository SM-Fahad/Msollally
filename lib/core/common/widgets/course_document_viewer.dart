import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

enum _DocViewerEngine { office, google }

/// In-app viewer for Office documents (DOC, DOCX, PPT, PPTX, XLS, XLSX),
/// spreadsheets/CSV, plain text files (TXT), and other web-previewable files.
class CourseDocumentViewer extends StatefulWidget {
  final String url;
  final String title;
  final String fileType;

  const CourseDocumentViewer({
    super.key,
    required this.url,
    required this.title,
    required this.fileType,
  });

  @override
  State<CourseDocumentViewer> createState() => _CourseDocumentViewerState();
}

class _CourseDocumentViewerState extends State<CourseDocumentViewer> {
  WebViewController? _webController;
  late _DocViewerEngine _engine;

  bool _isLoading = true;
  bool _hasError = false;
  String _errorMessage = '';
  int _progress = 0;
  int _gviewRetryCount = 0;

  // Text / CSV native viewer state
  String? _textContent;
  List<List<String>> _csvRows = const [];
  bool _showRawCsv = false;

  String get _resolvedUrl {
    var trimmed = widget.url.trim();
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

  String get _extension {
    for (final candidate in [widget.title, _resolvedUrl]) {
      final clean = candidate.split('?').first.split('#').first;
      final last = clean.split('/').last;
      if (last.contains('.')) {
        return last.split('.').last.toLowerCase().trim();
      }
    }
    return widget.fileType.toLowerCase().trim();
  }

  bool get _isCsv =>
      _extension == 'csv' || widget.fileType.toLowerCase().trim() == 'csv';

  bool get _isPlainText {
    if (_isCsv) return false;
    const textExts = {'txt', 'md', 'log', 'json', 'xml'};
    return textExts.contains(_extension) ||
        widget.fileType.toLowerCase().trim() == 'txt';
  }

  bool get _isOfficeSupported {
    const officeExts = {
      'doc',
      'docx',
      'dot',
      'dotx',
      'ppt',
      'pptx',
      'pps',
      'ppsx',
      'xls',
      'xlsx',
      'xlsb',
      'odt',
      'odp',
      'ods',
    };
    if (officeExts.contains(_extension)) return true;
    final normalized = widget.fileType.toLowerCase().trim();
    return const {
      'doc',
      'docx',
      'ppt',
      'pptx',
      'xls',
      'xlsx',
    }.contains(normalized);
  }

  @override
  void initState() {
    super.initState();
    _engine = _isOfficeSupported
        ? _DocViewerEngine.office
        : _DocViewerEngine.google;

    if (_resolvedUrl.isEmpty) {
      _isLoading = false;
      return;
    }

    if (_isPlainText || _isCsv) {
      _loadTextOrCsvDocument();
    } else {
      _initWebView();
    }
  }

  String _buildViewerUrl(_DocViewerEngine engine) {
    final encodedSrc = Uri.encodeComponent(_resolvedUrl);
    switch (engine) {
      case _DocViewerEngine.office:
        return 'https://view.officeapps.live.com/op/embed.aspx?src=$encodedSrc';
      case _DocViewerEngine.google:
        return 'https://docs.google.com/gview?embedded=true&url=$encodedSrc';
    }
  }

  void _initWebView() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int progress) {
            if (!mounted) return;
            setState(() {
              _progress = progress;
            });
          },
          onPageStarted: (_) {
            if (!mounted) return;
            setState(() {
              _isLoading = true;
              _hasError = false;
            });
          },
          onPageFinished: (_) async {
            if (!mounted) return;
            // Google Docs gview occasionally returns an empty 204 body on first attempt.
            if (_engine == _DocViewerEngine.google && _gviewRetryCount < 2) {
              try {
                final result = await _webController
                    ?.runJavaScriptReturningResult(
                      'document.body && document.body.children.length > 0 ? 1 : 0',
                    );
                if (result.toString() == '0') {
                  _gviewRetryCount++;
                  await _webController?.loadRequest(
                    Uri.parse(_buildViewerUrl(_engine)),
                  );
                  return;
                }
              } catch (_) {}
            }
            if (!mounted) return;
            setState(() {
              _isLoading = false;
            });
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame == false) return;
            if (!mounted) return;
            setState(() {
              _isLoading = false;
              _hasError = true;
              _errorMessage = error.description.isNotEmpty
                  ? error.description
                  : 'Unable to load document preview.';
            });
          },
        ),
      );

    _webController = controller;
    controller.loadRequest(Uri.parse(_buildViewerUrl(_engine)));
  }

  Future<void> _loadTextOrCsvDocument() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
      _errorMessage = '';
    });

    try {
      final response = await http.get(Uri.parse(_resolvedUrl));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Server returned status ${response.statusCode}.');
      }

      final decoded = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (!mounted) return;
      setState(() {
        _textContent = decoded;
        if (_isCsv) {
          _csvRows = _parseCsv(decoded);
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
        _errorMessage = 'Could not load file content.';
      });
    }
  }

  List<List<String>> _parseCsv(String content) {
    final rows = <List<String>>[];
    final currentRow = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < content.length; i++) {
      final char = content[i];
      if (inQuotes) {
        if (char == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            buffer.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          buffer.write(char);
        }
      } else {
        if (char == '"') {
          inQuotes = true;
        } else if (char == ',') {
          currentRow.add(buffer.toString());
          buffer.clear();
        } else if (char == '\n' || char == '\r') {
          if (char == '\r' && i + 1 < content.length && content[i + 1] == '\n') {
            i++;
          }
          currentRow.add(buffer.toString());
          buffer.clear();
          if (currentRow.any((cell) => cell.trim().isNotEmpty)) {
            rows.add(List<String>.from(currentRow));
          }
          currentRow.clear();
        } else {
          buffer.write(char);
        }
      }
    }

    if (buffer.isNotEmpty || currentRow.isNotEmpty) {
      currentRow.add(buffer.toString());
      if (currentRow.any((cell) => cell.trim().isNotEmpty)) {
        rows.add(List<String>.from(currentRow));
      }
    }

    return rows;
  }

  void _reload() {
    if (_resolvedUrl.isEmpty) return;
    if (_isPlainText || _isCsv) {
      _loadTextOrCsvDocument();
      return;
    }
    _gviewRetryCount = 0;
    setState(() {
      _isLoading = true;
      _hasError = false;
      _progress = 0;
    });
    _webController?.loadRequest(Uri.parse(_buildViewerUrl(_engine)));
  }

  void _switchEngine(_DocViewerEngine engine) {
    if (_engine == engine && !_hasError) return;
    setState(() {
      _engine = engine;
      _gviewRetryCount = 0;
      _isLoading = true;
      _hasError = false;
      _progress = 0;
    });
    _webController?.loadRequest(Uri.parse(_buildViewerUrl(engine)));
  }

  Future<void> _openExternally() async {
    final uri = Uri.tryParse(_resolvedUrl);
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      Get.snackbar(
        'Cannot Open',
        'Unable to open the document externally.',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }

  IconData _badgeIcon() {
    switch (_extension) {
      case 'doc':
      case 'docx':
      case 'rtf':
      case 'odt':
        return Icons.description_outlined;
      case 'ppt':
      case 'pptx':
      case 'odp':
        return Icons.slideshow_outlined;
      case 'xls':
      case 'xlsx':
      case 'csv':
      case 'ods':
        return Icons.table_chart_outlined;
      case 'txt':
      case 'md':
        return Icons.article_outlined;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWebMode = !_isPlainText && !_isCsv;

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text(
          widget.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Get.back(),
        ),
        actions: [
          if (_isCsv && _textContent != null)
            IconButton(
              tooltip: _showRawCsv ? 'Table view' : 'Raw text view',
              icon: Icon(
                _showRawCsv ? Icons.table_chart_outlined : Icons.notes_rounded,
              ),
              onPressed: () {
                setState(() {
                  _showRawCsv = !_showRawCsv;
                });
              },
            ),
          IconButton(
            tooltip: 'Reload',
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
          if (isWebMode && _resolvedUrl.isNotEmpty)
            PopupMenuButton<_DocViewerEngine>(
              tooltip: 'Switch viewer',
              icon: const Icon(Icons.tune_rounded),
              onSelected: _switchEngine,
              itemBuilder: (context) => [
                CheckedPopupMenuItem(
                  value: _DocViewerEngine.office,
                  checked: _engine == _DocViewerEngine.office,
                  child: const Text('Office Viewer'),
                ),
                CheckedPopupMenuItem(
                  value: _DocViewerEngine.google,
                  checked: _engine == _DocViewerEngine.google,
                  child: const Text('Google Docs Viewer'),
                ),
              ],
            ),
          IconButton(
            tooltip: 'Open externally',
            icon: const Icon(Icons.open_in_browser),
            onPressed: _openExternally,
          ),
        ],
      ),
      body: _resolvedUrl.isEmpty
          ? _buildUnavailable()
          : _hasError
          ? _buildError(isWebMode: isWebMode)
          : isWebMode
          ? _buildWebViewer()
          : _buildNativeTextOrCsvViewer(),
    );
  }

  Widget _buildWebViewer() {
    final controller = _webController;
    if (controller == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Stack(
      children: [
        WebViewWidget(controller: controller),
        if (_isLoading && _progress > 0 && _progress < 100)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
              value: _progress / 100,
              minHeight: 3,
              color: AppColors.primaryButtonColor,
            ),
          ),
        if (_isLoading)
          const Center(child: CircularProgressIndicator()),
      ],
    );
  }

  Widget _buildNativeTextOrCsvViewer() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final content = _textContent ?? '';
    if (_isCsv && !_showRawCsv && _csvRows.isNotEmpty) {
      final maxCols = _csvRows.fold<int>(
        0,
        (max, row) => row.length > max ? row.length : max,
      );
      final headerRow = _csvRows.first;
      final bodyRows = _csvRows.length > 1
          ? _csvRows.sublist(1)
          : const <List<String>>[];

      return Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(Colors.grey.shade100),
                columns: List.generate(maxCols, (colIndex) {
                  final text = colIndex < headerRow.length
                      ? headerRow[colIndex]
                      : '';
                  return DataColumn(
                    label: Text(
                      text,
                      style: getTextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  );
                }),
                rows: bodyRows.map((row) {
                  return DataRow(
                    cells: List.generate(maxCols, (colIndex) {
                      final cellText = colIndex < row.length
                          ? row[colIndex]
                          : '';
                      return DataCell(
                        Text(cellText, style: getTextStyle(fontSize: 13)),
                      );
                    }),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      );
    }

    return Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: SelectableText(
            content.isEmpty ? 'This document is empty.' : content,
            style: getTextStyle(fontSize: 14, height: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildError({required bool isWebMode}) {
    final alternateEngine = _engine == _DocViewerEngine.office
        ? _DocViewerEngine.google
        : _DocViewerEngine.office;
    final alternateLabel = alternateEngine == _DocViewerEngine.google
        ? 'Try Google Viewer'
        : 'Try Office Viewer';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_badgeIcon(), size: 64, color: Colors.orange.shade700),
            const SizedBox(height: 16),
            Text(
              'Could not load document',
              style: getTextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage,
              textAlign: TextAlign.center,
              style: getTextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  onPressed: _reload,
                ),
                if (isWebMode)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.swap_horiz),
                    label: Text(alternateLabel),
                    onPressed: () => _switchEngine(alternateEngine),
                  ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryButtonColor,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.open_in_browser, size: 18),
                  label: const Text('Open Externally'),
                  onPressed: _openExternally,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnavailable() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.insert_drive_file_outlined,
            size: 64,
            color: Colors.grey,
          ),
          const SizedBox(height: 16),
          Text(
            'Document not available',
            style: getTextStyle(fontSize: 16, color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
