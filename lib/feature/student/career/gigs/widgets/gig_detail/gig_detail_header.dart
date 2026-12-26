import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/utils/responsive.dart';

import '../../controller/gigs_controller.dart';
import '../../model/gigs_model.dart';

class GigDetailHeader extends StatelessWidget {
  const GigDetailHeader({super.key, required this.gig});

  final GigsModel gig;

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<GigsController>()
        ? Get.find<GigsController>()
        : Get.put(GigsController());
    final author = gig.author;
    final hasAvatar =
        author?.profilePicture != null &&
        author!.profilePicture!.startsWith('http');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gig.title,
          style: getTextStyle(
            fontSize: 20.fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (author != null) ...[
          SizedBox(height: 12.height),
          InkWell(
            onTap: author.id > 0
                ? () => controller.openAuthorProfile(author)
                : null,
            borderRadius: BorderRadius.circular(12.radius),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 10.width,
                vertical: 8.height,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12.radius),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18.radius,
                    backgroundColor: Colors.blue.shade100,
                    backgroundImage: hasAvatar
                        ? NetworkImage(author.profilePicture!)
                        : null,
                    child: !hasAvatar
                        ? Text(
                            author.displayName[0].toUpperCase(),
                            style: TextStyle(
                              fontSize: 13.fontSize,
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade700,
                            ),
                          )
                        : null,
                  ),
                  SizedBox(width: 10.width),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                author.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.fontSize,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                            if (author.role != null &&
                                author.role!.isNotEmpty) ...[
                              SizedBox(width: 6.width),
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 7.width,
                                  vertical: 2.height,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(
                                    20.radius,
                                  ),
                                ),
                                child: Text(
                                  author.role!,
                                  style: TextStyle(
                                    fontSize: 10.5.fontSize,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.green.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (author.university != null &&
                            author.university!.name.isNotEmpty)
                          Padding(
                            padding: EdgeInsets.only(top: 2.height),
                            child: Text(
                              author.university!.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.fontSize,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          )
                        else
                          Text(
                            'Tap to view student profile',
                            style: TextStyle(
                              fontSize: 11.5.fontSize,
                              color: Colors.blue.shade600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.grey.shade500,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
