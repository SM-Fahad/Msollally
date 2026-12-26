import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/services/end_points.dart';
import 'package:msollaally/core/services/network_caller.dart';
import 'package:msollaally/core/services/share_preferrance_helper.dart';
import 'package:msollaally/core/services/user_role_service.dart';
import 'package:msollaally/feature/recruiter/chat/screen/recruiter_chat_screen.dart';
import 'package:msollaally/feature/student/campus/chat/screen/chat_screen.dart';
import 'package:msollaally/routes/app_route.dart';

import '../model/gigs_model.dart';

class GigsController extends GetxController {
  final _networkCaller = NetworkCaller();
  final _prefs = SharedPreferenceHelper();

  // Observables
  var gigs = <GigsModel>[].obs;
  var myGigs = <GigsModel>[].obs;
  var filteredGigs = <GigsModel>[].obs;
  var filteredMyGigs = <GigsModel>[].obs;
  var isLoading = false.obs;
  var isMyGigsLoading = false.obs;
  var isSubmitting = false.obs;
  var isUploadingFile = false.obs;
  var errorMessage = ''.obs;
  var myGigsErrorMessage = ''.obs;
  var uploadedDocumentUrls = <String>[].obs;
  var tags = <String>[].obs;
  var uploadedFileName = Rxn<String>();
  var editingGigId = Rxn<int>(); // null = create mode, non-null = edit mode
  var currentUserId = (-1).obs;
  var searchQuery = ''.obs;

  // Form controllers
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final priceController = TextEditingController();
  final addressController = TextEditingController();
  final countryController = TextEditingController();
  final cityController = TextEditingController();
  final tagInputController = TextEditingController();

  // Dropdown options — values must match backend DTO enums exactly
  final pricingTypes = ['fixed', 'negotiable', 'hourly', 'weekly', 'monthly'];
  final locationTypes = ['remote', 'in-person', 'flexible', 'onsite'];
  final currencies = ['TZS', 'USD', 'GBP', 'ZAR'];
  final statusOptions = ['active', 'paused', 'draft'];

  var selectedPricingType = 'fixed'.obs;
  var selectedLocationType = 'remote'.obs;
  var selectedCurrency = 'TZS'.obs;
  var selectedStatus = 'active'.obs;

  bool get canManageOwnGigs => UserRoleService.isStudent;

  @override
  void onInit() {
    super.onInit();
    _initData();
    debounce(
      searchQuery,
      (_) => _applySearch(),
      time: const Duration(milliseconds: 300),
    );
  }

  Future<void> _initData() async {
    currentUserId.value = await getCurrentUserId();
    await fetchAllGigs();
    if (UserRoleService.isStudent) {
      await fetchMyGigs();
    } else {
      myGigs.clear();
      filteredMyGigs.clear();
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    descriptionController.dispose();
    priceController.dispose();
    addressController.dispose();
    countryController.dispose();
    cityController.dispose();
    tagInputController.dispose();
    super.onClose();
  }

  /// Decodes the stored access token and returns the logged-in user's ID.
  /// Reads 'userID' from JWT payload — no extra API call needed.
  Future<int> getCurrentUserId() async {
    try {
      final savedId = await _prefs.getUserId();
      if (savedId != null && savedId.isNotEmpty) {
        final parsed = int.tryParse(savedId);
        if (parsed != null && parsed > 0) return parsed;
      }
      final token = await _prefs.getAccessToken();
      if (token == null || token.isEmpty) return -1;
      final parts = token.split('.');
      if (parts.length != 3) return -1;
      String payload = parts[1].replaceAll('-', '+').replaceAll('_', '/');
      switch (payload.length % 4) {
        case 2:
          payload += '==';
          break;
        case 3:
          payload += '=';
          break;
      }
      final decoded = utf8.decode(base64Decode(payload));
      final data = jsonDecode(decoded) as Map<String, dynamic>;
      final idNum =
          data['userID'] ?? data['id'] ?? data['userId'] ?? data['sub'];
      return (idNum as num?)?.toInt() ??
          int.tryParse(idNum?.toString() ?? '') ??
          -1;
    } catch (_) {
      return -1;
    }
  }

  /// GET /gig/all (Accessible to Students, Pro-Partners, Recruiters, and Faculty)
  Future<void> fetchAllGigs() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.getRequest(
        Urls.getAllGigs,
        token: 'Bearer $token',
      );
      if (result.isSuccess) {
        final raw = result.responseData;
        final List<dynamic> data = raw is Map && raw['data'] is List
            ? raw['data'] as List<dynamic>
            : (raw is List ? raw : []);
        gigs.value = data
            .whereType<Map>()
            .map((e) => GigsModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        _applySearch();
      } else {
        errorMessage.value = result.errorMessage;
      }
    } catch (e) {
      errorMessage.value = 'Failed to load gigs. Please try again.';
    } finally {
      isLoading.value = false;
    }
  }

