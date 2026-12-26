import 'quiz_question_model.dart';

int _asInt(dynamic value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('${value ?? ''}') ?? fallback;
}

double _asDouble(dynamic value, [double fallback = 0.0]) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse('${value ?? ''}') ?? fallback;
}

bool _asBool(dynamic value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is String) {
    final lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  if (value is num) return value != 0;
  return fallback;
}

DateTime? _asDateTime(dynamic value) {
  if (value == null) return null;
  return DateTime.tryParse(value.toString());
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<String> _asStringList(dynamic value) {
  if (value is List) {
    return value
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }
  return const [];
}

/// 5-window Competition Schedule (EAT / UTC+3)
class FursaScheduleWindow {
  final String key;
  final String label;
  final DateTime? start;
  final DateTime? end;

  const FursaScheduleWindow({
    required this.key,
    required this.label,
    this.start,
    this.end,
  });
}

class FursaScheduleModel {
  final DateTime? registrationStart;
  final DateTime? registrationEnd;
  final DateTime? learningStart;
  final DateTime? learningEnd;
  final DateTime? qualificationQuizStart;
  final DateTime? qualificationQuizEnd;
  final DateTime? postQualificationStart;
  final DateTime? postQualificationEnd;
  final DateTime? weeklyFinalStart;
  final DateTime? weeklyFinalEnd;
  final Map<String, dynamic> raw;

  const FursaScheduleModel({
    this.registrationStart,
    this.registrationEnd,
    this.learningStart,
    this.learningEnd,
    this.qualificationQuizStart,
    this.qualificationQuizEnd,
    this.postQualificationStart,
    this.postQualificationEnd,
    this.weeklyFinalStart,
    this.weeklyFinalEnd,
    this.raw = const {},
  });

  factory FursaScheduleModel.fromJson(Map<String, dynamic> json) {
    DateTime? extractDate(List<String> keys, {String? nestedField}) {
      for (final k in keys) {
        final v = json[k];
        if (v is Map && nestedField != null && v[nestedField] != null) {
          final parsed = _asDateTime(v[nestedField]);
          if (parsed != null) return parsed;
        } else if (v != null && v is! Map) {
          final parsed = _asDateTime(v);
          if (parsed != null) return parsed;
        }
      }
      return null;
    }

    return FursaScheduleModel(
      registrationStart: extractDate([
        'registrationStart',
        'registrationStartDate',
        'registrationWindowStart',
        'registration',
      ], nestedField: 'start'),
      registrationEnd: extractDate([
        'registrationEnd',
        'registrationEndDate',
        'registrationWindowEnd',
        'registration',
      ], nestedField: 'end'),
      learningStart: extractDate([
        'learningStart',
        'learningPhaseStart',
        'learningPhaseStartDate',
        'learningWindowStart',
        'learningPhase',
        'learning',
      ], nestedField: 'start'),
      learningEnd: extractDate([
        'learningEnd',
        'learningPhaseEnd',
        'learningPhaseEndDate',
        'learningWindowEnd',
        'learningPhase',
        'learning',
      ], nestedField: 'end'),
      qualificationQuizStart: extractDate([
        'qualificationQuizStart',
        'qualificationStart',
        'qualificationQuizStartDate',
        'qualificationDate',
        'qualificationQuiz',
        'qualification',
      ], nestedField: 'start'),
      qualificationQuizEnd: extractDate([
        'qualificationQuizEnd',
        'qualificationEnd',
        'qualificationQuizEndDate',
        'qualificationQuiz',
        'qualification',
      ], nestedField: 'end'),
      postQualificationStart: extractDate([
        'postQualificationStart',
        'postQualificationLearningStart',
        'postQualificationStartDate',
        'postQualificationLearning',
        'postQualification',
      ], nestedField: 'start'),
      postQualificationEnd: extractDate([
        'postQualificationEnd',
        'postQualificationLearningEnd',
        'postQualificationEndDate',
        'postQualificationLearning',
        'postQualification',
      ], nestedField: 'end'),
      weeklyFinalStart: extractDate([
        'weeklyFinalStart',
        'finalQuizStart',
        'weeklyFinalStartDate',
        'finalCompetitionDate',
        'weeklyFinal',
        'final',
      ], nestedField: 'start'),
      weeklyFinalEnd: extractDate([
        'weeklyFinalEnd',
        'finalQuizEnd',
        'weeklyFinalEndDate',
        'weeklyFinal',
        'final',
      ], nestedField: 'end'),
      raw: json,
    );
  }

  List<FursaScheduleWindow> get windows => [
    FursaScheduleWindow(
      key: 'REGISTRATION',
      label: 'Registration',
      start: registrationStart,
      end: registrationEnd,
    ),
    FursaScheduleWindow(
      key: 'LEARNING_PHASE',
      label: 'Learning Phase',
      start: learningStart,
      end: learningEnd,
    ),
    FursaScheduleWindow(
      key: 'QUALIFICATION_QUIZ',
      label: 'Qualification Quiz',
      start: qualificationQuizStart,
      end: qualificationQuizEnd,
    ),
    FursaScheduleWindow(
      key: 'POST_QUALIFICATION_LEARNING',
      label: 'Post-Qualification Prep',
      start: postQualificationStart,
      end: postQualificationEnd,
    ),
    FursaScheduleWindow(
      key: 'WEEKLY_FINAL',
      label: 'Weekly Final',
      start: weeklyFinalStart,
      end: weeklyFinalEnd,
    ),
  ];
}

class FursaParticipationGuidanceModel {
  final String overview;
  final List<String> steps;
  final List<String> rules;
  final List<String> importantNotes;

  const FursaParticipationGuidanceModel({
    this.overview = '',
    this.steps = const [],
    this.rules = const [],
    this.importantNotes = const [],
  });

  factory FursaParticipationGuidanceModel.fromJson(Map<String, dynamic> json) {
    return FursaParticipationGuidanceModel(
      overview: (json['overview'] ?? json['description'] ?? '').toString(),
      steps: _asStringList(json['steps'] ?? json['howToParticipate']),
      rules: _asStringList(json['rules'] ?? json['competitionRules']),
      importantNotes: _asStringList(json['importantNotes'] ?? json['notes']),
    );
  }

  bool get hasContent =>
      overview.isNotEmpty ||
      steps.isNotEmpty ||
      rules.isNotEmpty ||
      importantNotes.isNotEmpty;
}

class FursaPrizeSlotModel {
  final int rank;
  final String title;
  final String prize;
  final String? description;
  final String? imageUrl;

  const FursaPrizeSlotModel({
    required this.rank,
    required this.title,
    required this.prize,
    this.description,
    this.imageUrl,
  });

  factory FursaPrizeSlotModel.fromDynamic(dynamic raw, int index) {
    if (raw is Map) {
      final map = _asMap(raw);
      final rank = _asInt(map['rank'] ?? map['position'] ?? map['slot'], index + 1);
      final prizeValue =
          (map['prize'] ??
                  map['reward'] ??
                  map['value'] ??
                  map['amount'] ??
                  map['name'] ??
                  map['title'] ??
                  '')
              .toString();
      final titleValue =
          (map['title'] ??
                  map['label'] ??
                  _defaultRankLabel(rank))
              .toString();
      return FursaPrizeSlotModel(
        rank: rank,
        title: titleValue,
        prize: prizeValue.isNotEmpty ? prizeValue : titleValue,
        description: map['description']?.toString(),
        imageUrl: (map['imageUrl'] ?? map['image'] ?? map['icon'])?.toString(),
      );
    }
    final text = raw?.toString() ?? '';
    return FursaPrizeSlotModel(
      rank: index + 1,
      title: _defaultRankLabel(index + 1),
      prize: text,
    );
  }

  static String _defaultRankLabel(int rank) {
    switch (rank) {
      case 1:
        return '1st Place';
      case 2:
        return '2nd Place';
      case 3:
        return '3rd Place';
      default:
        return '#$rank Place';
    }
  }
}

class FursaStudentRegistrationState {
  final int? registrationId;
  final bool isRegistered;
  final bool isFinalist;
  final bool isDisqualifiedFromCycle;
  final String? disqualificationReason;
  final bool hasWatchedVideo;
  final bool hasReadBrochure;
  final bool hasCompletedQnA;
  final bool hasCompletedLearning;
  final bool hasPassedQualification;
  final bool hasAttemptedQualification;
  final bool hasCompletedWeeklyFinal;
  final int totalCoins;

  const FursaStudentRegistrationState({
    this.registrationId,
    this.isRegistered = false,
    this.isFinalist = false,
    this.isDisqualifiedFromCycle = false,
    this.disqualificationReason,
    this.hasWatchedVideo = false,
    this.hasReadBrochure = false,
    this.hasCompletedQnA = false,
    this.hasCompletedLearning = false,
    this.hasPassedQualification = false,
    this.hasAttemptedQualification = false,
    this.hasCompletedWeeklyFinal = false,
    this.totalCoins = 0,
  });

  factory FursaStudentRegistrationState.fromJson(Map<String, dynamic> json) {
    final rawRegId = json['id'] ?? json['registrationId'];
    final hasWatched = _asBool(json['hasWatchedVideo']);
    final hasRead = _asBool(json['hasReadBrochure']);
    final hasQna = _asBool(json['hasCompletedQnA'] ?? json['hasCompletedQna']);
    return FursaStudentRegistrationState(
      registrationId: rawRegId != null ? _asInt(rawRegId) : null,
      isRegistered: _asBool(json['isRegistered'], rawRegId != null),
      isFinalist: _asBool(json['isFinalist']),
      isDisqualifiedFromCycle: _asBool(
        json['isDisqualifiedFromCycle'] ?? json['isDisqualified'],
      ),
      disqualificationReason: json['disqualificationReason']?.toString(),
      hasWatchedVideo: hasWatched,
      hasReadBrochure: hasRead,
      hasCompletedQnA: hasQna,
      hasCompletedLearning: _asBool(
        json['hasCompletedLearning'],
        hasWatched && hasRead,
      ),
      hasPassedQualification: _asBool(
        json['hasPassedQualification'] ?? json['isQualified'],
      ),
      hasAttemptedQualification: _asBool(
        json['hasAttemptedQualification'] ?? json['qualificationAttempted'],
      ),
      hasCompletedWeeklyFinal: _asBool(
        json['hasCompletedWeeklyFinal'] ?? json['weeklyFinalCompleted'],
      ),
      totalCoins: _asInt(
        json['totalCoins'] ?? json['coinsEarned'] ?? json['coins'],
      ),
    );
  }
}

bool? _extractOptionalFlag(
  Map<String, dynamic> primary,
  Map<String, dynamic> secondary,
  List<String> keys,
) {
  for (final map in [primary, secondary]) {
    for (final k in keys) {
      if (!map.containsKey(k) || map[k] == null) continue;
      final val = map[k];
      if (val is Map) {
        final nested =
            val['enabled'] ??
            val['allowed'] ??
            val['canAccess'] ??
            val['active'] ??
            val['visible'];
        if (nested != null) return _asBool(nested);
      } else {
        return _asBool(val);
      }
    }
  }
  return null;
}

class FursaStudentButtonsState {
  final bool canRegister;
  final bool canAccessLearning;
  final bool canUseQna;
  final bool canTakeQualificationQuiz;
  final bool canTakeWeeklyFinal;
  final bool? rawCanRegister;

  const FursaStudentButtonsState({
    this.canRegister = false,
    this.canAccessLearning = false,
    this.canUseQna = false,
    this.canTakeQualificationQuiz = false,
    this.canTakeWeeklyFinal = false,
    this.rawCanRegister,
  });

  factory FursaStudentButtonsState.fromJson(
    Map<String, dynamic> buttonsJson, {
    Map<String, dynamic> rootJson = const {},
    required String currentStage,
    required FursaStudentRegistrationState registration,
  }) {
    final isReg = registration.isRegistered;
    final isDisq = registration.isDisqualifiedFromCycle;

    final stageAllowsRegister =
        !isReg &&
        !isDisq &&
        (currentStage == 'REGISTRATION' ||
            currentStage == 'LEARNING_PHASE' ||
            currentStage == 'ACTIVE' ||
            currentStage == 'ONGOING');
    final stageAllowsLearning =
        isReg &&
        !isDisq &&
        (currentStage == 'LEARNING_PHASE' ||
            currentStage == 'POST_QUALIFICATION_LEARNING' ||
            currentStage == 'ACTIVE' ||
            currentStage == 'ONGOING');
    final stageAllowsQualQuiz =
        isReg &&
        !isDisq &&
        !registration.hasAttemptedQualification &&
        !registration.hasPassedQualification &&
        currentStage == 'QUALIFICATION_QUIZ';
    final stageAllowsFinal =
        isReg &&
        !isDisq &&
        (registration.isFinalist || registration.hasPassedQualification) &&
        !registration.hasCompletedWeeklyFinal &&
        currentStage == 'WEEKLY_FINAL';

    final parsedRegister = _extractOptionalFlag(buttonsJson, rootJson, const [
      'canRegister',
      'register',
      'isRegistrationOpen',
      'allowRegistration',
      'showRegister',
      'canRegisterNow',
    ]);
    final parsedLearning = _extractOptionalFlag(buttonsJson, rootJson, const [
      'canAccessLearning',
      'accessLearning',
      'learning',
      'canWatchVideo',
      'canReadBrochure',
      'isLearningOpen',
    ]);
    final parsedQna = _extractOptionalFlag(buttonsJson, rootJson, const [
      'canUseQna',
      'canUseQnA',
      'useQna',
      'qna',
      'canAskQna',
      'isQnaOpen',
    ]);
    final parsedQual = _extractOptionalFlag(buttonsJson, rootJson, const [
      'canTakeQualificationQuiz',
      'takeQualificationQuiz',
      'qualificationQuiz',
      'canStartQualificationQuiz',
    ]);
    final parsedFinal = _extractOptionalFlag(buttonsJson, rootJson, const [
      'canTakeWeeklyFinal',
      'canTakeWeeklyFinalQuiz',
      'takeWeeklyFinal',
      'weeklyFinal',
      'canStartWeeklyFinal',
    ]);

    return FursaStudentButtonsState(
      canRegister: parsedRegister ?? stageAllowsRegister,
      canAccessLearning: parsedLearning ?? stageAllowsLearning,
      canUseQna: parsedQna ?? stageAllowsLearning,
      canTakeQualificationQuiz: parsedQual ?? stageAllowsQualQuiz,
      canTakeWeeklyFinal: parsedFinal ?? stageAllowsFinal,
      rawCanRegister: parsedRegister,
    );
  }
}

/// Authoritative Student State Matrix returned by GET /competitions/:id/student-state
class FursaStudentStateModel {
  final int competitionId;
  final String currentStage;
  final FursaScheduleModel schedule;
  final FursaParticipationGuidanceModel participationGuidance;
  final List<FursaPrizeSlotModel> prizes;
  final FursaStudentRegistrationState registration;
  final FursaStudentButtonsState buttons;
  final bool isQnaCleared;
  final int reachCount;
  final Map<String, dynamic> rawCompetition;

  const FursaStudentStateModel({
    required this.competitionId,
    required this.currentStage,
    required this.schedule,
    required this.participationGuidance,
    required this.prizes,
    required this.registration,
    required this.buttons,
    this.isQnaCleared = false,
    this.reachCount = 0,
    this.rawCompetition = const {},
  });

  factory FursaStudentStateModel.fromJson(
    Map<String, dynamic> rawJson, {
    int fallbackCompetitionId = 0,
    String fallbackStage = '',
  }) {
    final json = rawJson['studentState'] is Map
        ? _asMap(rawJson['studentState'])
        : (rawJson['state'] is Map ? _asMap(rawJson['state']) : rawJson);
    final compMap = _asMap(json['competition']);
    final rawPrizes =
        (json['prizes'] as List?) ?? (compMap['prizes'] as List?) ?? const [];
    final parsedPrizes = <FursaPrizeSlotModel>[];
    for (int i = 0; i < rawPrizes.length; i++) {
      parsedPrizes.add(FursaPrizeSlotModel.fromDynamic(rawPrizes[i], i));
    }

    final regJson = _asMap(json['registration']);
    final registration = json['registration'] == null
        ? FursaStudentRegistrationState(
            isRegistered: _asBool(
              json['isRegistered'] ?? compMap['isRegistered'],
              false,
            ),
          )
        : FursaStudentRegistrationState.fromJson(regJson);

    final resolvedStage =
        (json['currentStage'] ??
                json['currentstage'] ??
                compMap['currentStage'] ??
                compMap['currentstage'] ??
                json['stage'] ??
                json['lifecycleStage'] ??
                json['status'] ??
                compMap['status'] ??
                (fallbackStage.isNotEmpty ? fallbackStage : 'REGISTRATION'))
            .toString()
            .trim()
            .toUpperCase();

    final buttonsMap = _asMap(
      json['buttons'] ??
          json['actions'] ??
          json['permissions'] ??
          json['uiState'],
    );

    return FursaStudentStateModel(
      competitionId: _asInt(
        json['competitionId'] ?? compMap['id'] ?? json['id'],
        fallbackCompetitionId,
      ),
      currentStage: resolvedStage,
      schedule: FursaScheduleModel.fromJson(
        _asMap(json['schedule'] ?? compMap['schedule']),
      ),
      participationGuidance: FursaParticipationGuidanceModel.fromJson(
        _asMap(
          json['participationGuidance'] ?? compMap['participationGuidance'],
        ),
      ),
      prizes: parsedPrizes,
      registration: registration,
      buttons: FursaStudentButtonsState.fromJson(
        buttonsMap,
        rootJson: json,
        currentStage: resolvedStage,
        registration: registration,
      ),
      isQnaCleared: _asBool(
        json['isQnaCleared'] ?? compMap['isQnaCleared'],
      ),
      reachCount: _asInt(json['reachCount'] ?? compMap['reachCount']),
      rawCompetition: compMap,
    );
  }

  /// True when a future registrationStart timestamp exists and has not arrived yet.
  bool get isBeforeRegistrationStart {
    final start = schedule.registrationStart;
    if (start == null) return false;
    return DateTime.now().toUtc().isBefore(start.toUtc());
  }

  /// True when explicit registration/learning end timestamps exist and have all passed.
  bool get isAfterRegistrationClose {
    final closeAt = schedule.learningEnd ?? schedule.registrationEnd;
    if (closeAt == null) return false;
    return DateTime.now().toUtc().isAfter(closeAt.toUtc());
  }

  /// Reconciled registration availability that prevents contradictory
  /// "Registration Open" badge + "Closed" button states on legacy or free-plan accounts.
  bool get effectiveCanRegister {
    if (registration.isRegistered || registration.isDisqualifiedFromCycle) {
      return false;
    }
    if (buttons.canRegister) return true;
    final inRegOrLearningStage =
        currentStage == 'REGISTRATION' ||
        currentStage == 'LEARNING_PHASE' ||
        currentStage == 'ACTIVE' ||
        currentStage == 'ONGOING';
    if (inRegOrLearningStage &&
        !isBeforeRegistrationStart &&
        !isAfterRegistrationClose) {
      return true;
    }
    return false;
  }

  bool get isPostQualificationNonQualifier =>
      currentStage == 'POST_QUALIFICATION_LEARNING' &&
      registration.isRegistered &&
      !registration.hasPassedQualification &&
      !registration.isFinalist;

  String get stageLabel {
    if ((currentStage == 'REGISTRATION' || currentStage == 'DRAFT') &&
        isBeforeRegistrationStart &&
        !buttons.canRegister) {
      return 'Upcoming (Opens Soon)';
    }
    if (currentStage == 'REGISTRATION' &&
        isAfterRegistrationClose &&
        !buttons.canRegister) {
      return 'Registration Closed';
    }
    switch (currentStage) {
      case 'DRAFT':
      case 'UPCOMING':
        return 'Upcoming';
      case 'REGISTRATION':
        return 'Registration Open';
      case 'LEARNING_PHASE':
        return 'Learning Phase';
      case 'QUALIFICATION_QUIZ':
        return 'Qualification Quiz';
      case 'POST_QUALIFICATION_LEARNING':
        return 'Post-Qualification Prep';
      case 'WEEKLY_FINAL':
        return 'Weekly Final Live';
      case 'COMPLETED':
        return 'Competition Completed';
      case 'CANCELLED':
        return 'Competition Cancelled';
      default:
        return currentStage.replaceAll('_', ' ');
    }
  }
}

/// Content Engagement Models (VIDEO | BROCHURE)
class FursaContentSummaryModel {
  final String targetType;
  final int likeCount;
  final int commentCount;
  final int shareCount;
  final bool myLike;

  const FursaContentSummaryModel({
    required this.targetType,
    this.likeCount = 0,
    this.commentCount = 0,
    this.shareCount = 0,
    this.myLike = false,
  });

  factory FursaContentSummaryModel.fromJson(
    Map<String, dynamic> json,
    String fallbackTargetType,
  ) {
    return FursaContentSummaryModel(
      targetType: (json['targetType'] ?? fallbackTargetType).toString(),
      likeCount: _asInt(json['likeCount'] ?? json['likes'] ?? json['likesCount']),
      commentCount: _asInt(
        json['commentCount'] ?? json['comments'] ?? json['commentsCount'],
      ),
      shareCount: _asInt(
        json['shareCount'] ?? json['shares'] ?? json['sharesCount'],
      ),
      myLike: _asBool(json['myLike'] ?? json['isLiked'] ?? json['likedByMe']),
    );
  }

  FursaContentSummaryModel copyWith({
    int? likeCount,
    int? commentCount,
    int? shareCount,
    bool? myLike,
  }) {
    return FursaContentSummaryModel(
      targetType: targetType,
      likeCount: likeCount ?? this.likeCount,
      commentCount: commentCount ?? this.commentCount,
      shareCount: shareCount ?? this.shareCount,
      myLike: myLike ?? this.myLike,
    );
  }
}

class FursaContentCommentModel {
  final String id;
  final int? userId;
  final String authorName;
  final String authorAvatar;
  final String? authorUniversity;
  final String commentText;
  final String? replyToCommentId;
  final DateTime? createdAt;
  final List<FursaContentCommentModel> replies;

  const FursaContentCommentModel({
    required this.id,
    this.userId,
    required this.authorName,
    this.authorAvatar = '',
    this.authorUniversity,
    required this.commentText,
    this.replyToCommentId,
    this.createdAt,
    this.replies = const [],
  });

  factory FursaContentCommentModel.fromJson(Map<String, dynamic> json) {
    final user = _asMap(json['user'] ?? json['author']);
    final profile = _asMap(user['profile']);
    final rawReplies = json['replies'] as List? ?? const [];

    return FursaContentCommentModel(
      id: (json['id'] ?? '').toString(),
      userId: user['id'] != null
          ? _asInt(user['id'])
          : (json['userId'] != null ? _asInt(json['userId']) : null),
      authorName:
          (json['authorName'] ??
                  json['fullName'] ??
                  profile['fullName'] ??
                  user['fullName'] ??
                  user['name'] ??
                  user['username'] ??
                  'Student')
              .toString(),
      authorAvatar:
          (json['authorAvatar'] ??
                  profile['profilePicture'] ??
                  user['profilePicture'] ??
                  user['avatar'] ??
                  '')
              .toString(),
      authorUniversity:
          (json['university'] ?? profile['university'] ?? user['university'])
              ?.toString(),
      commentText:
          (json['commentText'] ?? json['content'] ?? json['text'] ?? '')
              .toString(),
      replyToCommentId: json['replyToCommentId']?.toString(),
      createdAt: _asDateTime(json['createdAt']),
      replies: rawReplies
          .whereType<Map>()
          .map((e) => FursaContentCommentModel.fromJson(_asMap(e)))
          .toList(),
    );
  }
}

/// 1-on-1 Private Q&A Thread & Message Models (Student <-> Pro-Partner)
class FursaQnaThreadModel {
  final String id;
  final int competitionId;
  final int studentId;
  final int? proPartnerId;
  final String studentName;
  final String studentAvatar;
  final String? studentUniversity;
  final String proPartnerName;
  final String proPartnerAvatar;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool isQnaCleared;

  const FursaQnaThreadModel({
    required this.id,
    required this.competitionId,
    required this.studentId,
    this.proPartnerId,
    this.studentName = 'Student',
    this.studentAvatar = '',
    this.studentUniversity,
    this.proPartnerName = 'Pro-Partner',
    this.proPartnerAvatar = '',
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.isQnaCleared = false,
  });

  factory FursaQnaThreadModel.fromJson(Map<String, dynamic> json) {
    final student = _asMap(json['student']);
    final studentProfile = _asMap(student['profile']);
    final partner = _asMap(json['proPartner'] ?? json['partner']);
    final partnerProfile = _asMap(partner['profile']);
    final lastMsgObj = json['lastMessage'];

    String? parsedLastMsg;
    DateTime? parsedLastAt = _asDateTime(
      json['lastMessageAt'] ?? json['updatedAt'] ?? json['createdAt'],
    );
    if (lastMsgObj is Map) {
      parsedLastMsg = (lastMsgObj['content'] ?? lastMsgObj['text'])?.toString();
      parsedLastAt =
          _asDateTime(lastMsgObj['createdAt']) ?? parsedLastAt;
    } else if (lastMsgObj is String) {
      parsedLastMsg = lastMsgObj;
    }

    return FursaQnaThreadModel(
      id: (json['id'] ?? json['threadId'] ?? '').toString(),
      competitionId: _asInt(json['competitionId']),
      studentId: _asInt(json['studentId'] ?? student['id']),
      proPartnerId: json['proPartnerId'] != null
          ? _asInt(json['proPartnerId'])
          : (partner['id'] != null ? _asInt(partner['id']) : null),
      studentName:
          (json['studentName'] ??
                  studentProfile['fullName'] ??
                  student['fullName'] ??
                  student['name'] ??
                  student['username'] ??
                  'Student')
              .toString(),
      studentAvatar:
          (json['studentAvatar'] ??
                  studentProfile['profilePicture'] ??
                  student['profilePicture'] ??
                  student['avatar'] ??
                  '')
              .toString(),
      studentUniversity:
          (json['studentUniversity'] ??
                  studentProfile['university'] ??
                  student['university'])
              ?.toString(),
      proPartnerName:
          (json['proPartnerName'] ??
                  partnerProfile['companyName'] ??
                  partnerProfile['fullName'] ??
                  partner['companyName'] ??
                  partner['fullName'] ??
                  partner['name'] ??
                  'Pro-Partner')
              .toString(),
      proPartnerAvatar:
          (json['proPartnerAvatar'] ??
                  partnerProfile['profilePicture'] ??
                  partnerProfile['logo'] ??
                  partner['profilePicture'] ??
                  partner['logo'] ??
                  '')
              .toString(),
      lastMessage: parsedLastMsg,
      lastMessageAt: parsedLastAt,
      unreadCount: _asInt(json['unreadCount']),
      isQnaCleared: _asBool(json['isQnaCleared']),
    );
  }
}

class FursaQnaMessageModel {
  final String id;
  final String threadId;
  final int senderId;
  final String senderRole;
  final String senderName;
  final String senderAvatar;
  final String content;
  final String? replyToMessageId;
  final String? replyPreviewText;
  final String? replyPreviewSender;
  final DateTime? createdAt;

  const FursaQnaMessageModel({
    required this.id,
    required this.threadId,
    required this.senderId,
    this.senderRole = '',
    this.senderName = '',
    this.senderAvatar = '',
    required this.content,
    this.replyToMessageId,
    this.replyPreviewText,
    this.replyPreviewSender,
    this.createdAt,
  });

  factory FursaQnaMessageModel.fromJson(Map<String, dynamic> json) {
    final sender = _asMap(json['sender'] ?? json['user']);
    final senderProfile = _asMap(sender['profile']);
    final replyTo = _asMap(json['replyToMessage'] ?? json['replyTo']);
    final replySender = _asMap(replyTo['sender'] ?? replyTo['user']);
    final replySenderProfile = _asMap(replySender['profile']);

    return FursaQnaMessageModel(
      id: (json['id'] ?? '').toString(),
      threadId: (json['threadId'] ?? '').toString(),
      senderId: _asInt(json['senderId'] ?? sender['id']),
      senderRole: (json['senderRole'] ?? sender['role'] ?? '').toString(),
      senderName:
          (json['senderName'] ??
                  senderProfile['companyName'] ??
                  senderProfile['fullName'] ??
                  sender['fullName'] ??
                  sender['name'] ??
                  sender['username'] ??
                  '')
              .toString(),
      senderAvatar:
          (json['senderAvatar'] ??
                  senderProfile['profilePicture'] ??
                  sender['profilePicture'] ??
                  sender['avatar'] ??
                  '')
              .toString(),
      content: (json['content'] ?? json['message'] ?? json['text'] ?? '')
          .toString(),
      replyToMessageId:
          (json['replyToMessageId'] ?? replyTo['id'])?.toString(),
      replyPreviewText:
          (replyTo['content'] ?? json['replyPreviewText'])?.toString(),
      replyPreviewSender:
          (replySenderProfile['fullName'] ??
                  replySender['fullName'] ??
                  replySender['name'])
              ?.toString(),
      createdAt: _asDateTime(json['createdAt']),
    );
  }
}

/// Server-Timed Cheat-Proof Quiz Session returned by POST /quiz-results/start
class FursaQuizSessionModel {
  final String attemptId;
  final bool resumed;
  final int remainingSeconds;
  final DateTime? expiresAt;
  final Map<int, String> draftAnswers;
  final List<QuizQuestionModel> questions;

  const FursaQuizSessionModel({
    required this.attemptId,
    required this.resumed,
    required this.remainingSeconds,
    this.expiresAt,
    required this.draftAnswers,
    required this.questions,
  });

  factory FursaQuizSessionModel.fromJson(Map<String, dynamic> json) {
    final rawDrafts = _asMap(json['draftAnswers']);
    final parsedDrafts = <int, String>{};
    rawDrafts.forEach((key, value) {
      final qId = int.tryParse(key.toString());
      final ans = value?.toString().trim().toUpperCase() ?? '';
      if (qId != null && ans.isNotEmpty) {
        parsedDrafts[qId] = ans;
      }
    });

    final rawQuestions = json['questions'] as List? ?? const [];
    final questions = rawQuestions
        .whereType<Map>()
        .map((q) => QuizQuestionModel.fromJson(_asMap(q)))
        .toList();

    final expiresAt = _asDateTime(json['expiresAt']);
    int remaining = _asInt(json['remainingSeconds'], 0);
    if (remaining <= 0 && expiresAt != null) {
      final diff = expiresAt.difference(DateTime.now().toUtc()).inSeconds;
      if (diff > 0) remaining = diff;
    }

    return FursaQuizSessionModel(
      attemptId: (json['attemptId'] ?? json['id'] ?? '').toString(),
      resumed: _asBool(json['resumed']),
      remainingSeconds: remaining > 0 ? remaining : 1800,
      expiresAt: expiresAt,
      draftAnswers: parsedDrafts,
      questions: questions,
    );
  }
}

/// Pro-Partner Scoped Analytics Payload returned by GET /pro-partner/competitions/:id/analytics
class ProPartnerContentInteractionStats {
  final int likes;
  final int comments;
  final int shares;

  const ProPartnerContentInteractionStats({
    this.likes = 0,
    this.comments = 0,
    this.shares = 0,
  });

  factory ProPartnerContentInteractionStats.fromJson(
    Map<String, dynamic> json,
  ) {
    return ProPartnerContentInteractionStats(
      likes: _asInt(json['likes'] ?? json['likeCount']),
      comments: _asInt(json['comments'] ?? json['commentCount']),
      shares: _asInt(json['shares'] ?? json['shareCount']),
    );
  }
}

class ProPartnerEngagementAnalytics {
  final int totalRegistrations;
  final int activeParticipants;
  final int disqualifiedCount;
  final int watchedVideoCount;
  final int readBrochureCount;
  final int completedQnaCount;
  final int completedAllLearningCount;
  final int qnaThreadCount;
  final int qnaMessageCount;
  final ProPartnerContentInteractionStats videoInteractions;
  final ProPartnerContentInteractionStats brochureInteractions;

  const ProPartnerEngagementAnalytics({
    this.totalRegistrations = 0,
    this.activeParticipants = 0,
    this.disqualifiedCount = 0,
    this.watchedVideoCount = 0,
    this.readBrochureCount = 0,
    this.completedQnaCount = 0,
    this.completedAllLearningCount = 0,
    this.qnaThreadCount = 0,
    this.qnaMessageCount = 0,
    this.videoInteractions = const ProPartnerContentInteractionStats(),
    this.brochureInteractions = const ProPartnerContentInteractionStats(),
  });

  factory ProPartnerEngagementAnalytics.fromJson(Map<String, dynamic> json) {
    final interactions = _asMap(json['contentInteractions']);
    return ProPartnerEngagementAnalytics(
      totalRegistrations: _asInt(json['totalRegistrations']),
      activeParticipants: _asInt(json['activeParticipants']),
      disqualifiedCount: _asInt(json['disqualifiedCount']),
      watchedVideoCount: _asInt(json['watchedVideoCount']),
      readBrochureCount: _asInt(json['readBrochureCount']),
      completedQnaCount: _asInt(
        json['completedQnaCount'] ?? json['completedQnACount'],
      ),
      completedAllLearningCount: _asInt(json['completedAllLearningCount']),
      qnaThreadCount: _asInt(json['qnaThreadCount']),
      qnaMessageCount: _asInt(json['qnaMessageCount']),
      videoInteractions: ProPartnerContentInteractionStats.fromJson(
        _asMap(interactions['video'] ?? interactions['VIDEO']),
      ),
      brochureInteractions: ProPartnerContentInteractionStats.fromJson(
        _asMap(interactions['brochure'] ?? interactions['BROCHURE']),
      ),
    );
  }
}

class ProPartnerQuizRoundStats {
  final int totalAttempts;
  final int passedCount;
  final int failedCount;
  final double passRate;
  final double averagePercentage;
  final int averageTimeTakenSeconds;

  const ProPartnerQuizRoundStats({
    this.totalAttempts = 0,
    this.passedCount = 0,
    this.failedCount = 0,
    this.passRate = 0.0,
    this.averagePercentage = 0.0,
    this.averageTimeTakenSeconds = 0,
  });

  factory ProPartnerQuizRoundStats.fromJson(Map<String, dynamic> json) {
    return ProPartnerQuizRoundStats(
      totalAttempts: _asInt(json['totalAttempts']),
      passedCount: _asInt(json['passedCount']),
      failedCount: _asInt(json['failedCount']),
      passRate: _asDouble(json['passRate']),
      averagePercentage: _asDouble(json['averagePercentage']),
      averageTimeTakenSeconds: _asInt(
        json['averageTimeTakenSeconds'] ?? json['averageTimeTaken'],
      ),
    );
  }
}

class ProPartnerWinnerAnalyticsItem {
  final int rank;
  final String fullName;
  final String university;
  final int coinsEarned;
  final double percentage;
  final int timeTakenSeconds;

  const ProPartnerWinnerAnalyticsItem({
    required this.rank,
    required this.fullName,
    required this.university,
    this.coinsEarned = 0,
    this.percentage = 0.0,
    this.timeTakenSeconds = 0,
  });

  factory ProPartnerWinnerAnalyticsItem.fromJson(
    Map<String, dynamic> json,
    int fallbackRank,
  ) {
    return ProPartnerWinnerAnalyticsItem(
      rank: _asInt(json['rank'], fallbackRank),
      fullName: (json['fullName'] ?? json['name'] ?? 'Student').toString(),
      university: (json['university'] ?? 'University').toString(),
      coinsEarned: _asInt(json['coinsEarned'] ?? json['coins'] ?? json['points']),
      percentage: _asDouble(json['percentage']),
      timeTakenSeconds: _asInt(
        json['timeTakenSeconds'] ?? json['timeTaken'],
      ),
    );
  }
}

class ProPartnerUniversityBreakdownItem {
  final String university;
  final int registrations;
  final int learningCompletions;
  final int qualifiers;
  final int finalists;

  const ProPartnerUniversityBreakdownItem({
    required this.university,
    this.registrations = 0,
    this.learningCompletions = 0,
    this.qualifiers = 0,
    this.finalists = 0,
  });

  factory ProPartnerUniversityBreakdownItem.fromJson(
    Map<String, dynamic> json,
  ) {
    return ProPartnerUniversityBreakdownItem(
      university:
          (json['university'] ?? json['schoolName'] ?? json['name'] ?? 'Unknown')
              .toString(),
      registrations: _asInt(
        json['registrations'] ?? json['registrationCount'] ?? json['totalRegistrations'],
      ),
      learningCompletions: _asInt(
        json['learningCompletions'] ?? json['completedLearningCount'],
      ),
      qualifiers: _asInt(json['qualifiers'] ?? json['qualifiedCount']),
      finalists: _asInt(json['finalists'] ?? json['finalistCount']),
    );
  }
}

class ProPartnerCompetitionAnalyticsModel {
  final int competitionId;
  final String competitionName;
  final String overview;
  final String currentStage;
  final int reachCount;
  final bool isQnaCleared;
  final FursaScheduleModel schedule;
  final List<FursaPrizeSlotModel> prizes;
  final ProPartnerEngagementAnalytics engagement;
  final int finalistCount;
  final ProPartnerQuizRoundStats qualificationQuiz;
  final ProPartnerQuizRoundStats weeklyFinalQuiz;
  final List<ProPartnerWinnerAnalyticsItem> top3Winners;
  final List<ProPartnerUniversityBreakdownItem> universityBreakdown;
  final Map<String, dynamic> rawCompetition;

  const ProPartnerCompetitionAnalyticsModel({
    required this.competitionId,
    required this.competitionName,
    this.overview = '',
    this.currentStage = '',
    this.reachCount = 0,
    this.isQnaCleared = false,
    required this.schedule,
    this.prizes = const [],
    required this.engagement,
    this.finalistCount = 0,
    required this.qualificationQuiz,
    required this.weeklyFinalQuiz,
    this.top3Winners = const [],
    this.universityBreakdown = const [],
    this.rawCompetition = const {},
  });

  factory ProPartnerCompetitionAnalyticsModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final comp = _asMap(json['competition']);
    final quizPart = _asMap(json['quizParticipation']);

    final rawPrizes = (comp['prizes'] as List?) ?? (json['prizes'] as List?) ?? const [];
    final parsedPrizes = <FursaPrizeSlotModel>[];
    for (int i = 0; i < rawPrizes.length; i++) {
      parsedPrizes.add(FursaPrizeSlotModel.fromDynamic(rawPrizes[i], i));
    }

    final rawWinners = json['top3Winners'] as List? ?? const [];
    final winners = <ProPartnerWinnerAnalyticsItem>[];
    for (int i = 0; i < rawWinners.length; i++) {
      if (rawWinners[i] is Map) {
        winners.add(
          ProPartnerWinnerAnalyticsItem.fromJson(_asMap(rawWinners[i]), i + 1),
        );
      }
    }

    final rawUnis = json['universityBreakdown'] as List? ?? const [];
    final unis = rawUnis
        .whereType<Map>()
        .map((u) => ProPartnerUniversityBreakdownItem.fromJson(_asMap(u)))
        .toList();

    return ProPartnerCompetitionAnalyticsModel(
      competitionId: _asInt(comp['id'] ?? json['competitionId']),
      competitionName:
          (comp['competitionName'] ?? comp['title'] ?? 'Competition')
              .toString(),
      overview:
          (comp['overview'] ??
                  comp['competitionGuidelines'] ??
                  comp['brandSlogan'] ??
                  '')
              .toString(),
      currentStage:
          (comp['currentStage'] ?? json['currentStage'] ?? '').toString(),
      reachCount: _asInt(comp['reachCount'] ?? json['reachCount']),
      isQnaCleared: _asBool(comp['isQnaCleared'] ?? json['isQnaCleared']),
      schedule: FursaScheduleModel.fromJson(
        _asMap(comp['schedule'] ?? json['schedule']),
      ),
      prizes: parsedPrizes,
      engagement: ProPartnerEngagementAnalytics.fromJson(
        _asMap(json['engagement']),
      ),
      finalistCount: _asInt(quizPart['finalistCount'] ?? comp['finalistCount']),
      qualificationQuiz: ProPartnerQuizRoundStats.fromJson(
        _asMap(quizPart['qualification']),
      ),
      weeklyFinalQuiz: ProPartnerQuizRoundStats.fromJson(
        _asMap(quizPart['weeklyFinal']),
      ),
      top3Winners: winners,
      universityBreakdown: unis,
      rawCompetition: comp,
    );
  }
}
