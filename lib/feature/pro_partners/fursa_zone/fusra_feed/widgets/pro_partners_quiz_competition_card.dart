import 'package:flutter/material.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/const/appcolors.dart';

class ProPartnersQuizCompetitionCard extends StatelessWidget {
  final String title;
  final String imageUrl;
  final Color tagColor;
  final Color tagTextColor;
  final String tagText;
  final String leftText;
  final String endText;
  final int? reachCount;
  final int? finalistCount;
  final VoidCallback? onTap;

  const ProPartnersQuizCompetitionCard({
    super.key,
    required this.title,
    required this.imageUrl,
    required this.tagColor,
    required this.tagTextColor,
    required this.tagText,
    required this.leftText,
    required this.endText,
    this.reachCount,
    this.finalistCount,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: getTextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: AppColors.darkSlateGray3F3F46,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tagColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: tagTextColor.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Text(
                      tagText,
                      style: getTextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: tagTextColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl,
                  height: 155,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      height: 155,
                      width: double.infinity,
                      color: Colors.blueGrey.withAlpha(35),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.image_outlined,
                        color: AppColors.darkGray9CA3AF,
                        size: 34,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  if (reachCount != null)
                    _metricPill(
                      Icons.visibility_outlined,
                      '$reachCount Reach',
                      const Color(0xFF6366F1),
                    ),
                  _metricPill(
                    Icons.groups_outlined,
                    leftText,
                    const Color(0xFF2563EB),
                  ),
                  if (finalistCount != null)
                    _metricPill(
                      Icons.emoji_events_outlined,
                      '$finalistCount Finalists',
                      const Color(0xFFD97706),
                    ),
                ],
              ),
              if (endText.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      Icons.schedule_outlined,
                      size: 14,
                      color: AppColors.darkGrayA1A1AA,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        endText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: getTextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: AppColors.darkGrayA1A1AA,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _metricPill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