  /// GET /gig/my-gigs (Students ONLY)
  Future<void> fetchMyGigs() async {
    if (!UserRoleService.isStudent) {
      myGigs.clear();
      filteredMyGigs.clear();
      return;
    }

    isMyGigsLoading.value = true;
    myGigsErrorMessage.value = '';
    try {
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.getRequest(
        Urls.getMyGigs,
        token: 'Bearer $token',
      );
      if (result.isSuccess) {
        final dynamic raw = result.responseData is Map
            ? (result.responseData['data'] ?? result.responseData)
            : result.responseData;
        final List<dynamic> data = raw is List ? raw : [];
        final parsed = data
            .whereType<Map>()
            .map((e) => GigsModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (currentUserId.value != -1) {
          myGigs.value = parsed
              .where(
                (g) => g.author == null || g.author?.id == currentUserId.value,
              )
              .toList();
        } else {
          myGigs.value = parsed;
        }
        _applySearch();
      } else {
        _fallbackFilterMyGigs();
      }
    } catch (e) {
      _fallbackFilterMyGigs();
    } finally {
      isMyGigsLoading.value = false;
    }
  }

  /// GET /gig/:id (Used by View Details, Chat Gig Banner, and gig_posted Push Notifications)
  Future<GigsModel?> fetchGigById(int gigId) async {
    if (gigId <= 0) return null;
    try {
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.getRequest(
        Urls.getGigById(gigId),
        token: 'Bearer $token',
      );
      if (result.isSuccess && result.responseData != null) {
        final raw = result.responseData;
        final map = raw is Map && raw['data'] is Map
            ? Map<String, dynamic>.from(raw['data'] as Map)
            : (raw is Map ? Map<String, dynamic>.from(raw) : null);
        if (map != null) {
          return GigsModel.fromJson(map);
        }
      }
    } catch (e) {
      log('fetchGigById error: $e', name: 'GigsController');
    }
    return gigs.firstWhereOrNull((g) => g.gigId == gigId) ??
        myGigs.firstWhereOrNull((g) => g.gigId == gigId);
  }

  /// POST /gig/:gigId/chat — Isolated Per-Gig Private 1-on-1 Chat across all 4 roles
  Future<void> startOrOpenGigChat(GigsModel gig) async {
    final gigId = gig.gigId;
    final author = gig.author;
    if (gigId == null || gigId <= 0) {
      EasyLoading.showError('Invalid gig ID.');
      return;
    }

    final myId = currentUserId.value > 0
        ? currentUserId.value
        : await getCurrentUserId();
    if (author != null && author.id > 0 && author.id == myId) {
      Get.snackbar(
        'Notice',
        'This is your own gig.',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    EasyLoading.show(status: 'Opening gig chat...');
    try {
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.postJsonRequest(
        Urls.startGigChat(gigId),
        body: const <String, dynamic>{},
        token: 'Bearer $token',
      );
      EasyLoading.dismiss();

      if (!result.isSuccess) {
        EasyLoading.showError(
          result.errorMessage.isNotEmpty
              ? result.errorMessage
              : 'Failed to start gig chat.',
        );
        return;
      }

      final raw = result.responseData;
      final data = raw is Map && raw['data'] is Map
          ? Map<String, dynamic>.from(raw['data'] as Map)
          : (raw is Map
                ? Map<String, dynamic>.from(raw)
                : <String, dynamic>{});

      final chatId = int.tryParse('${data['id'] ?? data['chatId'] ?? ''}');
      if (chatId == null || chatId <= 0) {
        EasyLoading.showError('Unable to resolve gig chat thread.');
        return;
      }

      Map<String, dynamic> gigContextMap;
      if (data['gigContext'] is Map) {
        gigContextMap = Map<String, dynamic>.from(data['gigContext'] as Map);
      } else {
        gigContextMap = GigChatContextModel(
          gigId: gigId,
          title: gig.title,
          price: gig.price,
          currency: gig.currency,
          thumbnail: gig.documents.isNotEmpty ? gig.documents.first : null,
          status: gig.status ?? 'active',
        ).toJson();
      }

      final sellerName = author?.displayName ?? 'Student Seller';
      final chatArgs = <String, dynamic>{
        'chatId': chatId,
        if (author != null && author.id > 0) ...{
          'receiverId': author.id,
          'reciverId': author.id.toString(),
          'receiverIds': <int>[author.id],
        },
        'name': sellerName,
        'chatName': sellerName,
        'isGroup': false,
        'contextType': 'gig',
        'contextId': gigId,
        'gigId': gigId,
        'gigContext': gigContextMap,
      };

      if (UserRoleService.isTeacher) {
        Get.toNamed(AppRoute.teacherChatScreen, arguments: chatArgs);
      } else if (UserRoleService.isProPartners) {
        Get.toNamed(AppRoute.proPartnersChat, arguments: chatArgs);
      } else if (UserRoleService.isRecruiter) {
        Get.to(() => RecruiterChatScreen(), arguments: chatArgs);
      } else {
        Get.to(() => CampusChatScreen(), arguments: chatArgs);
      }
    } catch (e) {
      EasyLoading.dismiss();
      EasyLoading.showError('Could not open gig chat. Please try again.');
    }
  }

  /// Opens the Student Author's Public Profile screen using author.id
  void openAuthorProfile(GigAuthor? author) {
    if (author == null || author.id <= 0) return;
    if (UserRoleService.isStudent &&
        currentUserId.value > 0 &&
        author.id == currentUserId.value) {
      Get.toNamed(AppRoute.studentProfilePage);
      return;
    }
    Get.toNamed(
      AppRoute.studentCampusPublicProfile,
      arguments: author.id,
    );
  }

  void _fallbackFilterMyGigs() {
    if (currentUserId.value != -1) {
      myGigs.value = gigs
          .where((g) => g.author?.id == currentUserId.value)
          .toList();
      _applySearch();
    } else {
      myGigsErrorMessage.value = 'No personal gigs found.';
    }
  }

  Future<void> toggleGigStatus(int gigId, String newStatus) async {
    if (!UserRoleService.isStudent) return;
    try {
      EasyLoading.show(status: 'Updating status...');
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.patchJsonRequest(
        Urls.updateGigById(gigId),
        body: {'status': newStatus},
        token: 'Bearer $token',
      );

      if (result.isSuccess) {
        void updateInList(RxList<GigsModel> list) {
          final idx = list.indexWhere((g) => g.gigId == gigId);
          if (idx != -1) {
            list[idx] = list[idx].copyWith(
              status: newStatus,
              updatedAt: DateTime.now().toIso8601String(),
            );
          }
        }

        updateInList(gigs);
        updateInList(myGigs);
        _applySearch();
        EasyLoading.showSuccess('Gig is now $newStatus');
      } else {
        EasyLoading.showError(result.errorMessage);
      }
    } catch (e) {
      EasyLoading.showError('Failed to update status.');
    }
  }

  void _applySearch() {
    final query = searchQuery.value.trim().toLowerCase();
    if (query.isEmpty) {
      filteredGigs.assignAll(gigs);
      filteredMyGigs.assignAll(myGigs);
      return;
    }

    bool matches(GigsModel g) {
      return g.title.toLowerCase().contains(query) ||
          g.description.toLowerCase().contains(query) ||
          g.tags.any((t) => t.toLowerCase().contains(query)) ||
          g.city.toLowerCase().contains(query) ||
          g.country.toLowerCase().contains(query) ||
          (g.author?.displayName.toLowerCase().contains(query) ?? false) ||
          (g.author?.university?.name.toLowerCase().contains(query) ?? false);
    }

    filteredGigs.assignAll(gigs.where(matches).toList());
    filteredMyGigs.assignAll(myGigs.where(matches).toList());
  }

  Future<void> pickAndUploadFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'doc', 'docx'],
    );

    if (result == null || result.files.single.path == null) return;

    final file = File(result.files.single.path!);
    uploadedFileName.value = result.files.single.name;
    isUploadingFile.value = true;

    try {
      final token = await _prefs.getAccessToken();
      final uploadResult = await _networkCaller.uploadFileRequest(
        Urls.uploadFile,
        file,
        token: 'Bearer $token',
        fieldName: 'files',
      );

      if (uploadResult.isSuccess) {
        String url = '';
        final raw = uploadResult.responseData;
        if (raw is List && raw.isNotEmpty) {
          url = (raw[0]['url'] ?? '').toString();
        } else if (raw is Map) {
          final data = raw['data'];
          url = (data?['url'] ?? data?['secure_url'] ?? '').toString();
        }

        if (url.isNotEmpty) {
          uploadedDocumentUrls.add(url);
          log('File URL saved: $url', name: 'GigsController');
        } else {
          EasyLoading.showToast(
            '⚠️  File uploaded but no URL was returned',
            toastPosition: EasyLoadingToastPosition.bottom,
          );
          uploadedFileName.value = null;
        }
      } else {
        EasyLoading.showError(uploadResult.errorMessage);
        uploadedFileName.value = null;
      }
    } catch (e) {
      EasyLoading.showError('File upload failed. Please try again.');
      uploadedFileName.value = null;
    } finally {
      isUploadingFile.value = false;
    }
  }

