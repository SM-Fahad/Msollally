class StudentCampusLeaderboardModel {
  final String name;
  final String imageUrl;
  final int points;
  final double? percentage;
  final int? timeTakenSeconds;
  final String? university;
  final int? streakDays;
  final String? weeklyWins;
  final String emoji;
  final int rank;
  final bool isCurrentUser;
  final int? userId;

  StudentCampusLeaderboardModel({
    required this.name,
    required this.imageUrl,
    required this.points,
    this.percentage,
    this.timeTakenSeconds,
    this.university,
    this.streakDays,
    required this.emoji,
    required this.rank,
    this.weeklyWins,
    this.isCurrentUser = false,
    this.userId,
  });

  factory StudentCampusLeaderboardModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : <String, dynamic>{};
    final profile = user['profile'] is Map<String, dynamic>
        ? user['profile'] as Map<String, dynamic>
        : <String, dynamic>{};
    final name =
        json['name'] ??
        json['fullName'] ??
        profile['fullName'] ??
        user['fullName'] ??
        user['name'] ??
        user['username'] ??
        'Unknown';
    final points =
        json['coinsEarned'] ??
        json['points'] ??
        json['totalPoints'] ??
        json['totalCoins'] ??
        json['coins'] ??
        0;
    final rawPic =
        json['imageUrl'] ??
        json['imagePath'] ??
        json['avatarUrl'] ??
        profile['profilePicture'] ??
        user['profilePicture'] ??
        user['avatar'];
    final imageUrl = (rawPic != null && rawPic.toString().isNotEmpty)
        ? rawPic.toString()
        : '';

    final rawPercentage = json['percentage'] ?? json['scorePercentage'];
    final parsedPercentage = rawPercentage is num
        ? rawPercentage.toDouble()
        : double.tryParse('${rawPercentage ?? ''}');

    final rawTime =
        json['timeTaken'] ??
        json['timeTakenSeconds'] ??
        json['durationSeconds'];
    final parsedTime = rawTime is int
        ? rawTime
        : int.tryParse('${rawTime ?? ''}');

    final university =
        (json['university'] ??
                profile['university'] ??
                profile['universityName'] ??
                user['university'])
            ?.toString();

    final rawUserId = json['userId'] ?? json['studentId'] ?? user['id'];
    final parsedUserId = rawUserId is int
        ? rawUserId
        : int.tryParse('${rawUserId ?? ''}');

    return StudentCampusLeaderboardModel(
      name: name.toString(),
      imageUrl: imageUrl,
      points: points is int ? points : int.tryParse('$points') ?? 0,
      percentage: parsedPercentage,
      timeTakenSeconds: parsedTime,
      university: (university != null && university.isNotEmpty)
          ? university
          : null,
      streakDays: json['streakDays'] is int
          ? json['streakDays']
          : int.tryParse('${json['streakDays']}'),
      emoji: json['emoji']?.toString() ?? '',
      rank: json['rank'] is int
          ? json['rank']
          : int.tryParse('${json['rank']}') ?? 0,
      weeklyWins: json['weeklyWins']?.toString(),
      isCurrentUser: json['isCurrentUser'] == true,
      userId: parsedUserId,
    );
  }

  String get formattedTimeTaken {
    final secs = timeTakenSeconds;
    if (secs == null || secs <= 0) return '';
    final mins = secs ~/ 60;
    final rem = secs % 60;
    if (mins > 0) {
      return '${mins}m ${rem}s';
    }
    return '${rem}s';
  }

  StudentCampusLeaderboardModel copyWith({
    String? name,
    String? imageUrl,
    int? points,
    double? percentage,
    int? timeTakenSeconds,
    String? university,
    int? streakDays,
    String? weeklyWins,
    String? emoji,
    int? rank,
    bool? isCurrentUser,
    int? userId,
  }) {
    return StudentCampusLeaderboardModel(
      name: name ?? this.name,
      imageUrl: imageUrl ?? this.imageUrl,
      points: points ?? this.points,
      percentage: percentage ?? this.percentage,
      timeTakenSeconds: timeTakenSeconds ?? this.timeTakenSeconds,
      university: university ?? this.university,
      streakDays: streakDays ?? this.streakDays,
      weeklyWins: weeklyWins ?? this.weeklyWins,
      emoji: emoji ?? this.emoji,
      rank: rank ?? this.rank,
      isCurrentUser: isCurrentUser ?? this.isCurrentUser,
      userId: userId ?? this.userId,
    );
  }
}
