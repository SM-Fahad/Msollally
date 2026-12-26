import 'package:msollaally/feature/student/career/gigs/model/gigs_model.dart';

class ProPartnersChatUserModel {
  final int id;
  final String username;
  final String phoneNumber;
  final String role;

  const ProPartnersChatUserModel({
    required this.id,
    required this.username,
    required this.phoneNumber,
    required this.role,
  });

  String get displayName => username.trim().isEmpty ? 'User' : username.trim();

  factory ProPartnersChatUserModel.fromJson(Map<String, dynamic> json) {
    return ProPartnersChatUserModel(
      id: _asInt(json['id']),
      username: _asString(json['username'], fallback: _asString(json['name'])),
      phoneNumber: _asString(json['phoneNumber']),
      role: _asString(json['role']),
    );
  }
}

class ProPartnersChatParticipantModel {
  final int id;
  final ProPartnersChatUserModel user;
  final int? lastReadMessageId;
  final bool isMuted;

  const ProPartnersChatParticipantModel({
    required this.id,
    required this.user,
    required this.lastReadMessageId,
    required this.isMuted,
  });

  factory ProPartnersChatParticipantModel.fromJson(Map<String, dynamic> json) {
    return ProPartnersChatParticipantModel(
      id: _asInt(json['id']),
      user: ProPartnersChatUserModel.fromJson(_asMap(json['user'])),
      lastReadMessageId: _asNullableInt(json['lastReadMessageId']),
      isMuted: json['isMuted'] is bool ? json['isMuted'] as bool : false,
    );
  }
}

class ProPartnersChatRoomModel {
  final int id;
  final String type;
  final String name;
  final List<ProPartnersChatParticipantModel> participants;
  final String? contextType;
  final int? contextId;
  final GigChatContextModel? gigContext;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ProPartnersChatRoomModel({
    required this.id,
    required this.type,
    required this.name,
    required this.participants,
    this.contextType,
    this.contextId,
    this.gigContext,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isGroup => type.toLowerCase() == 'group';
  bool get isGigChat =>
      (contextType?.toLowerCase() == 'gig') || gigContext != null;

  factory ProPartnersChatRoomModel.fromJson(Map<String, dynamic> json) {
    final participants = _asList(
      json['participants'],
    ).map(ProPartnersChatParticipantModel.fromJson).toList();
    final rawGigCtx = json['gigContext'];

    return ProPartnersChatRoomModel(
      id: _asInt(json['id']),
      type: _asString(json['type'], fallback: 'direct'),
      name: _asString(json['name']),
      participants: participants,
      contextType: json['contextType']?.toString(),
      contextId: _asNullableInt(json['contextId']),
      gigContext: rawGigCtx is Map
          ? GigChatContextModel.fromJson(Map<String, dynamic>.from(rawGigCtx))
          : null,
      createdAt: _parseDateTime(json['createdAt']),
      updatedAt: _parseDateTime(json['updatedAt']),
    );
  }
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> _asList(dynamic value) {
  if (value is List) {
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
  return const <Map<String, dynamic>>[];
}

int _asInt(dynamic value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

int? _asNullableInt(dynamic value) {
  if (value == null) {
    return null;
  }
  final parsed = _asInt(value);
  return parsed == 0 ? null : parsed;
}

String _asString(dynamic value, {String fallback = ''}) {
  final text = value?.toString().trim();
  if (text == null || text.isEmpty || text == 'null') {
    return fallback;
  }
  return text;
}

DateTime? _parseDateTime(dynamic value) {
  final raw = value?.toString();
  if (raw == null || raw.isEmpty) {
    return null;
  }
  return DateTime.tryParse(raw);
}
