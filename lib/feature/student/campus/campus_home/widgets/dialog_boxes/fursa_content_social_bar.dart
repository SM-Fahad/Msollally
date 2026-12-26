import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';
import 'package:msollaally/feature/student/campus/campus_home/service/fursa_service.dart';
import 'package:share_plus/share_plus.dart';

class FursaContentSocialBar extends StatefulWidget {
  final int competitionId;
  final String competitionTitle;
  final String targetType; // 'VIDEO' | 'BROCHURE'
  final String? mediaUrl;

  const FursaContentSocialBar({
    super.key,
    required this.competitionId,
    required this.competitionTitle,
    required this.targetType,
    this.mediaUrl,
  });

  @override
  State<FursaContentSocialBar> createState() => _FursaContentSocialBarState();
}

class _FursaContentSocialBarState extends State<FursaContentSocialBar> {
  final FursaService _service = FursaService();
  late FursaContentSummaryModel _summary;
  bool _isLoading = true;
  bool _isTogglingLike = false;

  @override
  void initState() {
    super.initState();
    _summary = FursaContentSummaryModel(targetType: widget.targetType);
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    if (widget.competitionId <= 0) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    final res = await _service.fetchContentSummary(
      competitionId: widget.competitionId,
      targetType: widget.targetType,
    );
    if (mounted) {
      setState(() {
        _summary = res;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleLike() async {
    if (_isTogglingLike || widget.competitionId <= 0) return;
    final prev = _summary;
    final nextLiked = !prev.myLike;
    setState(() {
      _isTogglingLike = true;
      _summary = prev.copyWith(
        myLike: nextLiked,
        likeCount: nextLiked
            ? prev.likeCount + 1
            : (prev.likeCount > 0 ? prev.likeCount - 1 : 0),
      );
    });

    final updated = await _service.toggleContentLike(
      competitionId: widget.competitionId,
      targetType: widget.targetType,
    );

    if (mounted) {
      setState(() {
        _isTogglingLike = false;
        if (updated != null) {
          _summary = _summary.copyWith(
            myLike: updated.myLike,
            likeCount: updated.likeCount,
          );
        } else {
          _summary = prev;
        }
      });
    }
  }

  Future<void> _handleShare() async {
    if (widget.competitionId <= 0) return;
    final label = widget.targetType == 'VIDEO'
        ? 'training video'
        : 'digital brochure';
    final shareLink = (widget.mediaUrl != null && widget.mediaUrl!.isNotEmpty)
        ? widget.mediaUrl!
        : 'https://nodmac.com/competition/${widget.competitionId}';

    try {
      await Share.share(
        'Check out the ${widget.competitionTitle} $label on LinkYetu Fursa Zone!\n$shareLink',
      );
      final recorded = await _service.recordContentShare(
        competitionId: widget.competitionId,
        targetType: widget.targetType,
      );
      if (recorded) {
        if (mounted) {
          setState(() {
            _summary = _summary.copyWith(shareCount: _summary.shareCount + 1);
          });
        }
        EasyLoading.showSuccess('Shared! Social share bonus recorded.');
        if (Get.isRegistered<StudentCampusController>()) {
          final ctrl = Get.find<StudentCampusController>();
          ctrl.refreshBonusStatus(competitionId: widget.competitionId);
          ctrl.openCompetitionStudentState(widget.competitionId);
        }
      }
    } catch (e) {
      debugPrint('Error sharing Fursa content: $e');
    }
  }

  Future<void> _openCommentsSheet() async {
    if (widget.competitionId <= 0) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FursaContentCommentsSheet(
        competitionId: widget.competitionId,
        targetType: widget.targetType,
        onCommentPosted: () {
          _loadSummary();
        },
      ),
    );
    _loadSummary();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _ActionButton(
            icon: _summary.myLike ? Icons.favorite : Icons.favorite_border,
            iconColor: _summary.myLike
                ? const Color(0xFFEF4444)
                : Colors.grey.shade700,
            label: _isLoading ? '...' : '${_summary.likeCount}',
            title: 'Like',
            onTap: _handleLike,
          ),
          _ActionButton(
            icon: Icons.mode_comment_outlined,
            iconColor: AppColors.dodgerBlue155DFC,
            label: _isLoading ? '...' : '${_summary.commentCount}',
            title: 'Comments',
            onTap: _openCommentsSheet,
          ),
          _ActionButton(
            icon: Icons.share_outlined,
            iconColor: AppColors.blueViolet9333EA,
            label: _isLoading ? '...' : '${_summary.shareCount}',
            title: 'Share',
            onTap: _handleShare,
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String title;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 19, color: iconColor),
            const SizedBox(width: 5),
            Text(
              '$label $title',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.black1D1D1D,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class FursaContentCommentsSheet extends StatefulWidget {
  final int competitionId;
  final String targetType;
  final VoidCallback? onCommentPosted;

  const FursaContentCommentsSheet({
    super.key,
    required this.competitionId,
    required this.targetType,
    this.onCommentPosted,
  });

  @override
  State<FursaContentCommentsSheet> createState() =>
      _FursaContentCommentsSheetState();
}

class _FursaContentCommentsSheetState extends State<FursaContentCommentsSheet> {
  final FursaService _service = FursaService();
  final TextEditingController _inputController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  List<FursaContentCommentModel> _comments = [];
  bool _isLoading = true;
  bool _isSubmitting = false;
  int _page = 1;
  bool _hasMore = true;
  FursaContentCommentModel? _replyingTo;

  @override
  void initState() {
    super.initState();
    _fetchComments(refresh: true);
  }

  @override
  void dispose() {
    _inputController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _fetchComments({bool refresh = false}) async {
    if (refresh) {
      setState(() {
        _page = 1;
        _hasMore = true;
        _isLoading = true;
      });
    }
    final items = await _service.fetchContentComments(
      competitionId: widget.competitionId,
      targetType: widget.targetType,
      page: _page,
      limit: 20,
    );
    if (!mounted) return;
    setState(() {
      if (refresh) {
        _comments = items;
      } else {
        _comments.addAll(items);
      }
      _hasMore = items.length >= 20;
      _isLoading = false;
    });
  }

  Future<void> _submitComment() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    final res = await _service.postContentComment(
      competitionId: widget.competitionId,
      targetType: widget.targetType,
      commentText: text,
      replyToCommentId: _replyingTo?.id,
    );

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (res.success) {
      _inputController.clear();
      setState(() => _replyingTo = null);
      widget.onCommentPosted?.call();
      await _fetchComments(refresh: true);
    } else {
      EasyLoading.showError(
        res.message ?? 'Comment blocked by content filter.',
      );
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('MMM d, HH:mm').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final title = widget.targetType == 'VIDEO'
        ? 'Video Comments'
        : 'Brochure Comments';

    // Organize top-level comments and flat replies referencing replyToCommentId
    final topLevel = _comments
        .where((c) => c.replyToCommentId == null || c.replyToCommentId!.isEmpty)
        .toList();
    final repliesByParent = <String, List<FursaContentCommentModel>>{};
    for (final c in _comments) {
      if (c.replyToCommentId != null && c.replyToCommentId!.isNotEmpty) {
        repliesByParent.putIfAbsent(c.replyToCommentId!, () => []).add(c);
      }
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.72,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.black1D1D1D,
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
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : topLevel.isEmpty && _comments.isEmpty
                  ? Center(
                      child: Text(
                        'No comments yet. Start the discussion!',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount:
                          (topLevel.isNotEmpty ? topLevel.length : _comments.length) +
                          (_hasMore ? 1 : 0),
                      itemBuilder: (context, index) {
                        final listToRender =
                            topLevel.isNotEmpty ? topLevel : _comments;
                        if (index >= listToRender.length) {
                          return TextButton(
                            onPressed: () {
                              _page++;
                              _fetchComments();
                            },
                            child: const Text('Load more comments'),
                          );
                        }
                        final item = listToRender[index];
                        final nestedReplies = <FursaContentCommentModel>[
                          ...item.replies,
                          ...(repliesByParent[item.id] ?? const []),
                        ];

                        return _buildCommentTile(
                          item,
                          replies: nestedReplies,
                          onReplyTap: () {
                            setState(() => _replyingTo = item);
                            _focusNode.requestFocus();
                          },
                        );
                      },
                    ),
            ),
            if (_replyingTo != null)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                color: AppColors.ghostWhiteFAF5FF,
                child: Row(
                  children: [
                    const Icon(
                      Icons.reply,
                      size: 16,
                      color: AppColors.blueViolet9333EA,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Replying to ${_replyingTo!.authorName}',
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
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Colors.grey.shade200)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        focusNode: _focusNode,
                        minLines: 1,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: _replyingTo != null
                              ? 'Write a reply...'
                              : 'Add a comment...',
                          hintStyle: const TextStyle(fontSize: 13.5),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          filled: true,
                          fillColor: const Color(0xFFF1F5F9),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: _isSubmitting ? null : _submitComment,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.blueViolet9333EA,
                      ),
                      icon: _isSubmitting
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
        ),
      ),
    );
  }

  Widget _buildCommentTile(
    FursaContentCommentModel comment, {
    List<FursaContentCommentModel> replies = const [],
    VoidCallback? onReplyTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 16,
                backgroundColor: AppColors.lavenderF3E8FF,
                backgroundImage: comment.authorAvatar.startsWith('http')
                    ? NetworkImage(comment.authorAvatar)
                    : null,
                child: !comment.authorAvatar.startsWith('http')
                    ? Text(
                        comment.authorName.isNotEmpty
                            ? comment.authorName[0].toUpperCase()
                            : 'S',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.blueViolet9333EA,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  comment.authorName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                    color: AppColors.black1D1D1D,
                                  ),
                                ),
                              ),
                              Text(
                                _formatDate(comment.createdAt),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                          if (comment.authorUniversity != null &&
                              comment.authorUniversity!.isNotEmpty)
                            Text(
                              comment.authorUniversity!,
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            comment.commentText,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (onReplyTap != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 6, top: 4),
                        child: GestureDetector(
                          onTap: onReplyTap,
                          child: const Text(
                            'Reply',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.blueViolet9333EA,
                            ),
                          ),
                        ),
                      ),
                    if (replies.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 12, top: 8),
                        child: Column(
                          children: replies
                              .map((r) => _buildCommentTile(r))
                              .toList(),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
