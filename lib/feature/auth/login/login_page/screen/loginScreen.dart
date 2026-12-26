// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:msollaally/core/common/styles/global_text_style.dart';
import 'package:msollaally/core/services/plan_upgrade_prompt_service.dart';
import 'package:msollaally/feature/auth/login/login_page/controller/login_controller.dart';
import 'package:msollaally/feature/auth/login/login_page/widgets/login_header.dart';
import 'package:msollaally/feature/auth/login/login_page/widgets/login_form_fields.dart';
import 'package:msollaally/feature/auth/login/login_page/widgets/login_footer.dart';

class LoginScreen extends StatelessWidget {
  LoginScreen({super.key});

  final LoginController loginController = Get.put(
    LoginController(),
    permanent: true,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.sp),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const LoginHeader(),
              Obx(() {
                final bannerMsg =
                    PlanUpgradePromptService.revokedSessionBanner.value;
                if (bannerMsg == null || bannerMsg.isEmpty) {
                  return SizedBox(height: 70.h);
                }
                return Padding(
                  padding: EdgeInsets.only(top: 16.h, bottom: 24.h),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFF59E0B)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.phonelink_erase_rounded,
                          color: Color(0xFFB45309),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            bannerMsg,
                            style: getTextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF92400E),
                              height: 1.35,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: PlanUpgradePromptService.clearRevokedBanner,
                          child: const Icon(
                            Icons.close,
                            size: 18,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              LoginFormFields(loginController: loginController),
              SizedBox(height: 50.h),
              LoginFooter(loginController: loginController),
            ],
          ),
        ),
      ),
    );
  }
}
