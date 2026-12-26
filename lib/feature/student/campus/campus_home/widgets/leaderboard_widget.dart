import 'package:flutter/material.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/core/const/icons_path.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/leaderboard_model.dart';

class LeaderboardItemWidget extends StatelessWidget {
  final StudentCampusLeaderboardModel model;
  final bool isCurrentUser;

  const LeaderboardItemWidget({
    super.key,
    required this.model,
    this.isCurrentUser = false,
  });

  Color _getBackgroundColor(int rank) {
    if (isCurrentUser) return AppColors.lavenderF3E8FF;
    switch (rank) {
      case 1:
        return AppColors.lemonChiffonFEF9C3;
      case 2:
        return AppColors.tagBackgroundColor;
      case 3:
        return AppColors.papayaWhipFFEDD5;
      default:
        return Colors.white;
    }
  }

  Color _getBorderColor(int rank) {
    if (isCurrentUser) return AppColors.plumD8B4FE;
    switch (rank) {
      case 1:
        return AppColors.sandyBrownFDE047;
      case 2:
        return AppColors.tagBorderColor;
      case 3:
        return AppColors.lightSalmonFDBA74;
      default:
        return AppColors.tagBackgroundColor;
    }
  }

  String _buildSubtitle() {
    final parts = <String>[];
    if (model.university != null && model.university!.isNotEmpty) {
      parts.add(model.university!);
    }
    if (model.percentage != null) {
      parts.add('${model.percentage!.toStringAsFixed(1)}%');
    }
    final formattedTime = model.formattedTimeTaken;
    if (formattedTime.isNotEmpty) {
      parts.add('⏱ $formattedTime');
    }
    if (parts.isNotEmpty) {
      return parts.join(' • ');
    }
    if (model.streakDays != null) {
      return '🔥 ${model.streakDays} day streak';
    }
    if (model.weeklyWins != null && model.weeklyWins!.isNotEmpty) {
      return '${model.weeklyWins} weekly wins';
    }
    return 'Fursa Zone Participant';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      decoration: BoxDecoration(
        color: _getBackgroundColor(model.rank),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _getBorderColor(model.rank), width: 1.5),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: model.rank >= 1 && model.rank <= 3
                ? Image.asset(
                    model.rank == 1
                        ? IconsPath.firstposition
                        : model.rank == 2
                        ? IconsPath.secondposition
                        : IconsPath.thirdposition,
                    height: 24,
                  )
                : Text(
                    '#${model.rank}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [
                  AppColors.violetC27AFF,
                  AppColors.cornflowerBlue51A2FF,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              image: model.imageUrl.startsWith('http')
                  ? DecorationImage(
                      image: NetworkImage(model.imageUrl),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            alignment: Alignment.center,
            child: model.imageUrl.startsWith('http')
                ? null
                : (model.emoji.isNotEmpty && model.emoji.startsWith('assets/')
                      ? Image.asset(model.emoji, width: 26)
                      : Text(
                          model.name.isNotEmpty
                              ? model.name[0].toUpperCase()
                              : 'S',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        )),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        isCurrentUser ? '${model.name} (You) 🚀' : model.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (model.rank == 1)
                      const Text(' 🏆', style: TextStyle(fontSize: 14)),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  _buildSubtitle(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: isCurrentUser
                  ? AppColors.blueViolet9333EA
                  : Colors.grey.shade100,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${model.points} coins',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
                color: isCurrentUser ? Colors.white : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
