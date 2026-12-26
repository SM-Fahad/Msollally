import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:msollaally/core/services/end_points.dart';
import 'package:msollaally/core/services/network_caller.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';
import 'package:msollaally/feature/pro_partners/fursa_zone/fusra_feed/model/pro_partners_fursa_zone_model.dart';

class ProPartnersFursaZoneController extends GetxController {
  final NetworkCaller _networkCaller = NetworkCaller();
  final SharedPreferenceHelper _prefs = SharedPreferenceHelper();
  final ScrollController scrollController = ScrollController();

  static const List<Map<String, String>> stageFilterOptions = [
    {'key': 'ALL', 'label': 'All'},
    {'key': 'REGISTRATION', 'label': 'Registration'},
    {'key': 'LEARNING_PHASE', 'label': 'Learning'},
    {'key': 'QUALIFICATION_QUIZ', 'label': 'Qualification'},
    {'key': 'POST_QUALIFICATION_LEARNING', 'label': 'Post-Qual Prep'},
    {'key': 'WEEKLY_FINAL', 'label': 'Weekly Final'},
    {'key': 'COMPLETED', 'label': 'Completed'},
  ];

  final selectedStage = 'ALL'.obs;
  final competitions = <ProPartnersFursaZoneModel>[].obs;
  final isInitialLoading = true.obs;
  final isLoadingMore = false.obs;
  final currentPage = 1.obs;
  final totalPages = 1.obs;
  final totalItems = 0.obs;
  static const int pageLimit = 20;

  @override
  void onInit() {
    super.onInit();
    fetchCompetitions(isRefresh: true);
    scrollController.addListener(_onScroll);
  }

  @override
  void onClose() {
    scrollController.dispose();
    super.onClose();
  }

  void selectStageFilter(String stageKey) {
    if (selectedStage.value == stageKey) return;
    selectedStage.value = stageKey;
    fetchCompetitions(isRefresh: true);
  }

  void _onScroll() {
    if (!scrollController.hasClients ||
        isInitialLoading.value ||
        isLoadingMore.value) {
      return;
    }

    final trigger = scrollController.position.maxScrollExtent - 120;
    if (scrollController.position.pixels >= trigger) {
      loadMore();
    }
  }

  Future<void> loadMore() async {
    if (isLoadingMore.value || isInitialLoading.value) return;
    if (currentPage.value >= totalPages.value && competitions.isNotEmpty) {
      return;
    }

    await fetchCompetitions(page: currentPage.value + 1);
  }

  /// `GET /pro-partner/competitions?stage=...&page=1&limit=20`
  Future<void> fetchCompetitions({bool isRefresh = false, int? page}) async {
    if (isRefresh) {
      isLoadingMore.value = false;
      isInitialLoading.value = true;
      competitions.clear();
      currentPage.value = 1;
      totalPages.value = 1;
      totalItems.value = 0;
    } else {
      if (isLoadingMore.value || isInitialLoading.value) return;
      if (currentPage.value >= totalPages.value && competitions.isNotEmpty) {
        return;
      }
      isLoadingMore.value = true;
    }

    final nextPage = page ?? 1;

    try {
      final token = await _prefs.getAccessToken();
      final response = await _networkCaller.getRequest(
        Urls.proPartnerCompetitions(
          stage: selectedStage.value == 'ALL' ? null : selectedStage.value,
          page: nextPage,
          limit: pageLimit,
        ),
        token: token != null && token.isNotEmpty ? 'Bearer $token' : null,
      );

      if (!response.isSuccess) {
        if (isRefresh) {
          competitions.clear();
        }
        EasyLoading.showError(response.errorMessage);
        return;
      }

      final body = response.responseData;
      List<dynamic> rawData = const [];
      Map<String, dynamic> metaMap = const {};

      if (body is List) {
        rawData = body;
      } else if (body is Map<String, dynamic>) {
        if (body['data'] is List) {
          rawData = body['data'] as List;
        } else if (body['competitions'] is List) {
          rawData = body['competitions'] as List;
        } else if (body['items'] is List) {
          rawData = body['items'] as List;
        } else if (body['data'] is Map) {
          final inner = Map<String, dynamic>.from(body['data'] as Map);
          if (inner['items'] is List) {
            rawData = inner['items'] as List;
          } else if (inner['competitions'] is List) {
            rawData = inner['competitions'] as List;
          } else if (inner['data'] is List) {
            rawData = inner['data'] as List;
          }
          if (inner['meta'] is Map) {
            metaMap = Map<String, dynamic>.from(inner['meta'] as Map);
          }
        }
        if (body['meta'] is Map) {
          metaMap = Map<String, dynamic>.from(body['meta'] as Map);
        } else if (body['pagination'] is Map) {
          metaMap = Map<String, dynamic>.from(body['pagination'] as Map);
        }
      }

      final mappedItems = rawData
          .whereType<Map>()
          .map(
            (e) => ProPartnersFursaZoneModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();

      final apiPage = _toInt(
        metaMap['page'] ??
            metaMap['currentPage'] ??
            (body is Map ? body['page'] : null),
      );
      final apiTotalPages = _toInt(
        metaMap['totalPages'] ??
            metaMap['lastPage'] ??
            (body is Map ? body['totalPages'] : null),
      );
      totalItems.value = _toInt(
        metaMap['total'] ?? (body is Map ? body['total'] : mappedItems.length),
      );

      if (mappedItems.isEmpty) {
        totalPages.value = apiTotalPages > 0
            ? apiTotalPages
            : (apiPage > 0 ? apiPage : nextPage);
        currentPage.value = apiPage > 0 ? apiPage : nextPage;
        return;
      }

      if (isRefresh || nextPage <= 1) {
        competitions.assignAll(mappedItems);
      } else {
        final existingIds = competitions.map((item) => item.id).toSet();
        competitions.addAll(
          mappedItems.where((item) => !existingIds.contains(item.id)),
        );
      }

      currentPage.value = apiPage > 0 ? apiPage : nextPage;
      totalPages.value = apiTotalPages > 0
          ? apiTotalPages
          : (mappedItems.length >= pageLimit
                ? currentPage.value + 1
                : currentPage.value);
    } catch (e) {
      if (isRefresh) {
        competitions.clear();
      }
      EasyLoading.showError('Failed to load assigned competitions');
    } finally {
      isInitialLoading.value = false;
      isLoadingMore.value = false;
    }
  }

  String getTagText(ProPartnersFursaZoneModel competition) {
    return competition.stageDisplayLabel;
  }

  String getEndText(ProPartnersFursaZoneModel competition) {
    final date = competition.endDate ?? competition.startDate;
    if (date == null) return '';

    final eat = date.toUtc().add(const Duration(hours: 3));
    final prefix = competition.status == ProPartnersQuizStatus.completed
        ? 'Final'
        : 'Cycle End';
    return '$prefix: ${DateFormat('dd MMM, HH:mm').format(eat)} EAT';
  }

  int _toInt(dynamic value) => int.tryParse('$value') ?? 0;
}
