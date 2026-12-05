import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:tmail_ui_user/features/base/mixin/app_loader_mixin.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/base/setting_detail_view_builder.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/menu/settings_utils.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/model/account_menu_item.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/preferences_controller.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/widgets/preferences_option_item.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/providers/experimental_preferences_revealed_provider.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/widgets/setting_header_widget.dart';
import 'package:tmail_ui_user/main/providers/workplace/fqdn/workplace_fqdn_provider.dart';

class PreferencesView extends GetWidget<PreferencesController> with AppLoaderMixin {
  const PreferencesView({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Obx(() {
          if (!controller.isLoading) {
            return const SizedBox.shrink();
          }
          return Padding(
            padding: SettingsUtils.getSettingProgressBarPadding(
              context,
              controller.responsiveUtils,
            ),
            child: horizontalLoadingWidget,
          );
        }),
        Expanded(
          child: SettingDetailViewBuilder(
            responsiveUtils: controller.responsiveUtils,
            padding: SettingsUtils.getSettingContentWithoutHeaderPadding(
              context,
              controller.responsiveUtils,
            ),
            child: Container(
              color: SettingsUtils.getContentBackgroundColor(
                context, controller.responsiveUtils,
              ),
              decoration: SettingsUtils.getBoxDecorationForContent(
                context,
                controller.responsiveUtils,
              ),
              width: double.infinity,
              padding: controller.responsiveUtils.isDesktop(context)
                ? const EdgeInsets.symmetric(vertical: 30, horizontal: 22)
                : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (controller.responsiveUtils.isWebDesktop(context))
                    SettingHeaderWidget(
                      menuItem: AccountMenuItem.preferences,
                      padding: const EdgeInsets.only(bottom: 21),
                      onMultiClickAction: controller.revealExperimentalPreferences,
                    ),
                  Obx(() {
                    final preferencesContext = controller.preferencesContext;
                    return Consumer(
                      builder: (context, ref, _) {
                        // Options read the Workplace FQDN; rebuild when discovery lands.
                        ref.watch(workplaceFqdnProvider);
                        final experimentalRevealed = ref
                                .watch(experimentalPreferencesRevealedProvider)
                                .asData
                                ?.value ??
                            false;
                        final availableSettingOptions = controller.registry
                            .visible(
                              preferencesContext,
                              experimentalRevealed: experimentalRevealed,
                            );

                        if (availableSettingOptions.isEmpty) {
                          return const SizedBox.shrink();
                        }

                        return Expanded(
                          child: ListView.separated(
                            itemCount: availableSettingOptions.length,
                            itemBuilder: (context, index) {
                              return PreferencesOptionItem(
                                imagePaths: controller.imagePaths,
                                option: availableSettingOptions[index],
                                preferencesContext: preferencesContext,
                                onTapPreferencesOptionAction:
                                    controller.updateStateSettingOption,
                              );
                            },
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 49),
                          ),
                        );
                      },
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}