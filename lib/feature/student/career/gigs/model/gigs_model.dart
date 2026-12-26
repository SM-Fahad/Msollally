class GigUniversity {
  final int id;
  final String name;

  const GigUniversity({required this.id, required this.name});

  factory GigUniversity.fromJson(Map<String, dynamic> json) {
    return GigUniversity(
      id: json['id'] is int
          ? json['id'] as int
          : (int.tryParse('${json['id'] ?? 0}') ?? 0),
      name: (json['name'] ?? json['universityName'] ?? '').toString().trim(),
    );
  }
}

class GigAuthor {
  final int id;
  final String? username;
  final String? fullName;
  final String? profilePicture;
  final String? role;
  final String? phoneNumber;
  final GigUniversity? university;

  const GigAuthor({
    required this.id,
    this.username,
    this.fullName,
    this.profilePicture,
    this.role,
    this.phoneNumber,
    this.university,
  });

  String get displayName {
    final full = fullName?.trim();
    if (full != null && full.isNotEmpty) return full;
    final user = username?.trim();
    if (user != null && user.isNotEmpty) return user;
    return 'Student';
  }

  factory GigAuthor.fromJson(Map<String, dynamic> json) {
    final profile = json['profile'] is Map
        ? Map<String, dynamic>.from(json['profile'] as Map)
        : const <String, dynamic>{};
    final rawUni = json['university'] ?? profile['university'];
    GigUniversity? parsedUni;
    if (rawUni is Map) {
      final uni = GigUniversity.fromJson(Map<String, dynamic>.from(rawUni));
      if (uni.name.isNotEmpty) {
        parsedUni = uni;
      }
    } else if (rawUni is String && rawUni.trim().isNotEmpty) {
      parsedUni = GigUniversity(id: 0, name: rawUni.trim());
    }

    final parsedFullName =
        (json['fullName'] ??
                profile['fullName'] ??
                json['name'] ??
                profile['name'])
            ?.toString()
            .trim();
    final parsedUsername =
        (json['username'] ?? parsedFullName)?.toString().trim();
    final parsedPic =
        (json['profilePicture'] ??
                profile['profilePicture'] ??
                json['avatar'] ??
                json['avatarUrl'])
            ?.toString()
            .trim();

    return GigAuthor(
      id: json['id'] is int
          ? json['id'] as int
          : (int.tryParse(
                  '${json['id'] ?? json['userId'] ?? json['user_id'] ?? 0}',
                ) ??
                0),
      username: (parsedUsername != null && parsedUsername.isNotEmpty)
          ? parsedUsername
          : null,
      fullName: (parsedFullName != null && parsedFullName.isNotEmpty)
          ? parsedFullName
          : null,
      profilePicture: (parsedPic != null && parsedPic.isNotEmpty)
          ? parsedPic
          : null,
      role: json['role']?.toString(),
      phoneNumber: (json['phoneNumber'] ?? json['phone'])?.toString(),
      university: parsedUni,
    );
  }
}

class GigChatContextModel {
  final int gigId;
  final String title;
  final String price;
  final String currency;
  final String? thumbnail;
  final String status;

  const GigChatContextModel({
    required this.gigId,
    required this.title,
    required this.price,
    required this.currency,
    this.thumbnail,
    this.status = 'active',
  });

  String get formattedPrice =>
      currency.isNotEmpty ? '$currency $price' : price;

