import 'package:dashflow/shared/ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Fills the screen like an incoming call when somebody assigns a task. The
/// phone rings until this closes.
class NewTaskAlertScreen extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback onOpen;

  const NewTaskAlertScreen({
    super.key,
    required this.title,
    required this.body,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: BrandBackdrop()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xl),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            const IconTile(
                              Icons.task_alt_rounded,
                              color: AppColors.primaryForeground,
                              size: AppSize.hero,
                            ),
                            Gap.xxl,
                            Text(
                              title,
                              textAlign: TextAlign.center,
                              style: AppText.heading.tint(
                                AppColors.primaryForeground,
                              ),
                            ),
                            if (body.isNotEmpty) ...[
                              Gap.s,
                              Text(
                                body,
                                textAlign: TextAlign.center,
                                style: AppText.section.tint(
                                  AppColors.onBrandMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  AppButton(
                    'Open task',
                    kind: AppButtonKind.outline,
                    icon: Icons.arrow_forward_rounded,
                    onPressed: () {
                      Navigator.pop(context);
                      onOpen();
                    },
                  ),
                  Gap.m,
                  AppButton(
                    'Later',
                    kind: AppButtonKind.onBrand,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
