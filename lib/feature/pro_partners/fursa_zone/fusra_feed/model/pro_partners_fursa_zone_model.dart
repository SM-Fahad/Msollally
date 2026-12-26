enum ProPartnersQuizStatus { completed, ongoing }

class ProPartnersFursaZoneModel {
  final int id;
  final String title;
  final String imageUrl;
  final ProPartnersQuizStatus status;
  final int registeredUsers;
  final int reachCount;
  final int finalistCount;
  final String currentStage;
  final String rawStatus;
  final DateTime? startDate;
  final DateTime? endDate;
  final Map<String, dynamic> schedule;

  const ProPartnersFursaZoneModel({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.status,
    required this.registeredUsers,
    this.reachCount = 0,
    this.finalistCount = 0,
    this.currentStage = '',
    required this.rawStatus,
    this.startDate,
    this.endDate,
    this.schedule = const {},
  });

  factory ProPartnersFursaZoneModel.fromJson(Map<String, dynamic> json) {
    final currentStage =
        (json['currentStage'] ?? json['currentstage'] ?? json['stage'] ?? '')
            .toString()
            .trim();
    final rawStatus =
        (currentStage.isNotEmpty ? currentStage : (json['status'] ?? ''))
            .toString();
    final normalizedStatus = rawStatus.trim().toUpperCase();
    final schedule = json['schedule'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(json['schedule'] as Map)
        : <String, dynamic>{};

    return ProPartnersFursaZoneModel(
      id: _toInt(json['id']),
      title:
          (json['competitionName'] ??
                  json['competitionname'] ??
                  json['title'] ??
                  'Untitled Competition')
              .toString(),
      imageUrl:
          (json['banner'] ??
                  json['promoImageLink'] ??
                  json['bannerImage'] ??
                  json['image'] ??
                  json['imageUrl'] ??
                  '')
              .toString(),
      status: (normalizedStatus == 'COMPLETED' ||
              normalizedStatus == 'CANCELLED')
          ? ProPartnersQuizStatus.completed
          : ProPartnersQuizStatus.ongoing,
      registeredUsers: _toInt(
        json['registrationCount'] ??
            json['participants'] ??
            json['registeredUsers'] ??
            json['totalRegistrations'],
      ),
      reachCount: _toInt(json['reachCount']),
      finalistCount: _toInt(json['finalistCount']),
      currentStage: currentStage.isNotEmpty ? currentStage : rawStatus,
      rawStatus: rawStatus,
      startDate: _toDate(
        schedule['registrationStart'] ??
            schedule['registrationWindowStart'] ??
            json['registrationStartDate'] ??
            json['competitionStartDate'] ??
            json['startdate'],
      ),
      endDate: _toDate(
        schedule['weeklyFinalEnd'] ??
            schedule['weeklyFinalWindowEnd'] ??
            json['weeklyFinalEndDate'] ??
            json['finalCompititionDate'] ??
            json['finalCompetitionDate'] ??
            json['qualificationDate'] ??
            json['endDate'],
      ),
      schedule: schedule,
    );
  }

  String get stageDisplayLabel {
    switch (currentStage.toUpperCase()) {
      case 'DRAFT':
        return 'Draft';
      case 'REGISTRATION':
        return 'Registration';
      case 'LEARNING_PHASE':
        return 'Learning Phase';
      case 'QUALIFICATION_QUIZ':
        return 'Qualification Quiz';
      case 'POST_QUALIFICATION_LEARNING':
        return 'Post-Qual Prep';
      case 'WEEKLY_FINAL':
        return 'Weekly Final';
      case 'COMPLETED':
        return 'Completed';
      case 'CANCELLED':
        return 'Cancelled';
      default:
        return currentStage.isNotEmpty
            ? currentStage.replaceAll('_', ' ')
            : (status == ProPartnersQuizStatus.completed
                  ? 'Completed'
                  : 'Ongoing');
    }
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse('$value') ?? 0;
  }

  static DateTime? _toDate(dynamic value) {
    if (value == null) return null;
    if (value is Map) {
      final startOrEnd = value['start'] ?? value['end'];
      if (startOrEnd != null) {
        return DateTime.tryParse(startOrEnd.toString());
      }
    }
    return DateTime.tryParse(value.toString());
  }
}