  void removeUploadedFile(int index) {
    if (index >= 0 && index < uploadedDocumentUrls.length) {
      uploadedDocumentUrls.removeAt(index);
    }
    if (uploadedDocumentUrls.isEmpty) uploadedFileName.value = null;
  }

  void addTag() {
    final tag = tagInputController.text.trim();
    if (tag.isNotEmpty && !tags.contains(tag)) {
      tags.add(tag);
      tagInputController.clear();
    }
  }

  void removeTag(String tag) => tags.remove(tag);

  Future<void> createGig() async {
    if (!UserRoleService.isStudent) {
      EasyLoading.showError('Only students can post gigs.');
      return;
    }
    if (!_validateForm()) return;

    isSubmitting.value = true;
    EasyLoading.show(status: 'Creating gig...');
    try {
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.postJsonRequest(
        Urls.createGig,
        body: _buildBody(),
        token: 'Bearer $token',
      );

      if (result.isSuccess) {
        final newGig = GigsModel.fromJson(
          Map<String, dynamic>.from(result.responseData['data'] as Map),
        );
        myGigs.insert(0, newGig);
        if (newGig.isPubliclyVisible &&
            (newGig.status ?? 'active').toLowerCase() == 'active') {
          gigs.insert(0, newGig);
        }
        _applySearch();
        resetForm();
        Get.back();
        if (newGig.needsModerationAttention) {
          EasyLoading.showInfo(
            '${newGig.moderationBadgeLabel}: Check My Gigs for details.',
          );
        } else {
          EasyLoading.showSuccess('Gig created successfully!');
        }
      } else {
        EasyLoading.showError(result.errorMessage);
      }
    } catch (e, stack) {
      log('createGig error: $e\n$stack', name: 'GigsController');
      EasyLoading.showError('Failed to create gig. Please try again.');
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> updateGig(int gigId) async {
    if (!UserRoleService.isStudent) {
      EasyLoading.showError('Only students can update gigs.');
      return;
    }
    if (!_validateForm()) return;

    isSubmitting.value = true;
    EasyLoading.show(status: 'Updating gig...');
    try {
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.patchJsonRequest(
        Urls.updateGigById(gigId),
        body: _buildBody(),
        token: 'Bearer $token',
      );

      if (result.isSuccess) {
        final updated = GigsModel.fromJson(
          Map<String, dynamic>.from(result.responseData['data'] as Map),
        );

        final myIdx = myGigs.indexWhere((g) => g.gigId == gigId);
        if (myIdx != -1) {
          myGigs[myIdx] = updated;
          myGigs.refresh();
        } else {
          myGigs.insert(0, updated);
        }

        final pubIdx = gigs.indexWhere((g) => g.gigId == gigId);
        if (updated.isPubliclyVisible &&
            (updated.status ?? 'active').toLowerCase() == 'active') {
          if (pubIdx != -1) {
            gigs[pubIdx] = updated;
            gigs.refresh();
          } else {
            gigs.insert(0, updated);
          }
        } else if (pubIdx != -1) {
          gigs.removeAt(pubIdx);
        }

        _applySearch();
        resetForm();
        Get.back();
        if (updated.needsModerationAttention) {
          EasyLoading.showInfo(
            '${updated.moderationBadgeLabel}: Check My Gigs for details.',
          );
        } else {
          EasyLoading.showSuccess('Gig updated successfully!');
        }
      } else {
        EasyLoading.showError(result.errorMessage);
      }
    } catch (e) {
      EasyLoading.showError('Failed to update gig. Please try again.');
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<void> deleteGig(int gigId) async {
    if (!UserRoleService.isStudent) return;
    EasyLoading.show(status: 'Deleting...');
    try {
      final token = await _prefs.getAccessToken();
      final result = await _networkCaller.deleteRequest(
        Urls.deleteGigById(gigId),
        token: 'Bearer $token',
      );

      if (result.isSuccess) {
        gigs.removeWhere((g) => g.gigId == gigId);
        myGigs.removeWhere((g) => g.gigId == gigId);
        _applySearch();
        Get.back();
        EasyLoading.showSuccess('Gig deleted!');
      } else {
        EasyLoading.showError(result.errorMessage);
      }
    } catch (e) {
      EasyLoading.showError('Failed to delete gig. Please try again.');
    }
  }

  Map<String, dynamic> _buildBody() {
    final body = <String, dynamic>{
      'title': titleController.text.trim(),
      'description': descriptionController.text.trim(),
      'price': num.tryParse(priceController.text.trim()) ?? 0,
      'currency': selectedCurrency.value,
      'pricingType': selectedPricingType.value,
      'locationType': selectedLocationType.value,
      'tags': tags.toList(),
      'documents': uploadedDocumentUrls.toList(),
      'status': selectedStatus.value,
    };

    final address = addressController.text.trim();
    final country = countryController.text.trim();
    final city = cityController.text.trim();
    if (address.isNotEmpty) body['address'] = address;
    if (country.isNotEmpty) body['country'] = country;
    if (city.isNotEmpty) body['city'] = city;

    return body;
  }

  bool _validateForm() {
    if (titleController.text.trim().isEmpty) {
      EasyLoading.showError('Title cannot be empty');
      return false;
    }
    if (descriptionController.text.trim().isEmpty) {
      EasyLoading.showError('Description cannot be empty');
      return false;
    }
    if (priceController.text.trim().isEmpty) {
      EasyLoading.showError('Price cannot be empty');
      return false;
    }
    final price = num.tryParse(priceController.text.trim());
    if (price == null || price <= 0) {
      EasyLoading.showError('Please enter a valid price (e.g. 500)');
      return false;
    }
    return true;
  }

  void resetForm() {
    editingGigId.value = null;
    titleController.clear();
    descriptionController.clear();
    priceController.clear();
    addressController.clear();
    countryController.clear();
    cityController.clear();
    tagInputController.clear();
    tags.clear();
    uploadedDocumentUrls.clear();
    uploadedFileName.value = null;
    selectedPricingType.value = 'fixed';
    selectedLocationType.value = 'remote';
    selectedCurrency.value = 'TZS';
    selectedStatus.value = 'active';
  }

  void populateFormForEdit(GigsModel gig) {
    editingGigId.value = gig.gigId;
    titleController.text = gig.title;
    descriptionController.text = gig.description;
    priceController.text = gig.price;
    addressController.text = gig.address;
    countryController.text = gig.country;
    cityController.text = gig.city;
    tags.value = List<String>.from(gig.tags);
    uploadedDocumentUrls.value = List<String>.from(gig.documents);
    selectedCurrency.value = currencies.contains(gig.currency)
        ? gig.currency
        : 'TZS';
    selectedPricingType.value = pricingTypes.contains(gig.pricingType)
        ? gig.pricingType
        : 'fixed';
    selectedLocationType.value = locationTypes.contains(gig.locationType)
        ? gig.locationType
        : 'remote';
    selectedStatus.value = statusOptions.contains(gig.status)
        ? gig.status!
        : 'active';
  }
}
