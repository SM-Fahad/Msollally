import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/core/services/user_role_service.dart';
import 'package:msollaally/core/services/websocket/social_socket_service.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';
import 'package:msollaally/feature/student/campus/campus_home/service/fursa_service.dart';
import 'package:msollaally/feature/student/profile/controller/student_profile_controller.dart';

/// Student entry bottom-sheet / dialog for Private 1-on-1 Q&A Live Chat (Student <-> Pro-Partner).
class QAChatAssistantDialog extends StatefulWidget {
  final int? competitionId;
  final String? competitionTitle;
  final String? initialThreadId;
  final bool isQnaCleared;

  const QAChatAssistantDialog({
    super.key,
    this.competitionId,
    this.competitionTitle,
    this.initialThreadId,
    this.isQnaCleared = false,
  });

  @override
  State<QAChatAssistantDialog> createState() => _QAChatAssistantDialogState();
}

class _QAChatAssistantDialogState extends State<QAChatAssistantDialog> {
  final FursaService _service = FursaService();
  FursaQnaThreadModel? _thread;
  String? _errorMessage;
  bool _isLoadingThread = true;

  int get _resolvedCompetitionId {
    if (widget.competitionId != null && widget.competitionId! > 0) {
      return widget.competitionId!;
    }
    if (Get.isRegistered<StudentCampusController>()) {
      return Get.find<StudentCampusController>().activeCompetition?.id ?? 0;
    }
    return 0;
  }

  String get _resolvedTitle {
    if (widget.competitionTitle != null &&
        widget.competitionTitle!.trim().isNotEmpty) {
      return widget.competitionTitle!;
    }
    if (Get.isRegistered<StudentCampusController>()) {
      return Get.find<StudentCampusController>()
              .activeCompetition
              ?.competitionName ??
          'Pro-Partner Q&A';
    }
    return 'Pro-Partner Q&A';
  }

  @override
  void initState() {
    super.initState();
    _initThread();
  }

