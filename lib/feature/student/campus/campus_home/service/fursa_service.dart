import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:http/http.dart' as http;
import 'package:msollaally/core/services/end_points.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';
import 'package:msollaally/core/services/subscription_plan_service.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/fursa_integration_models.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/student_campus_fursa_zone_model.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/leaderboard_model.dart';
import 'package:msollaally/feature/student/campus/campus_home/widgets/dialog_boxes/controller/dialogbox_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/quiz_question_model.dart';

class FursaService {
  String? lastErrorMessage;

  Future<Map<String, String>> _headers({bool jsonContent = false}) async {
    final token = await SharedPreferenceHelper().getAccessToken();
    return {
      'accept': 'application/json',
      if (jsonContent) 'Content-Type': 'application/json',
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  String _extractErrorMessage(http.Response response, String fallback) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) {
        final msg = decoded['message'];
        if (msg is List && msg.isNotEmpty) {
          return msg.map((e) => e.toString()).join('\n');
        }
        if (msg != null && msg.toString().trim().isNotEmpty) {
          return msg.toString();
        }
        if (decoded['error'] != null) {
          return decoded['error'].toString();
        }
      }
    } catch (_) {}
    return fallback;
  }

  Map<String, dynamic> _unwrapMap(dynamic body) {
    if (body is Map<String, dynamic>) {
      if (body['data'] is Map<String, dynamic>) {
        return body['data'] as Map<String, dynamic>;
      }
      if (body['data'] is Map) {
        return Map<String, dynamic>.from(body['data'] as Map);
      }
      return body;
    }
    if (body is Map) {
      return _unwrapMap(Map<String, dynamic>.from(body));
    }
    return <String, dynamic>{};
  }

  List<dynamic> _unwrapList(dynamic body, {List<String> keys = const ['data', 'items', 'threads', 'messages', 'comments', 'competitions']}) {
    if (body is List) return body;
    if (body is Map) {
      for (final key in keys) {
        final v = body[key];
        if (v is List) return v;
        if (v is Map) {
          for (final nestedKey in keys) {
            if (v[nestedKey] is List) return v[nestedKey] as List;
          }
        }
      }
    }
    return const [];
  }

  Future<List<FursaTask>> fetchFursaTasks() async {
    try {
      final response = await http.get(
        Uri.parse(Urls.getAllCampaigns(page: 1, limit: 20)),
        headers: await _headers(),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        final List<dynamic> data = body['data'] ?? [];
        return data.map((e) => FursaTask.fromJson(e)).toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  /// GET /competitions/active
  Future<List<CompetitionModel>> fetchCompetitions() async {
    try {
      final response = await http.get(
        Uri.parse(Urls.getActiveCompetitions),
        headers: await _headers(),
      );

      debugPrint('🔍 DEBUG: fetchCompetitions status: ${response.statusCode}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        final List<dynamic> data = body is List
            ? body
            : (body is Map
                  ? (body['data'] is List
                        ? body['data']
                        : (body['competitions'] is List
                              ? body['competitions']
                              : [body]))
                  : []);
        return data
            .whereType<Map>()
            .map((e) => CompetitionModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }

      return [];
    } catch (e) {
      debugPrint('🔍 DEBUG: Error in fetchCompetitions: $e');
      return [];
    }
  }

  /// GET /competitions/:id/student-state (Authoritative UI state + increments reachCount)
  Future<FursaStudentStateModel?> fetchCompetitionStudentState(
    int competitionId, {
    String fallbackStage = '',
  }) async {
    try {
      final url = Urls.competitionStudentState(competitionId);
      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );

      debugPrint(
        '🔍 DEBUG: fetchCompetitionStudentState($competitionId) status: ${response.statusCode} body: ${response.body}',
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final map = _unwrapMap(decoded);
        return FursaStudentStateModel.fromJson(
          map,
          fallbackCompetitionId: competitionId,
          fallbackStage: fallbackStage,
        );
      }
      return null;
    } catch (e) {
      debugPrint('🔍 DEBUG: Error in fetchCompetitionStudentState: $e');
      return null;
    }
  }

  Future<CompetitionModel?> fetchCompetitionById(int id) async {
    try {
      final url = Urls.getCompetitionById(id);
      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        final data = _unwrapMap(body);
        if (data.isNotEmpty) {
          return CompetitionModel.fromJson(data);
        }
      }
      return null;
    } catch (e) {
      debugPrint('🔍 DEBUG: Error in fetchCompetitionById: $e');
      return null;
    }
  }

  Future<List<WinnerModel>> fetchWinners({
    required int competitionId,
    required bool isWeekly,
  }) async {
    try {
      final url = isWeekly
          ? Urls.thisWeekWinners(competitionId)
          : Urls.lastWeekWinners(competitionId);

      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        final List<dynamic> data = (body is Map && body.containsKey('winners'))
            ? body['winners']
            : (body is Map && body.containsKey('data'))
            ? body['data']
            : (body is List ? body : []);
        return data
            .whereType<Map>()
            .map((e) => WinnerModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('🔍 DEBUG: Error fetching winners: $e');
      return [];
    }
  }

  Future<List<TopSchoolModel>> fetchTopSchools(int competitionId) async {
    try {
      final url = Urls.topSchools(competitionId);
      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        final List<dynamic> data =
            (body is Map && body.containsKey('topSchools'))
            ? body['topSchools']
            : (body is Map && body.containsKey('data'))
            ? body['data']
            : (body is List ? body : []);
        return data
            .whereType<Map>()
            .map((e) => TopSchoolModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      return [];
    } catch (e) {
      debugPrint('🔍 DEBUG: Error fetching top schools: $e');
      return [];
    }
  }

  /// GET /quiz-results/leaderboard/:competitionId?quizType=WEEKLY_FINAL&limit=50
  Future<List<StudentCampusLeaderboardModel>> fetchCompetitionLeaderboard({
    required int competitionId,
    String quizType = 'WEEKLY_FINAL',
    int limit = 50,
  }) async {
    try {
      final url = Urls.getLeaderboard(
        competitionId: competitionId,
        quizType: quizType,
        limit: limit,
      );

      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        final data = _unwrapList(body, keys: ['data', 'leaderboard', 'results', 'items']);

        int currentRank = 1;
        return data.whereType<Map>().map((e) {
          final model = StudentCampusLeaderboardModel.fromJson(
            Map<String, dynamic>.from(e),
          );
          final rankValue = model.rank > 0 ? model.rank : currentRank;
          currentRank++;
          return model.copyWith(rank: rankValue);
        }).toList();
      }
      return [];
    } catch (e) {
      debugPrint('🔍 DEBUG: Error fetching competition leaderboard: $e');
      return [];
    }
  }

  Future<List<StudentCampusLeaderboardModel>> fetchLeaderboard({
    required int competitionId,
    required bool isWeekly,
  }) async {
    return fetchCompetitionLeaderboard(
      competitionId: competitionId,
      quizType: isWeekly ? 'WEEKLY_FINAL' : 'QUALIFICATION',
      limit: 50,
    );
  }

  Future<StudentCampusLeaderboardModel?> fetchUserRank({
    required int userId,
    required int competitionId,
    required bool isWeekly,
  }) async {
    try {
      final filter = isWeekly ? 'weekly' : 'all-time';
      final url = Urls.getUserRank(
        userId: userId,
        competitionId: competitionId,
        filter: filter,
      );

      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        return StudentCampusLeaderboardModel.fromJson(_unwrapMap(body));
      }
      return null;
    } catch (e) {
      debugPrint('🔍 DEBUG: Error fetching user rank: $e');
      return null;
    }
  }

  Future<bool> trackTaskAction(int campaignId, String action) async {
    try {
      String url;
      if (action == 'view') {
        url = Urls.countCampaignViews(campaignId);
      } else if (action == 'impression') {
        url = Urls.countCampaignImpressions(campaignId);
      } else {
        return false;
      }

      final response = await http.post(
        Uri.parse(url),
        headers: await _headers(),
      );

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  /// POST /registrations (Allowed during REGISTRATION or LEARNING_PHASE)
  Future<bool> registerCompetition({
    required int competitionId,
    UserRegistrationData? data,
  }) async {
    lastErrorMessage = null;
    final planService = SubscriptionPlanService.instance;
    if (!planService.guardPermission(
      allowed: planService.canRegisterFursaZone,
      featureKey: 'registerFursaZone',
      message:
          'Your current plan does not allow access to Fursa Zone registration. Please upgrade to Premium.',
    )) {
      lastErrorMessage = 'Upgrade required to register for Fursa Zone.';
      return false;
    }

    try {
      final body = <String, dynamic>{
        'competitionId': competitionId,
        if (data != null && data.fullName.trim().isNotEmpty)
          'fullName': data.fullName.trim(),
        if (data != null && data.email.trim().isNotEmpty)
          'email': data.email.trim(),
        if (data != null && data.studentId.trim().isNotEmpty)
          'studentId': data.studentId.trim(),
        if (data != null && data.university.trim().isNotEmpty)
          'university': data.university.trim(),
        if (data != null && data.program.trim().isNotEmpty)
          'programm': data.program.trim(),
      };

      final response = await http.post(
        Uri.parse(Urls.registrations),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        lastErrorMessage = _extractErrorMessage(
          response,
          'Registration failed. Please check the competition schedule.',
        );
        return false;
      }
    } catch (e) {
      lastErrorMessage = 'Network error while registering.';
      debugPrint('registerCompetition error: $e');
      return false;
    }
  }

  /// POST /learning-progress/record
  /// activityType: VIDEO_WATCHED | BROCHURE_READ | QNA_COMPLETED
  Future<bool> recordLearningProgress({
    required dynamic competitionId,
    required String activityType,
    required int timeSpent,
  }) async {
    try {
      final normalizedType = switch (activityType.trim().toUpperCase()) {
        'VIDEO' || 'VIDEO_WATCHED' => 'VIDEO_WATCHED',
        'BROCHURE' || 'BROCHURE_READ' => 'BROCHURE_READ',
        'QNA' || 'CHAT' || 'QNA_COMPLETED' => 'QNA_COMPLETED',
        _ => activityType.trim().toUpperCase(),
      };

      final parsedCompId = competitionId is int
          ? competitionId
          : int.tryParse('$competitionId') ?? competitionId;

      final body = {
        'competitionId': parsedCompId,
        'activityType': normalizedType,
        'timeSpent': timeSpent,
      };

      final response = await http.post(
        Uri.parse(Urls.recordLearningProgress),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('🔍 DEBUG: Error in recordLearningProgress: $e');
      return false;
    }
  }

  // ===========================================================================
  // Social Engagement on Video & Brochure (targetType: VIDEO | BROCHURE)
  // ===========================================================================

  Future<FursaContentSummaryModel> fetchContentSummary({
    required int competitionId,
    required String targetType,
  }) async {
    try {
      final response = await http.get(
        Uri.parse(Urls.competitionContentSummary(competitionId, targetType)),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        return FursaContentSummaryModel.fromJson(
          _unwrapMap(decoded),
          targetType,
        );
      }
    } catch (e) {
      debugPrint('Error in fetchContentSummary: $e');
    }
    return FursaContentSummaryModel(targetType: targetType);
  }

  Future<FursaContentSummaryModel?> toggleContentLike({
    required int competitionId,
    required String targetType,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(Urls.competitionContentLike(competitionId)),
        headers: await _headers(jsonContent: true),
        body: jsonEncode({'targetType': targetType}),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final map = _unwrapMap(decoded);
        if (map.containsKey('likeCount') ||
            map.containsKey('likes') ||
            map.containsKey('myLike') ||
            map.containsKey('liked')) {
          return FursaContentSummaryModel(
            targetType: targetType,
            likeCount: map['likeCount'] is int
                ? map['likeCount'] as int
                : int.tryParse('${map['likeCount'] ?? map['likes'] ?? 0}') ?? 0,
            commentCount: map['commentCount'] is int
                ? map['commentCount'] as int
                : int.tryParse('${map['commentCount'] ?? 0}') ?? 0,
            shareCount: map['shareCount'] is int
                ? map['shareCount'] as int
                : int.tryParse('${map['shareCount'] ?? 0}') ?? 0,
            myLike:
                (map['myLike'] ?? map['liked'] ?? map['isLiked']) == true,
          );
        }
        return fetchContentSummary(
          competitionId: competitionId,
          targetType: targetType,
        );
      }
    } catch (e) {
      debugPrint('Error in toggleContentLike: $e');
    }
    return null;
  }

  Future<List<FursaContentCommentModel>> fetchContentComments({
    required int competitionId,
    required String targetType,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await http.get(
        Uri.parse(
          Urls.competitionContentComments(
            competitionId,
            targetType: targetType,
            page: page,
            limit: limit,
          ),
        ),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final list = _unwrapList(decoded, keys: ['comments', 'data', 'items']);
        return list
            .whereType<Map>()
            .map(
              (e) => FursaContentCommentModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
      }
    } catch (e) {
      debugPrint('Error in fetchContentComments: $e');
    }
    return [];
  }

  Future<({bool success, String? message, FursaContentCommentModel? comment})>
  postContentComment({
    required int competitionId,
    required String targetType,
    required String commentText,
    String? replyToCommentId,
  }) async {
    try {
      final payload = <String, dynamic>{
        'targetType': targetType,
        'commentText': commentText.trim(),
        if (replyToCommentId != null && replyToCommentId.trim().isNotEmpty)
          'replyToCommentId': replyToCommentId.trim(),
      };
      final response = await http.post(
        Uri.parse(Urls.competitionContentComment(competitionId)),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(payload),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final map = _unwrapMap(decoded);
        return (
          success: true,
          message: null,
          comment: map.isNotEmpty
              ? FursaContentCommentModel.fromJson(map)
              : null,
        );
      }
      return (
        success: false,
        message: _extractErrorMessage(
          response,
          'Unable to post comment. Please avoid restricted content.',
        ),
        comment: null,
      );
    } catch (e) {
      return (
        success: false,
        message: 'Network error while posting comment.',
        comment: null,
      );
    }
  }

  Future<bool> recordContentShare({
    required int competitionId,
    required String targetType,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(Urls.competitionContentShare(competitionId)),
        headers: await _headers(jsonContent: true),
        body: jsonEncode({'targetType': targetType}),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Error in recordContentShare: $e');
      return false;
    }
  }

  // ===========================================================================
  // Configurable Bonus Points & Friend Referrals
  // ===========================================================================

  Future<({bool success, String? message})> referFriendToCompetition({
    required int competitionId,
    required int referredUserId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(Urls.bonusRefer),
        headers: await _headers(jsonContent: true),
        body: jsonEncode({
          'competitionId': competitionId,
          'referredUserId': referredUserId,
        }),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        String msg = 'Referral recorded!';
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['message'] != null) {
            msg = decoded['message'].toString();
          }
        } catch (_) {}
        return (success: true, message: msg);
      }
      return (
        success: false,
        message: _extractErrorMessage(
          response,
          'Could not refer this user.',
        ),
      );
    } catch (e) {
      return (success: false, message: 'Network error while sending referral.');
    }
  }

  Future<bool> claimBonusPoints({
    required dynamic competitionId,
    required String bonusType,
    required String metadata,
  }) async {
    try {
      final body = {
        'competitionId': competitionId,
        'bonusType': bonusType,
        'metadata': metadata,
      };

      final response = await http.post(
        Uri.parse(Urls.claimBonus),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );

      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('🔍 DEBUG: Error in claimBonus: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>?> fetchLearningProgress(
    int registrationId,
  ) async {
    try {
      final url = Urls.getLearningProgress(registrationId);
      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = jsonDecode(response.body);
        return _unwrapMap(body);
      }
      return null;
    } catch (e) {
      debugPrint('🔍 DEBUG: Error in fetchLearningProgress: $e');
      return null;
    }
  }

  Future<bool> addLearningCoins({
    required int competitionId,
    required int coins,
  }) async {
    try {
      final body = {'competitionId': competitionId, 'coins': coins};
      final response = await http.post(
        Uri.parse(Urls.addLearningCoins),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  Future<bool> addQuizCoins({
    required int userId,
    required int competitionId,
    required int coins,
  }) async {
    try {
      final body = {
        'userId': userId,
        'competitionId': competitionId,
        'coins': coins,
      };
      final response = await http.post(
        Uri.parse(Urls.addQuizCoins),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  Future<bool> updateQualificationQuizResult({
    required int userId,
    required int competitionId,
    required bool passed,
    required int score,
  }) async {
    try {
      final body = {
        'userId': userId,
        'competitionId': competitionId,
        'passed': passed,
        'score': score,
      };
      final response = await http.post(
        Uri.parse(Urls.updateQualification),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> fetchBonusStatus(int competitionId) async {
    try {
      final url = Urls.getBonusStatus(competitionId);
      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        return _unwrapMap(decoded);
      }
      return null;
    } catch (e) {
      debugPrint('🔍 DEBUG: Error in fetchBonusStatus: $e');
      return null;
    }
  }

  Future<Map<String, dynamic>?> claimBonus({
    required int competitionId,
    required String bonusType,
    String? metadata,
  }) async {
    try {
      final body = {
        'competitionId': competitionId,
        'bonusType': bonusType,
        if (metadata != null) 'metadata': metadata,
      };
      final response = await http.post(
        Uri.parse(Urls.claimBonus),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return _unwrapMap(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> performBonusCheckIn(int competitionId) async {
    try {
      final body = {'competitionId': competitionId};
      final response = await http.post(
        Uri.parse(Urls.bonusCheckIn),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return _unwrapMap(jsonDecode(response.body));
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ===========================================================================
  // Private 1-on-1 Q&A Live Chat (Student <-> Pro-Partner)
  // ===========================================================================

  /// Student: GET /competitions/:id/qna/thread
  Future<({FursaQnaThreadModel? thread, String? errorMessage})>
  getOrCreateStudentQnaThread(int competitionId) async {
    try {
      final response = await http.get(
        Uri.parse(Urls.competitionStudentQnaThread(competitionId)),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final map = _unwrapMap(jsonDecode(response.body));
        return (
          thread: FursaQnaThreadModel.fromJson(map),
          errorMessage: null,
        );
      }
      return (
        thread: null,
        errorMessage: _extractErrorMessage(
          response,
          'Unable to open Q&A chat for this competition.',
        ),
      );
    } catch (e) {
      return (
        thread: null,
        errorMessage: 'Network error while opening Q&A chat.',
      );
    }
  }

  /// Pro-Partner: GET /competitions/:id/qna/threads
  Future<List<FursaQnaThreadModel>> fetchProPartnerQnaThreads(
    int competitionId,
  ) async {
    try {
      final response = await http.get(
        Uri.parse(Urls.competitionProPartnerQnaThreads(competitionId)),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final list = _unwrapList(
          jsonDecode(response.body),
          keys: ['threads', 'data', 'items'],
        );
        return list
            .whereType<Map>()
            .map(
              (e) =>
                  FursaQnaThreadModel.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList();
      }
    } catch (e) {
      debugPrint('Error in fetchProPartnerQnaThreads: $e');
    }
    return [];
  }

  /// GET /competitions/qna/threads/:threadId/messages?page=1&limit=50
  Future<List<FursaQnaMessageModel>> fetchQnaThreadMessages(
    String threadId, {
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final response = await http.get(
        Uri.parse(
          Urls.competitionQnaThreadMessages(
            threadId,
            page: page,
            limit: limit,
          ),
        ),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final list = _unwrapList(
          jsonDecode(response.body),
          keys: ['messages', 'data', 'items'],
        );
        final parsed = list
            .whereType<Map>()
            .map(
              (e) => FursaQnaMessageModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
        // Sort ascending by createdAt so chat reads top -> bottom cleanly
        parsed.sort((a, b) {
          final aTime = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bTime = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return aTime.compareTo(bTime);
        });
        return parsed;
      }
    } catch (e) {
      debugPrint('Error in fetchQnaThreadMessages: $e');
    }
    return [];
  }

  /// POST /competitions/qna/threads/:threadId/messages
  Future<({bool success, String? errorMessage, FursaQnaMessageModel? message})>
  sendQnaThreadMessage(
    String threadId, {
    required String content,
    String? replyToMessageId,
  }) async {
    try {
      final payload = <String, dynamic>{
        'content': content.trim(),
        if (replyToMessageId != null && replyToMessageId.trim().isNotEmpty)
          'replyToMessageId': replyToMessageId.trim(),
      };
      final response = await http.post(
        Uri.parse(Urls.sendCompetitionQnaMessage(threadId)),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(payload),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final map = _unwrapMap(jsonDecode(response.body));
        return (
          success: true,
          errorMessage: null,
          message: map.isNotEmpty
              ? FursaQnaMessageModel.fromJson(map)
              : null,
        );
      }
      return (
        success: false,
        errorMessage: _extractErrorMessage(
          response,
          'Message rejected. Text and emojis only — links, attachments, and abusive language are blocked.',
        ),
        message: null,
      );
    } catch (e) {
      return (
        success: false,
        errorMessage: 'Network error while sending message.',
        message: null,
      );
    }
  }

  // ===========================================================================
  // Cheat-Proof Server-Timed Quiz Flow (Qualification & Weekly Final)
  // ===========================================================================

  /// 1. POST /quiz-results/start
  Future<({FursaQuizSessionModel? session, String? errorMessage})>
  startOrResumeQuizSession({
    required int competitionId,
    required String quizType,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(Urls.startQuizAttempt),
        headers: await _headers(jsonContent: true),
        body: jsonEncode({
          'competitionId': competitionId,
          'quizType': quizType,
        }),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final map = _unwrapMap(jsonDecode(response.body));
        return (
          session: FursaQuizSessionModel.fromJson(map),
          errorMessage: null,
        );
      }
      return (
        session: null,
        errorMessage: _extractErrorMessage(
          response,
          'Unable to start quiz session.',
        ),
      );
    } catch (e) {
      return (
        session: null,
        errorMessage: 'Network error starting quiz session.',
      );
    }
  }

  /// 2. PATCH /quiz-results/attempts/:attemptId/progress
  Future<bool> saveQuizAttemptProgress({
    required String attemptId,
    required Map<int, String> draftAnswers,
  }) async {
    if (attemptId.trim().isEmpty || draftAnswers.isEmpty) return false;
    try {
      final serializedDrafts = <String, String>{};
      draftAnswers.forEach((questionId, letter) {
        serializedDrafts[questionId.toString()] = letter;
      });
      final response = await http.patch(
        Uri.parse(Urls.saveQuizAttemptProgress(attemptId)),
        headers: await _headers(jsonContent: true),
        body: jsonEncode({'draftAnswers': serializedDrafts}),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Error in saveQuizAttemptProgress: $e');
      return false;
    }
  }

  /// 3. POST /quiz-results/disqualify
  Future<bool> disqualifyQuizAttempt({
    required String attemptId,
    String reason = 'QUIZ_MINIMIZED',
  }) async {
    if (attemptId.trim().isEmpty) return false;
    try {
      final response = await http.post(
        Uri.parse(Urls.disqualifyQuizAttempt),
        headers: await _headers(jsonContent: true),
        body: jsonEncode({
          'attemptId': attemptId,
          'reason': reason,
        }),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Error in disqualifyQuizAttempt: $e');
      return false;
    }
  }

  /// 4. POST /quiz-results/submit
  Future<({bool success, Map<String, dynamic>? data, String? errorMessage})>
  submitServerTimedQuiz({
    required int competitionId,
    required String quizType,
    required String attemptId,
    required List<Map<String, dynamic>> answers,
  }) async {
    try {
      final payload = {
        'competitionId': competitionId,
        'quizType': quizType,
        'attemptId': attemptId,
        'answers': answers,
      };
      final response = await http.post(
        Uri.parse(Urls.submitQuizResult),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(payload),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        return (
          success: true,
          data: _unwrapMap(decoded),
          errorMessage: null,
        );
      }
      return (
        success: false,
        data: null,
        errorMessage: _extractErrorMessage(
          response,
          'Failed to submit quiz.',
        ),
      );
    } catch (e) {
      return (
        success: false,
        data: null,
        errorMessage: 'Network error submitting quiz.',
      );
    }
  }

  // Legacy quiz fallbacks preserved for backward compatibility
  Future<List<QuizQuestionModel>> fetchQuizQuestions({
    required int competitionId,
    required String quizType,
    required int weekNumber,
  }) async {
    try {
      final url = Urls.getQuizQuestions(
        competitionId: competitionId,
        quizType: quizType,
        weekNumber: weekNumber,
      );
      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final List<dynamic> body = jsonDecode(response.body) as List<dynamic>;
        return body.map((e) => QuizQuestionModel.fromJson(e)).toList();
      }
    } catch (e) {
      debugPrint('Error in fetchQuizQuestions fallback: $e');
    }
    return [];
  }

  Future<bool> submitQuizResult({
    required int competitionId,
    required int registrationId,
    required int userId,
    required String quizType,
    required int weekNumber,
    required List<Map<String, dynamic>> answers,
    required int timeTaken,
  }) async {
    try {
      final body = {
        'competitionId': competitionId,
        'registrationId': registrationId,
        'userId': userId,
        'quizType': quizType,
        'weekNumber': weekNumber,
        'answers': answers,
        'timeTaken': timeTaken,
      };
      final response = await http.post(
        Uri.parse(Urls.submitQuizResult),
        headers: await _headers(jsonContent: true),
        body: jsonEncode(body),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }
      if (response.statusCode == 400) {
        final msg = _extractErrorMessage(response, 'Bad Request');
        EasyLoading.showError(msg);
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // ===========================================================================
  // Pro-Partner Scoped Endpoints
  // ===========================================================================

  /// GET /pro-partner/competitions?stage=...&page=1&limit=20
  Future<({List<Map<String, dynamic>> items, bool hasMore})>
  fetchProPartnerCompetitions({
    String? stage,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final url = Urls.proPartnerCompetitions(
        stage: stage,
        page: page,
        limit: limit,
      );
      final response = await http.get(
        Uri.parse(url),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        final list = _unwrapList(
          decoded,
          keys: ['data', 'competitions', 'items'],
        );
        final items = list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();

        bool hasMore = items.length >= limit;
        if (decoded is Map) {
          final meta = decoded['meta'] ?? decoded['pagination'];
          if (meta is Map) {
            final currentPage =
                int.tryParse('${meta['page'] ?? meta['currentPage'] ?? page}') ??
                page;
            final totalPages = int.tryParse(
              '${meta['totalPages'] ?? meta['lastPage'] ?? 0}',
            );
            if (totalPages != null && totalPages > 0) {
              hasMore = currentPage < totalPages;
            }
          }
        }
        return (items: items, hasMore: hasMore);
      }
    } catch (e) {
      debugPrint('Error in fetchProPartnerCompetitions: $e');
    }
    return (items: <Map<String, dynamic>>[], hasMore: false);
  }

  /// GET /pro-partner/competitions/:id/analytics
  Future<
    ({
      ProPartnerCompetitionAnalyticsModel? analytics,
      bool isForbidden,
      String? errorMessage,
    })
  >
  fetchProPartnerAnalytics(int competitionId) async {
    try {
      final response = await http.get(
        Uri.parse(Urls.proPartnerCompetitionAnalytics(competitionId)),
        headers: await _headers(),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final decoded = jsonDecode(response.body);
        return (
          analytics: ProPartnerCompetitionAnalyticsModel.fromJson(
            _unwrapMap(decoded),
          ),
          isForbidden: false,
          errorMessage: null,
        );
      }
      if (response.statusCode == 403) {
        return (
          analytics: null,
          isForbidden: true,
          errorMessage: _extractErrorMessage(
            response,
            'Access denied: this competition belongs to another Pro-Partner.',
          ),
        );
      }
      return (
        analytics: null,
        isForbidden: false,
        errorMessage: _extractErrorMessage(
          response,
          'Failed to load competition analytics.',
        ),
      );
    } catch (e) {
      return (
        analytics: null,
        isForbidden: false,
        errorMessage: 'Network error loading analytics.',
      );
    }
  }
}
