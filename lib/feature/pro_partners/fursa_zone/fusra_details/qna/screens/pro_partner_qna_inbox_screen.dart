import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/core/services/websocket/social_socket_service.dart';
import 'package:msollaally/feature/pro_partners/fursa_zone/fusra_details/details/controller/fusra_details_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';
import 'package:msollaally/feature/student/campus/campus_home/service/fursa_service.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/qa_chat_assistant_dialog.dart';

class ProPartnerQnaInboxScreen extends StatefulWidget {
  final String? initialThreadId;

  const ProPartnerQnaInboxScreen({super.key, this.initialThreadId});

  @override
  State<ProPartnerQnaInboxScreen> createState() =>
      _ProPartnerQnaInboxScreenState();
}

class _ProPartnerQnaInboxScreenState extends State<ProPartnerQnaInboxScreen> {
  final FursaService _service = FursaService();
  late final FusraDetailsController _detailsController;

  List<FursaQnaThreadModel> _threads = [];
  bool _isLoading = true;
  bool _openedInitialThread = false;
  StreamSubscription<Map<String, dynamic>>? _socketSub;

  int get _competitionId =>
      int.tryParse(_detailsController.competitionId.value) ?? 0;

  @override
  void initState() {
    super.initState();
    _detailsController = Get.find<FusraDetailsController>();
    _loadThreads();
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    super.dispose();
  }

  void _subscribeRealtime() {
    final socket = Get.isRegistered<SocialSocketService>()
        ? Get.find<SocialSocketService>()
        : Get.put(SocialSocketService());
    socket.init();

    _socketSub = socket.onNotification.stream.listen((payload) {
      Map<String, dynamic> meta = {};
      final rawMeta = payload['metadata'] ?? payload['data'];
      if (rawMeta is Map) {
        meta = Map<String, dynamic>.from(rawMeta);
      } else if (rawMeta is String && rawMeta.trim().startsWith('{')) {
        try {
          meta = Map<String, dynamic>.from(jsonDecode(rawMeta) as Map);
        } catch (_) {}
      }
      final type =
          (payload['entityType'] ??
                  payload['type'] ??
                  meta['type'] ??
                  meta['entityType'] ??
                  '')
              .toString()
              .toLowerCase();
      if (type.contains('fursa_qna') || type.contains('qna')) {
        _loadThreads(silent: true);
      }
    });
  }

  Future<void> _loadThreads({bool silent = false}) async {
    final compId = _competitionId;
    if (compId <= 0) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    if (!silent && mounted) {
      setState(() => _isLoading = true);
    }

    final threads = await _service.fetchProPartnerQnaThreads(compId);
    if (!mounted) return;
    setState(() {
      _threads = threads;
      _isLoading = false;
    });

    if (!_openedInitialThread &&
        widget.initialThreadId != null &&
        widget.initialThreadId!.trim().isNotEmpty) {
      _openedInitialThread = true;
      final matched = threads.firstWhereOrNull(
        (t) => t.id == widget.initialThreadId!.trim(),
      );
      final targetThread =
          matched ??
          FursaQnaThreadModel(
            id: widget.initialThreadId!.trim(),
            competitionId: compId,
            studentId: 0,
            isQnaCleared:
                _detailsController.scopedAnalytics.value?.isQnaCleared ?? false,
          );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openThread(targetThread);
      });
    }
  }

  Future<void> _openThread(FursaQnaThreadModel thread) async {
    final isQnaCleared =
        thread.isQnaCleared ||
        (_detailsController.scopedAnalytics.value?.isQnaCleared ?? false);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ProPartnerQnaThreadReplyScreen(
          thread: thread,
          competitionId: _competitionId,
          isQnaCleared: isQnaCleared,
        ),
      ),
    );
    _loadThreads(silent: true);
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('MMM d, HH:mm').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isForbidden = _detailsController.isForbiddenAccess.value;
      if (isForbidden) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _detailsController.errorMessage.value.isNotEmpty
                  ? _detailsController.errorMessage.value
                  : 'Access denied for this competition.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
          ),
        );
      }

      final isQnaCleared =
          _detailsController.scopedAnalytics.value?.isQnaCleared ?? false;

      if (_isLoading) {
        return const Center(child: CircularProgressIndicator());
      }

      return RefreshIndicator(
        onRefresh: _loadThreads,
        child: _threads.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(36),
                children: [
                  Icon(
                    Icons.forum_outlined,
                    size: 52,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No Student Q&A Threads Yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black1D1D1D,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'When registered students ask questions during Learning or Post-Qualification Prep, their private 1-on-1 threads appear here in real time.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                      height: 1.4,
                    ),
                  ),
                ],
              )
            : ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                itemCount: _threads.length + (isQnaCleared ? 1 : 0),
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  if (isQnaCleared && index == 0) {
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.lock_clock_outlined,
                            size: 18,
                            color: Color(0xFFD97706),
                          ),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Cycle ended: Q&A threads are now read-only.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  final thread = _threads[isQnaCleared ? index - 1 : index];
                  return InkWell(
                    onTap: () => _openThread(thread),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: thread.unreadCount > 0
                              ? AppColors.primaryButtonColor
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.aliceBlueEAF3FF,
                            backgroundImage:
                                thread.studentAvatar.startsWith('http')
                                ? NetworkImage(thread.studentAvatar)
                                : null,
                            child: !thread.studentAvatar.startsWith('http')
                                ? Text(
                                    thread.studentName.isNotEmpty
                                        ? thread.studentName[0].toUpperCase()
                                        : 'S',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primaryButtonColor,
                                    ),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        thread.studentName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                          color: AppColors.black1D1D1D,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _formatDate(thread.lastMessageAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade500,
                                      ),
                                    ),
                                  ],
                                ),
                                if (thread.studentUniversity != null &&
                                    thread.studentUniversity!.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      thread.studentUniversity!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 4),
                                Text(
                                  thread.lastMessage?.isNotEmpty == true
                                      ? thread.lastMessage!
                                      : 'Tap to view & reply to student question',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: thread.unreadCount > 0
                                        ? Colors.black87
                                        : Colors.grey.shade600,
                                    fontWeight: thread.unreadCount > 0
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (thread.unreadCount > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryButtonColor,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${thread.unreadCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ] else
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.grey,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      );
    });
  }
}

class _ProPartnerQnaThreadReplyScreen extends StatelessWidget {
  final FursaQnaThreadModel thread;
  final int competitionId;
  final bool isQnaCleared;

  const _ProPartnerQnaThreadReplyScreen({
    required this.thread,
    required this.competitionId,
    required this.isQnaCleared,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.black1D1D1D),
          onPressed: () => Navigator.pop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              thread.studentName,
              style: const TextStyle(
                color: AppColors.black1D1D1D,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              thread.studentUniversity?.isNotEmpty == true
                  ? thread.studentUniversity!
                  : '1-on-1 Student Q&A Thread',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5),
            ),
          ],
        ),
      ),
      body: FursaQnaThreadChatView(
        threadId: thread.id,
        competitionId: competitionId,
        isProPartnerViewer: true,
        isQnaCleared: isQnaCleared,
      ),
    );
  }
}