  factory GigChatContextModel.fromJson(Map<String, dynamic> json) {
    final rawPrice = json['price'];
    String priceText = '0';
    if (rawPrice is num) {
      priceText = rawPrice % 1 == 0
          ? rawPrice.toInt().toString()
          : rawPrice.toString();
    } else if (rawPrice != null) {
      priceText = rawPrice.toString();
    }

    final rawThumb = (json['thumbnail'] ?? json['image'] ?? json['imageUrl'])
        ?.toString()
        .trim();

    return GigChatContextModel(
      gigId: json['gigId'] is int
          ? json['gigId'] as int
          : (int.tryParse('${json['gigId'] ?? json['id'] ?? 0}') ?? 0),
      title: (json['title'] ?? 'Student Gig').toString().trim(),
      price: priceText,
      currency: (json['currency'] ?? 'TZS').toString().trim(),
      thumbnail: (rawThumb != null && rawThumb.isNotEmpty) ? rawThumb : null,
      status: (json['status'] ?? 'active').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() => {
    'gigId': gigId,
    'title': title,
    'price': num.tryParse(price) ?? price,
    'currency': currency,
    if (thumbnail != null) 'thumbnail': thumbnail,
    'status': status,
  };
}

class GigsModel {
  final int? gigId;
  final String title;
  final String description;
  final String price;
  final String currency;
  final String pricingType;
  final String locationType;
  final String address;
  final String country;
  final String city;
  final List<String> tags;
  final List<String> documents;
  final String? status;
  final GigAuthor? author;
  final String moderationStatus;
  final String? moderationReason;
  final List<String> moderationCategories;
  final bool isHiddenByModeration;
  final String? createdAt;
  final String? updatedAt;

  GigsModel({
    this.gigId,
    required this.title,
    required this.description,
    required this.price,
    required this.currency,
    required this.pricingType,
    required this.locationType,
    required this.address,
    required this.country,
    required this.city,
    this.tags = const [],
    this.documents = const [],
    this.status,
    this.author,
    this.moderationStatus = 'APPROVED',
    this.moderationReason,
    this.moderationCategories = const [],
    this.isHiddenByModeration = false,
    this.createdAt,
    this.updatedAt,
  });

  String get normalizedModerationStatus =>
      moderationStatus.trim().toUpperCase();

  bool get needsModerationAttention =>
      isHiddenByModeration ||
      (normalizedModerationStatus.isNotEmpty &&
          normalizedModerationStatus != 'APPROVED');

  bool get isPubliclyVisible =>
      !isHiddenByModeration && normalizedModerationStatus == 'APPROVED';

  String get moderationBadgeLabel {
    switch (normalizedModerationStatus) {
      case 'FLAGGED':
        return 'Hidden — Under TCRA Review';
      case 'PENDING_REVIEW':
        return 'Pending TCRA Review';
      case 'REJECTED':
        return 'Rejected by Moderation';
      default:
        return isHiddenByModeration
            ? 'Hidden — Under TCRA Review'
            : 'Approved';
    }
  }

  GigsModel copyWith({
    int? gigId,
    String? title,
    String? description,
    String? price,
    String? currency,
    String? pricingType,
    String? locationType,
    String? address,
    String? country,
    String? city,
    List<String>? tags,
    List<String>? documents,
    String? status,
    GigAuthor? author,
    String? moderationStatus,
    String? moderationReason,
    List<String>? moderationCategories,
    bool? isHiddenByModeration,
    String? createdAt,
    String? updatedAt,
  }) {
    return GigsModel(
      gigId: gigId ?? this.gigId,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      pricingType: pricingType ?? this.pricingType,
      locationType: locationType ?? this.locationType,
      address: address ?? this.address,
      country: country ?? this.country,
      city: city ?? this.city,
      tags: tags ?? this.tags,
      documents: documents ?? this.documents,
      status: status ?? this.status,
      author: author ?? this.author,
      moderationStatus: moderationStatus ?? this.moderationStatus,
      moderationReason: moderationReason ?? this.moderationReason,
      moderationCategories: moderationCategories ?? this.moderationCategories,
      isHiddenByModeration: isHiddenByModeration ?? this.isHiddenByModeration,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory GigsModel.fromJson(Map<String, dynamic> json) {
    final rawAuthor =
        json['author'] ?? json['user'] ?? json['student'] ?? json['creator'];
    final authorObj = rawAuthor is Map<String, dynamic>
        ? GigAuthor.fromJson(rawAuthor)
        : (rawAuthor is Map
              ? GigAuthor.fromJson(Map<String, dynamic>.from(rawAuthor))
              : (json['userId'] != null || json['user_id'] != null
                    ? GigAuthor(
                        id:
                            int.tryParse(
                              '${json['userId'] ?? json['user_id']}',
                            ) ??
                            0,
                        username: (json['userName'] ?? json['username'])
                            ?.toString(),
                        fullName: json['fullName']?.toString(),
                      )
                    : null));

    final rawModReason = json['moderationReason']?.toString().trim();
    final rawModCats = json['moderationCategories'];
    final parsedCats = rawModCats is List
        ? rawModCats
              .map((e) => e?.toString().trim() ?? '')
              .where((s) => s.isNotEmpty)
              .toList()
        : const <String>[];

    final rawGigId = json['gigId'] ?? json['id'];
    final parsedGigId = rawGigId is int
        ? rawGigId
        : int.tryParse('${rawGigId ?? ''}');

    final rawPrice = json['price'];
    String priceStr = '0';
    if (rawPrice is num) {
      priceStr = rawPrice % 1 == 0
          ? rawPrice.toInt().toString()
          : rawPrice.toString();
    } else if (rawPrice != null) {
      priceStr = rawPrice.toString();
    }

    return GigsModel(
      gigId: parsedGigId,
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      price: priceStr,
      currency: (json['currency'] ?? 'TZS').toString(),
      pricingType: (json['pricingType'] ?? 'fixed').toString(),
      locationType: (json['locationType'] ?? 'remote').toString(),
      address: (json['address'] ?? '').toString(),
      country: (json['country'] ?? '').toString(),
      city: (json['city'] ?? '').toString(),
      tags:
          (json['tags'] as List<dynamic>?)?.map((e) => e.toString()).toList() ??
          [],
      documents:
          (json['documents'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      status: json['status']?.toString(),
      author: authorObj,
      moderationStatus: (json['moderationStatus'] ?? 'APPROVED').toString(),
      moderationReason: (rawModReason != null && rawModReason.isNotEmpty)
          ? rawModReason
          : null,
      moderationCategories: parsedCats,
      isHiddenByModeration: json['isHiddenByModeration'] == true,
      createdAt: json['createdAt']?.toString(),
      updatedAt: json['updatedAt']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    'price': double.tryParse(price) ?? 0,
    'currency': currency,
    'pricingType': pricingType,
    'locationType': locationType,
    'address': address,
    'country': country,
    'city': city,
    'tags': tags,
    'documents': documents,
  };
}
