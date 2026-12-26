import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/quiz_question_model.dart';
import 'package:msollaally/feature/student/campus/campus_home/service/fursa_service.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/quiz_results_dialog.dart';

class QualificationQuizScreen extends StatefulWidget {
  final int? competitionId;
  final String? quizType;

  const QualificationQuizScreen({
    super.key,
    this.competitionId,
    this.quizType,
  });

  @override
  State<QualificationQuizScreen> createState() =>
      _QualificationQuizScreenState();
}

class _QualificationQuizScreenState extends State<QualificationQuizScreen>
    with WidgetsBindingObserver {
  final FursaService _service = FursaService();
  late final StudentCampusController _campusController;

  late int _competitionId;
  late String _quizType; // 'QUALIFICATION' | 'WEEKLY_FINAL'

  bool _isLoadingSession = true;
  String? _loadError;

  String _attemptId = '';
  List<QuizQuestionModel> _questions = [];
  final Map<int, String> _answersByQuestionId = {}; // questionId -> 'A'|'B'|'C'|'D'
  int _currentIndex = 0;
  int _remainingSeconds = 0;
  DateTime? _expiresAtUtc;

  bool _isAttemptLive = false;
  bool _isSubmitting = false;
  bool _isDisqualified = false;
  bool _isDraftDirty = false;
  String _saveStatusText = 'Auto-save ready';

  Timer? _countdownTimer;
  Timer? _periodicAutoSaveTimer;
  Timer? _tapDebounceSaveTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _campusController = Get.isRegistered<StudentCampusController>()
        ? Get.find<StudentCampusController>()
        : Get.put(StudentCampusController());

    final args = Get.arguments;
    final argMap = args is Map ? args : const {};
    _competitionId =
        widget.competitionId ??
        int.tryParse('${argMap['competitionId'] ?? ''}') ??
        _campusController.activeCompetition?.id ??
        0;
    _quizType =
        (widget.quizType ??
                argMap['quizType']?.toString() ??
                _campusController.quizActiveType.value)
            .toUpperCase();
    if (_quizType != 'WEEKLY_FINAL') {
      _quizType = 'QUALIFICATION';
    }

    _startOrResumeSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancelAllTimers();
    super.dispose();
  }

  void _cancelAllTimers() {
    _countdownTimer?.cancel();
    _periodicAutoSaveTimer?.cancel();
    _tapDebounceSaveTimer?.cancel();
    _countdownTimer = null;
    _periodicAutoSaveTimer = null;
    _tapDebounceSaveTimer = null;
  }

  /// Critical Rule: 1st App Minimize / Backgrounding = Immediate Cycle Disqualification (QUIZ_MINIMIZED)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isAttemptLive || _isSubmitting || _isDisqualified) return;
    if (state == AppLifecycleState.paused) {
      _handleImmediateDisqualification();
    }
  }

  Future<void> _handleImmediateDisqualification() async {
    if (_isDisqualified || _attemptId.isEmpty) return;
    setState(() {
      _isDisqualified = true;
      _isAttemptLive = false;
    });
    _cancelAllTimers();

    await _service.disqualifyQuizAttempt(
      attemptId: _attemptId,
      reason: 'QUIZ_MINIMIZED',
    );
    unawaited(_campusController.openCompetitionStudentState(_competitionId));

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.gpp_bad_rounded, color: Color(0xFFDC2626)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Disqualified from Cycle',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
          ],
        ),
        content: const Text(
          'Your app was minimized or backgrounded during an active quiz session (QUIZ_MINIMIZED). Per Fursa Zone anti-cheat rules, you have been disqualified from this weekly competition cycle.',
          style: TextStyle(fontSize: 13.5, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              if (mounted) {
                Get.back();
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Return to Fursa Zone'),
          ),
        ],
      ),
    );
  }

  Future<void> _startOrResumeSession() async {
    if (_competitionId <= 0) {
      setState(() {
        _loadError = 'No active competition selected.';
        _isLoadingSession = false;
      });
      return;
    }

    final res = await _service.startOrResumeQuizSession(
      competitionId: _competitionId,
      quizType: _quizType,
    );

    if (!mounted) return;
    final FursaQuizSessionModel? session = res.session;
    if (session == null ||
        session.attemptId.isEmpty ||
        session.questions.isEmpty) {
      setState(() {
        _loadError =
            res.errorMessage ?? 'No active quiz session could be started.';
        _isLoadingSession = false;
      });
      return;
    }

    setState(() {
      _attemptId = session.attemptId;
      _questions = session.questions;
      _answersByQuestionId
        ..clear()
        ..addAll(session.draftAnswers);
      _remainingSeconds = session.remainingSeconds;
      _expiresAtUtc = session.expiresAt?.toUtc();
      _isLoadingSession = false;
      _isAttemptLive = true;
      _saveStatusText = session.resumed
          ? 'Session resumed • ${session.draftAnswers.length} draft answer(s) restored'
          : 'Live server session active';
    });

    if (session.resumed) {
      EasyLoading.showInfo('Resumed active quiz session.');
    }

    _startTimers();
  }

  void _startTimers() {
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isAttemptLive) return;
      int nextRemaining = _remainingSeconds - 1;
      if (_expiresAtUtc != null) {
        final serverDiff = _expiresAtUtc!
            .difference(DateTime.now().toUtc())
            .inSeconds;
        // Keep aligned with authoritative server expiresAt if clock skew is minor
        if ((serverDiff - nextRemaining).abs() <= 5) {
          nextRemaining = serverDiff;
        }
      }
      if (nextRemaining <= 0) {
        setState(() => _remainingSeconds = 0);
        _submitQuiz(autoSubmitOnTimeout: true);
      } else {
        setState(() => _remainingSeconds = nextRemaining);
      }
    });

    // Auto-save draft progress every 10 seconds whenever answers changed
    _periodicAutoSaveTimer?.cancel();
    _periodicAutoSaveTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_isAttemptLive && _isDraftDirty) {
        _flushDraftProgress();
      }
    });
  }

  void _selectAnswer(int questionId, String optionLetter) {
    if (!_isAttemptLive || _isSubmitting || _isDisqualified) return;
    final normalized = optionLetter.toUpperCase();
    setState(() {
      _answersByQuestionId[questionId] = normalized;
      _isDraftDirty = true;
      _saveStatusText = 'Saving draft...';
    });

    // Debounced auto-save on answer tap
    _tapDebounceSaveTimer?.cancel();
    _tapDebounceSaveTimer = Timer(const Duration(milliseconds: 450), () {
      _flushDraftProgress();
    });
  }

  Future<void> _flushDraftProgress() async {
    if (!_isAttemptLive || _attemptId.isEmpty || _answersByQuestionId.isEmpty) {
      return;
    }
    _isDraftDirty = false;
    final snapshot = Map<int, String>.from(_answersByQuestionId);
    final saved = await _service.saveQuizAttemptProgress(
      attemptId: _attemptId,
      draftAnswers: snapshot,
    );
    if (mounted && _isAttemptLive) {
      setState(() {
        _saveStatusText = saved ? 'Draft auto-saved ✓' : 'Auto-save retrying...';
        if (!saved) _isDraftDirty = true;
      });
    }
  }

  Future<void> _submitQuiz({bool autoSubmitOnTimeout = false}) async {
    if (_isSubmitting || _isDisqualified || _attemptId.isEmpty) return;

    setState(() {
      _isSubmitting = true;
      _isAttemptLive = false;
    });
    _cancelAllTimers();

    EasyLoading.show(
      status: autoSubmitOnTimeout
          ? 'Time is up! Submitting quiz...'
          : 'Submitting quiz...',
    );

    final answersPayload = _answersByQuestionId.entries
        .map(
          (entry) => <String, dynamic>{
            'questionId': entry.key,
            'selectedAnswer': entry.value, // 'A' | 'B' | 'C' | 'D'
          },
        )
        .toList();

    final res = await _service.submitServerTimedQuiz(
      competitionId: _competitionId,
      quizType: _quizType,
      attemptId: _attemptId,
      answers: answersPayload,
    );
    EasyLoading.dismiss();

    if (!mounted) return;

    if (!res.success) {
      setState(() {
        _isSubmitting = false;
        if (_remainingSeconds > 0) {
          _isAttemptLive = true;
          _startTimers();
        }
      });
      EasyLoading.showError(res.errorMessage ?? 'Failed to submit quiz.');
      return;
    }

    // Refresh authoritative student-state & leaderboard
    await _campusController.openCompetitionStudentState(_competitionId);

    final data = res.data ?? const <String, dynamic>{};
    final totalQuestions =
        int.tryParse('${data['totalQuestions'] ?? _questions.length}') ??
        _questions.length;
    final correctAnswers =
        int.tryParse(
          '${data['correctAnswers'] ?? data['correctCount'] ?? data['scoreCount'] ?? 0}',
        ) ??
        0;
    final percentage = double.tryParse(
      '${data['percentage'] ?? data['scorePercentage'] ?? data['score'] ?? ''}',
    );
    final timeTaken =
        int.tryParse(
          '${data['timeTaken'] ?? data['timeTakenSeconds'] ?? 0}',
        ) ??
        0;
    final coinsEarned = int.tryParse(
      '${data['coinsEarned'] ?? data['coins'] ?? ''}',
    );
    final rawQualified =
        data['passed'] ??
        data['isQualified'] ??
        data['qualified'] ??
        data['hasPassedQualification'];
    final bool? serverQualified = rawQualified is bool
        ? rawQualified
        : (rawQualified != null
              ? rawQualified.toString().toLowerCase() == 'true'
              : null);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => QuizResultsDialog(
        correctAnswers: correctAnswers,
        totalQuestions: totalQuestions,
        timeLimit: timeTaken,
        serverPercentage: percentage,
        serverQualified: serverQualified,
        coinsEarned: coinsEarned,
        quizType: _quizType,
        onClose: () {
          if (mounted) {
            Get.back();
          }
        },
      ),
    );
  }

  Future<void> _confirmExitOrSubmit() async {
    if (!_isAttemptLive) {
      Get.back();
      return;
    }
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Active Quiz in Progress'),
        content: const Text(
          'Your server timer continues running! Do not minimize the app. Would you like to continue answering or submit your current answers now?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'continue'),
            child: const Text('Continue Quiz'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, 'submit'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.seaGreen16A34A,
              foregroundColor: Colors.white,
            ),
            child: const Text('Submit Now'),
          ),
        ],
      ),
    );
    if (action == 'submit') {
      await _submitQuiz();
    }
  }

  String _formatClock(int totalSeconds) {
    final mins = totalSeconds ~/ 60;
    final secs = totalSeconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final isWeeklyFinal = _quizType == 'WEEKLY_FINAL';

    return PopScope(
      canPop: !_isAttemptLive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmExitOrSubmit();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.whiteSmokeF1F5F9,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.black),
            onPressed: _confirmExitOrSubmit,
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isWeeklyFinal ? 'Weekly Final' : 'Qualification Quiz',
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                _saveStatusText,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 11.5),
              ),
            ],
          ),
        ),
        body: _isLoadingSession
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Color(0xFFDC2626),
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 14.5,
                          color: Colors.black87,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton(
                        onPressed: () => Get.back(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blueViolet9333EA,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Back to Fursa Zone'),
                      ),
                    ],
                  ),
                ),
              )
            : _buildQuizBody(),
      ),
    );
  }

  Widget _buildQuizBody() {
    final totalQuestions = _questions.length;
    final currentQuestion = _questions[_currentIndex];
    final selectedLetter = _answersByQuestionId[currentQuestion.id];
    final answeredCount = _answersByQuestionId.length;
    final isLastQuestion = _currentIndex == totalQuestions - 1;
    final isLowTime = _remainingSeconds <= 60;

    return Column(
      children: [
        // Anti-cheat & Authoritative Server Countdown Header
        Container(
          width: double.infinity,
          color: AppColors.seaShellFFF7ED,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Q ${_currentIndex + 1}/$totalQuestions',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDC2626),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              color: Colors.white,
                              size: 13,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Do Not Minimize',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isLowTime
                              ? const Color(0xFFDC2626)
                              : AppColors.royalBlue2F69FF,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              color: Colors.white,
                              size: 14,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _formatClock(_remainingSeconds),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: totalQuestions > 0
                      ? (_currentIndex + 1) / totalQuestions
                      : 0,
                  minHeight: 6,
                  backgroundColor: Colors.grey.shade300,
                  color: AppColors.royalBlue2F69FF,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$answeredCount answered',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  Text(
                    '${totalQuestions - answeredCount} unanswered',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Question Navigator Strip + Shuffled Options A/B/C/D
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Quick jump pills
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: totalQuestions,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, idx) {
                      final q = _questions[idx];
                      final isCurrent = idx == _currentIndex;
                      final isAnswered = _answersByQuestionId.containsKey(q.id);
                      return GestureDetector(
                        onTap: () => setState(() => _currentIndex = idx),
                        child: Container(
                          width: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isCurrent
                                ? AppColors.royalBlue2F69FF
                                : (isAnswered
                                      ? AppColors.honeydewF0FDF4
                                      : Colors.white),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isCurrent
                                  ? AppColors.royalBlue2F69FF
                                  : (isAnswered
                                        ? AppColors.seaGreen16A34A
                                        : Colors.grey.shade300),
                            ),
                          ),
                          child: Text(
                            '${idx + 1}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isCurrent
                                  ? Colors.white
                                  : (isAnswered
                                        ? AppColors.seaGreen16A34A
                                        : Colors.black87),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),

                // Question Card (rendering options A, B, C, D strictly in server-shuffled order)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        backgroundColor: AppColors.darkSlateGray333333,
                        radius: 13,
                        child: Text(
                          '${_currentIndex + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        currentQuestion.question,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (currentQuestion.optionA.isNotEmpty)
                        _buildOptionTile(
                          questionId: currentQuestion.id,
                          letter: 'A',
                          text: currentQuestion.optionA,
                          selectedLetter: selectedLetter,
                        ),
                      if (currentQuestion.optionB.isNotEmpty)
                        _buildOptionTile(
                          questionId: currentQuestion.id,
                          letter: 'B',
                          text: currentQuestion.optionB,
                          selectedLetter: selectedLetter,
                        ),
                      if (currentQuestion.optionC.isNotEmpty)
                        _buildOptionTile(
                          questionId: currentQuestion.id,
                          letter: 'C',
                          text: currentQuestion.optionC,
                          selectedLetter: selectedLetter,
                        ),
                      if (currentQuestion.optionD.isNotEmpty)
                        _buildOptionTile(
                          questionId: currentQuestion.id,
                          letter: 'D',
                          text: currentQuestion.optionD,
                          selectedLetter: selectedLetter,
                        ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _currentIndex > 0
                                  ? () => setState(() => _currentIndex--)
                                  : null,
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text('Previous'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: _isSubmitting
                                  ? null
                                  : () {
                                      if (!isLastQuestion) {
                                        setState(() => _currentIndex++);
                                      } else {
                                        _submitQuiz();
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isLastQuestion
                                    ? AppColors.seaGreen16A34A
                                    : AppColors.royalBlue2F69FF,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                elevation: 0,
                              ),
                              child: Text(
                                isLastQuestion ? 'Submit Quiz' : 'Next',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOptionTile({
    required int questionId,
    required String letter,
    required String text,
    required String? selectedLetter,
  }) {
    final isSelected = selectedLetter == letter;
    return GestureDetector(
      onTap: () => _selectAnswer(questionId, letter),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.aliceBlueEFF6FF
              : AppColors.whiteSmokeF1F5F9,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected
                ? AppColors.royalBlue2F69FF
                : Colors.grey.shade300,
            width: isSelected ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSelected ? AppColors.royalBlue2F69FF : Colors.white,
                border: Border.all(
                  color: isSelected
                      ? AppColors.royalBlue2F69FF
                      : Colors.grey.shade400,
                ),
              ),
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : Colors.black87,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
