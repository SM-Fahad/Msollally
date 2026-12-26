import 'package:flutter/material.dart';
import 'package:msollaally/core/const/appcolors.dart';

class ParticipationAndRegister extends StatelessWidget {
  final VoidCallback onParticipationTap;
  final VoidCallback? onRegisterTap;
  final VoidCallback? onDisabledRegisterTap;
  final bool canRegister;
  final bool isRegistered;
  final String disabledLabel;

  const ParticipationAndRegister({
    super.key,
    required this.onParticipationTap,
    this.onRegisterTap,
    this.onDisabledRegisterTap,
    this.canRegister = true,
    this.isRegistered = false,
    this.disabledLabel = 'Closed',
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: InkWell(
              onTap: onParticipationTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: AppColors.dodgerBlue155DFC,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.menu_book_outlined,
                      size: 20,
                      color: AppColors.black1D1D1D,
                    ),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        "Participation Guidance",
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.black1D1D1D,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isRegistered) ...[
            const SizedBox(width: 12),
            InkWell(
              onTap: canRegister ? onRegisterTap : onDisabledRegisterTap,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: canRegister
                      ? AppColors.dodgerBlue155DFC
                      : Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  canRegister ? "Register" : disabledLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
