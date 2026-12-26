import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/const/appcolors.dart';
import 'package:msollaally/feature/student/campus/campus_home/controller/student_campus_controller.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/bonus_data_model.dart';
import 'package:msollaally/feature/student/campus/campus_home/model/student_campus_friends_for_you_model.dart';
import 'package:msollaally/feature/student/profile/controller/student_profile_controller.dart';

class BonusCard extends StatelessWidget {
  const BonusCard({super.key});

  void _openReferFriendSheet(
    BuildContext context,
    StudentCampusController controller,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FursaReferFriendSheet(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<StudentCampusController>();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.black12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4),
                child: Text(
                  'Earn Bonus Points',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                  ),
                ),
              ),
              Obx(
                () => Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: controller.loginCheckedInToday.value
                        ? AppColors.honeydewF0FDF4
                        : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    controller.loginCheckedInToday.value
                        ? 'Checked in today ✓'
                        : 'Streak: ${controller.loginStreakDays.value}d',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: controller.loginCheckedInToday.value
                          ? AppColors.seaGreen16A34A
                          : Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const BonusItem(
            itemKey: 'share_social_media',
            icon: Icons.share_outlined,
            label: 'Share on social media',
            points: 5,
          ),
          const SizedBox(height: 8),
          BonusItem(
            itemKey: 'refer_friend_bonus',
            icon: Icons.person_add_alt_1_outlined,
            label: 'Refer a friend to Fursa Zone',
            points: 10,
            allowRepeatTap: true,
            onCustomTap: () => _openReferFriendSheet(context, controller),
          ),
          const SizedBox(height: 8),
          const BonusItem(
            itemKey: 'daily_login_streak',
            icon: Icons.access_time,
            label: 'Daily login streak: 3 days',
            points: 6,
          ),
          const SizedBox(height: 8),
          const BonusItem(
            itemKey: 'early_completion_bonus',
            icon: Icons.emoji_events_outlined,
            label: 'Early completion bonus',
            points: 5,
          ),
        ],
      ),
    );
  }
}

class BonusItem extends StatelessWidget {
  final String itemKey;
  final IconData icon;
  final String label;
  final int points;
  final VoidCallback? onCustomTap;
  final bool allowRepeatTap;

  const BonusItem({
    super.key,
    required this.itemKey,
    required this.icon,
    required this.label,
    required this.points,
    this.onCustomTap,
    this.allowRepeatTap = false,
  });

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<StudentCampusController>();

    return Obx(() {
      final isEarned = controller.bonusItemEarned[itemKey] ?? false;
      final displayLabel = itemKey == 'daily_login_streak'
          ? 'Daily login streak: ${controller.loginStreakDays.value} days'
          : label;

      String apiType = '';
      if (itemKey == 'share_social_media') apiType = 'SOCIAL_SHARE';
      if (itemKey == 'daily_login_streak') apiType = 'LOGIN_STREAK';
      if (itemKey == 'early_completion_bonus') apiType = 'EARLY_COMPLETION';
      if (itemKey == 'refer_friend_bonus') apiType = 'REFERRAL';

      final dynamicBonus = controller.bonusData.firstWhere(
        (b) => b.type.toUpperCase() == apiType,
        orElse: () => BonusDataModel(type: '', claimed: false, coins: points),
      );
      final displayPoints = dynamicBonus.coins > 0 ? dynamicBonus.coins : points;

      return GestureDetector(
        onTap: () {
          if (onCustomTap != null && (!isEarned || allowRepeatTap)) {
            onCustomTap!();
            return;
          }
          if (!isEarned) {
            controller.toggleBonusItemEarned(itemKey);
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.ghostWhiteFBFBFE,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(icon, color: AppColors.darkSlateGray2D3142, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  displayLabel,
                  style: const TextStyle(
                    color: AppColors.darkSlateGray2D3142,
                    fontWeight: FontWeight.w700,
                    fontSize: 14.5,
                  ),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isEarned
                      ? AppColors.springGreen00E676
                      : AppColors.black0D0D0D,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isEarned)
                      const Padding(
                        padding: EdgeInsets.only(right: 5),
                        child: Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 15,
                        ),
                      ),
                    Text(
                      '+$displayPoints pts',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _FursaReferFriendSheet extends StatefulWidget {
  final StudentCampusController controller;

  const _FursaReferFriendSheet({required this.controller});

  @override
  State<_FursaReferFriendSheet> createState() => _FursaReferFriendSheetState();
}

class _FursaReferFriendSheetState extends State<_FursaReferFriendSheet> {
  final TextEditingController _searchOrIdController = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    if (widget.controller.friendsForYouList.isEmpty &&
        widget.controller.yourCampusList.isEmpty) {
      widget.controller.fetchFriendsData();
    }
  }

  @override
  void dispose() {
    _searchOrIdController.dispose();
    super.dispose();
  }

  Future<void> _referById(int userId) async {
    final ok = await widget.controller.referFriendToCompetition(userId);
    if (ok && mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final myUserId = Get.isRegistered<StudentProfileController>()
        ? Get.find<StudentProfileController>().userId.value
        : 0;
    final typedUserId = int.tryParse(_query.trim());

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.72,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Refer a Friend to Fursa Zone',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.black1D1D1D,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
            Text(
              'Select a fellow student below or enter their User ID to earn referral bonus points (self-referrals are blocked).',
              style: TextStyle(fontSize: 12.5, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchOrIdController,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search student name or enter User ID...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                if (typedUserId != null && typedUserId > 0) ...[
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: () {
                      if (typedUserId == myUserId) {
                        EasyLoading.showError('You cannot refer yourself.');
                        return;
                      }
                      _referById(typedUserId);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blueViolet9333EA,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      'Refer #$typedUserId',
                      style: const TextStyle(color: Colors.white, fontSize: 12.5),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Obx(() {
                if (widget.controller.isLoadingFriends.value) {
                  return const Center(child: CircularProgressIndicator());
                }

                // Deduplicate campus + suggested students excluding current user
                final seen = <int>{};
                final combined = <StudentCampusFriendsForYouModel>[];
                for (final s in [
                  ...widget.controller.yourCampusList,
                  ...widget.controller.friendsForYouList,
                ]) {
                  if (s.id > 0 && s.id != myUserId && seen.add(s.id)) {
                    combined.add(s);
                  }
                }

                final q = _query.trim().toLowerCase();
                final filtered = q.isEmpty
                    ? combined
                    : combined
                          .where(
                            (s) =>
                                s.name.toLowerCase().contains(q) ||
                                s.uvName.toLowerCase().contains(q) ||
                                '${s.id}'.contains(q),
                          )
                          .toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      typedUserId != null
                          ? 'Tap "Refer #$typedUserId" above to send referral.'
                          : 'No matching students found. You can also type a friend\'s User ID above.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final student = filtered[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: AppColors.lavenderF3E8FF,
                        backgroundImage: student.imageUrl.startsWith('http')
                            ? NetworkImage(student.imageUrl)
                            : null,
                        child: !student.imageUrl.startsWith('http')
                            ? Text(
                                student.name.isNotEmpty
                                    ? student.name[0].toUpperCase()
                                    : 'S',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.blueViolet9333EA,
                                ),
                              )
                            : null,
                      ),
                      title: Text(
                        student.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        student.uvName.isNotEmpty
                            ? '${student.uvName} • ID #${student.id}'
                            : 'Student ID #${student.id}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      trailing: ElevatedButton(
                        onPressed: () => _referById(student.id),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.blueViolet9333EA,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          'Refer',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