  Future<void> _initThread() async {
    final compId = _resolvedCompetitionId;
    if (widget.initialThreadId != null &&
        widget.initialThreadId!.trim().isNotEmpty) {
      setState(() {
        _thread = FursaQnaThreadModel(
          id: widget.initialThreadId!.trim(),
          competitionId: compId,
          studentId: 0,
          isQnaCleared: widget.isQnaCleared,
        );
        _isLoadingThread = false;
      });
      return;
    }

    if (compId <= 0) {
      setState(() {
        _errorMessage = 'No active competition found.';
        _isLoadingThread = false;
      });
      return;
    }

    final res = await _service.getOrCreateStudentQnaThread(compId);
    if (!mounted) return;
    setState(() {
      _thread = res.thread;
      _errorMessage = res.errorMessage;
      _isLoadingThread = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.82,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.lavenderF3E8FF,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.forum_outlined,
                      color: AppColors.blueViolet9333EA,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _thread?.proPartnerName.isNotEmpty == true &&
                                  _thread!.proPartnerName != 'Pro-Partner'
                              ? '1-on-1 Q&A • ${_thread!.proPartnerName}'
                              : '1-on-1 Pro-Partner Q&A',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.black1D1D1D,
                          ),
                        ),
                        Text(
                          '$_resolvedTitle • Private thread (text & emoji only)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _isLoadingThread
                  ? const Center(child: CircularProgressIndicator())
                  : _thread == null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.lock_clock_outlined,
                              size: 44,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _errorMessage ??
                                  'Unable to start Q&A thread right now.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton(
                              onPressed: () {
                                setState(() {
                                  _isLoadingThread = true;
                                  _errorMessage = null;
                                });
                                _initThread();
                              },
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : FursaQnaThreadChatView(
                      threadId: _thread!.id,
                      competitionId: _resolvedCompetitionId,
                      isProPartnerViewer: false,
                      isQnaCleared:
                          widget.isQnaCleared || _thread!.isQnaCleared,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared 1-on-1 Q&A Chat View used by both Student and Pro-Partner roles.
class FursaQnaThreadChatView extends StatefulWidget {
  final String threadId;
  final int competitionId;
  final bool isProPartnerViewer;
  final bool isQnaCleared;
  final VoidCallback? onMessageSent;

  const FursaQnaThreadChatView({
    super.key,
    required this.threadId,
    required this.competitionId,
    required this.isProPartnerViewer,
    this.isQnaCleared = false,
    this.onMessageSent,
  });

  @override
  State<FursaQnaThreadChatView> createState() => _FursaQnaThreadChatViewState();
}

class _FursaQnaThreadChatViewState extends State<FursaQnaThreadChatView> {
  static final RegExp _urlPattern = RegExp(
    r'(https?:\/\/[^\s]+|www\.[^\s]+|\b[a-zA-Z0-9-]+\.(com|org|net|io|co|tz|ac|edu|gov|info|biz|me|app)(\/[^\s]*)?\b)',
    caseSensitive: false,
  );

  final FursaService _service = FursaService();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _focusNode = FocusNode();
  final Stopwatch _sessionStopwatch = Stopwatch();

  List<FursaQnaMessageModel> _messages = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _isClosedCycle = false;
  bool _recordedQnaProgress = false;
  int _page = 1;
  bool _hasOlderPages = false;
  FursaQnaMessageModel? _replyingTo;
  StreamSubscription<Map<String, dynamic>>? _socketSub;

  @override
  void initState() {
    super.initState();
    _isClosedCycle = widget.isQnaCleared;
    _sessionStopwatch.start();
    _loadMessages(initial: true);
    _subscribeRealtime();
  }

  @override
  void dispose() {
    _socketSub?.cancel();
    _sessionStopwatch.stop();
    _inputController.dispose();
    _scrollController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _subscribeRealtime() {
    final socketService = Get.isRegistered<SocialSocketService>()
        ? Get.find<SocialSocketService>()
        : Get.put(SocialSocketService());
    socketService.init();

    _socketSub = socketService.onNotification.stream.listen((payload) {
      if (_matchesQnaNotification(payload)) {
        _refreshLatestMessages();
      }
    });
  }

  bool _matchesQnaNotification(Map<String, dynamic> payload) {
    Map<String, dynamic> meta = {};
    final rawMeta = payload['metadata'] ?? payload['data'];
    if (rawMeta is Map) {
      meta = Map<String, dynamic>.from(rawMeta);
    } else if (rawMeta is String && rawMeta.trim().startsWith('{')) {
      try {
        meta = Map<String, dynamic>.from(jsonDecode(rawMeta) as Map);
      } catch (_) {}
    }

    final entityType =
        (payload['entityType'] ??
                payload['entity_type'] ??
                payload['type'] ??
                meta['type'] ??
                meta['entityType'] ??
                '')
            .toString()
            .toLowerCase();

    if (!entityType.contains('fursa_qna') && !entityType.contains('qna')) {
      return false;
    }

    final incomingThreadId =
        (meta['threadId'] ?? payload['threadId'] ?? '').toString();
    if (incomingThreadId.isNotEmpty) {
      return incomingThreadId == widget.threadId;
    }

    final incomingCompId = int.tryParse(
      '${meta['competitionId'] ?? payload['competitionId'] ?? ''}',
    );
    if (incomingCompId != null && widget.competitionId > 0) {
      return incomingCompId == widget.competitionId;
    }

    return true;
  }

  Future<void> _loadMessages({bool initial = false}) async {
    if (initial) {
      setState(() {
        _page = 1;
        _isLoading = true;
      });
    }
    final fetched = await _service.fetchQnaThreadMessages(
      widget.threadId,
      page: _page,
      limit: 50,
    );
    if (!mounted) return;
    setState(() {
      if (_page == 1) {
        _messages = fetched;
      } else {
        final existingIds = _messages.map((m) => m.id).toSet();
        final older = fetched
            .where((m) => !existingIds.contains(m.id))
            .toList();
        _messages = [...older, ..._messages];
      }
      _hasOlderPages = fetched.length >= 50;
      _isLoading = false;
    });
    if (initial) {
      _scrollToBottom();
    }
  }

  Future<void> _refreshLatestMessages() async {
    final latest = await _service.fetchQnaThreadMessages(
      widget.threadId,
      page: 1,
      limit: 50,
    );
    if (!mounted || latest.isEmpty) return;
    setState(() {
      final byId = <String, FursaQnaMessageModel>{
        for (final m in _messages) m.id: m,
      };
      for (final m in latest) {
        byId[m.id] = m;
      }
      final merged = byId.values.toList()
        ..sort((a, b) {
          final aT = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bT = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return aT.compareTo(bT);
        });
      _messages = merged;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool _isMine(FursaQnaMessageModel msg) {
    final roleUpper = msg.senderRole.toUpperCase();
    if (widget.isProPartnerViewer) {
      if (roleUpper.contains('PRO_PARTNER') || roleUpper.contains('PARTNER')) {
        return true;
      }
      if (roleUpper == 'STUDENT') return false;
    } else {
      if (roleUpper == 'STUDENT') return true;
      if (roleUpper.contains('PRO_PARTNER') || roleUpper.contains('PARTNER')) {
        return false;
      }
      if (Get.isRegistered<StudentProfileController>()) {
        final myId = Get.find<StudentProfileController>().userId.value;
        if (myId > 0 && msg.senderId > 0) {
          return msg.senderId == myId;
        }
      }
    }
    return false;
  }

  Future<void> _handleSend() async {
    if (_isSending || _isClosedCycle) return;
    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    if (_urlPattern.hasMatch(text)) {
      EasyLoading.showError(
        'Text and emojis only — links and attachments are not allowed in Q&A.',
      );
      return;
    }

    setState(() => _isSending = true);
    final res = await _service.sendQnaThreadMessage(
      widget.threadId,
      content: text,
      replyToMessageId: _replyingTo?.id,
    );

    if (!mounted) return;
    setState(() => _isSending = false);

    if (res.success) {
      _inputController.clear();
      setState(() => _replyingTo = null);
      await _refreshLatestMessages();
      widget.onMessageSent?.call();

      // Record QNA_COMPLETED for students once per session
      if (!widget.isProPartnerViewer &&
          !_recordedQnaProgress &&
          UserRoleService.isStudent &&
          widget.competitionId > 0) {
        _recordedQnaProgress = true;
        final spent = _sessionStopwatch.elapsed.inSeconds.clamp(5, 3600);
        unawaited(
          _service
              .recordLearningProgress(
                competitionId: widget.competitionId,
                activityType: 'QNA_COMPLETED',
                timeSpent: spent,
              )
              .then((_) {
                if (Get.isRegistered<StudentCampusController>()) {
                  final ctrl = Get.find<StudentCampusController>();
                  ctrl.completeTask('chat_task', null);
                  ctrl.openCompetitionStudentState(widget.competitionId);
                }
              }),
        );
      }
    } else {
      final err = res.errorMessage ?? 'Unable to send message.';
      if (err.toLowerCase().contains('cleared') ||
          err.toLowerCase().contains('cycle') ||
          err.toLowerCase().contains('closed')) {
        setState(() => _isClosedCycle = true);
      }
      EasyLoading.showError(err);
    }
  }

  String _formatTime(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('MMM d, HH:mm').format(dt.toLocal());
  }

  FursaQnaMessageModel? _findQuotedMessage(String? replyId) {
    if (replyId == null || replyId.isEmpty) return null;
    for (final m in _messages) {
      if (m.id == replyId) return m;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          color: const Color(0xFFF8FAFC),
          child: Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 15,
                color: Colors.grey.shade600,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Text & emojis only • Links and attachments are blocked • Moderated live',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade700),
                ),
              ),
              IconButton(
                tooltip: 'Refresh messages',
                constraints: const BoxConstraints(),
                padding: EdgeInsets.zero,
                onPressed: _refreshLatestMessages,
                icon: Icon(
                  Icons.refresh,
                  size: 18,
                  color: Colors.grey.shade700,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 42,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.isProPartnerViewer
                              ? 'No messages in this thread yet.'
                              : 'Ask your question directly to the Pro-Partner! 👋',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  itemCount: _messages.length + (_hasOlderPages ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (_hasOlderPages && index == 0) {
                      return Center(
                        child: TextButton(
                          onPressed: () {
                            _page++;
                            _loadMessages();
                          },
                          child: const Text('Load older messages'),
                        ),
                      );
                    }
                    final msgIdx = _hasOlderPages ? index - 1 : index;
                    final msg = _messages[msgIdx];
                    final isMine = _isMine(msg);
                    final quoted = _findQuotedMessage(msg.replyToMessageId);
                    final replyText =
                        msg.replyPreviewText ?? quoted?.content ?? '';

                    return Align(
                      alignment: isMine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: GestureDetector(
                        onLongPress: _isClosedCycle
                            ? null
                            : () {
                                setState(() => _replyingTo = msg);
                                _focusNode.requestFocus();
                              },
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.78,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isMine
                                ? AppColors.blueViolet9333EA
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(14),
                              topRight: const Radius.circular(14),
                              bottomLeft: Radius.circular(isMine ? 14 : 4),
                              bottomRight: Radius.circular(isMine ? 4 : 14),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isMine && msg.senderName.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Text(
                                    msg.senderName,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.blueViolet9333EA,
                                    ),
                                  ),
                                ),
                              if (replyText.isNotEmpty)
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isMine
                                        ? Colors.white.withValues(alpha: 0.16)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border(
                                      left: BorderSide(
                                        color: isMine
                                            ? Colors.white
                                            : AppColors.blueViolet9333EA,
                                        width: 3,
                                      ),
                                    ),
                                  ),
                                  child: Text(
                                    replyText,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: isMine
                                          ? Colors.white.withValues(alpha: 0.9)
                                          : Colors.black54,
                                    ),
                                  ),
                                ),
                              Text(
                                msg.content,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  height: 1.35,
                                  color: isMine ? Colors.white : Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _formatTime(msg.createdAt),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: isMine
                                          ? Colors.white70
                                          : Colors.grey.shade500,
                                    ),
                                  ),
                                  if (!_isClosedCycle) ...[
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () {
                                        setState(() => _replyingTo = msg);
                                        _focusNode.requestFocus();
                                      },
                                      child: Icon(
                                        Icons.reply,
                                        size: 13,
                                        color: isMine
                                            ? Colors.white70
                                            : Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_replyingTo != null && !_isClosedCycle)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: AppColors.ghostWhiteFAF5FF,
            child: Row(
              children: [
                const Icon(
                  Icons.reply,
                  size: 16,
                  color: AppColors.blueViolet9333EA,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Replying: "${_replyingTo!.content}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.blueViolet9333EA,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _replyingTo = null),
                  child: const Icon(Icons.close, size: 16),
                ),
              ],
            ),
          ),
        SafeArea(
          top: false,
          child: _isClosedCycle
              ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                  child: Text(
                    'This competition cycle has ended and Q&A threads are closed.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                )
              : Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade200),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _inputController,
                          focusNode: _focusNode,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _handleSend(),
                          decoration: InputDecoration(
                            hintText: widget.isProPartnerViewer
                                ? 'Reply to student (text & emoji)...'
                                : 'Type your question (text & emoji)...',
                            hintStyle: const TextStyle(fontSize: 13.5),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            filled: true,
                            fillColor: const Color(0xFFF1F5F9),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(22),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: _isSending ? null : _handleSend,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.blueViolet9333EA,
                          padding: const EdgeInsets.all(11),
                        ),
                        icon: _isSending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                size: 18,
                                color: Colors.white,
                              ),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
