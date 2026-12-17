import 'package:core/presentation/resources/image_paths.dart';
import 'package:core/utils/platform_info.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:server_settings/server_settings/tmail_server_settings.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/ai_scribe_config.dart';
import 'package:tmail_ui_user/features/manage_account/domain/model/preferences/preferences_setting.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_option.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/model/preference_options.dart';
import 'package:tmail_ui_user/features/manage_account/presentation/preferences/widgets/preferences_option_item.dart';
import 'package:tmail_ui_user/main/localizations/app_localizations_delegate.dart';
import 'package:tmail_ui_user/main/localizations/localization_service.dart';
import 'package:tmail_ui_user/main/providers/privacy_notice/privacy_notice_url_provider.dart';

import '../../../../../fixtures/preference_option_fixtures.dart';

void main() {
  const privacyNoticeUrl = 'https://example.com/privacy';
  const ecosystemPrivacyNoticeUrl = 'https://legal.example.org/ai';
  const linkLabel = 'How your data is processed';
  const urlLauncherChannel = MethodChannel('plugins.flutter.io/url_launcher');
  late List<Map<dynamic, dynamic>> launchCalls;
  late ProviderContainer container;

  final aiOptions = <PreferenceOption>[
    AILabelCategorizationPreferenceOption(FakeUpdateServerSettingInteractor()),
    AIScribePreferenceOption(FakeUpdateLocalSettingsInteractor()),
  ];

  Finder privacyNoticeLink(PreferenceOption option) =>
      find.byKey(ValueKey('${option.id}-privacy-notice-link'));

  Future<void> pumpOptionItem(
    WidgetTester tester,
    PreferenceOption option, {
    PreferencesContext? context,
    String? ecosystemUrl,
  }) async {
    container
        .read(privacyNoticeEcosystemUrlProvider.notifier)
        .setUrl(ecosystemUrl);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: LocalizationService.supportedLocales,
          // The Preferences view lists its options in a ListView.
          home: Scaffold(
            body: ListView(
              children: [
                PreferencesOptionItem(
                  imagePaths: ImagePaths(),
                  option: option,
                  preferencesContext: context ?? preferencesContext(),
                  onTapPreferencesOptionAction: (_, __) {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  PreferencesContext enabledContext() => preferencesContext(
        serverOptions: TMailServerSettingOptions(aiLabelCategorizationEnabled: true),
        localSettings: PreferencesSetting([AIScribeConfig(isEnabled: true)]),
      );

  void usePhoneScreen(WidgetTester tester, {required Locale locale}) {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    tester.platformDispatcher.localesTestValue = [locale];
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
  }

  setUp(() {
    launchCalls = [];
    container = ProviderContainer();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncherChannel, (call) async {
      if (call.method == 'launch' || call.method == 'launchUrl') {
        launchCalls.add(call.arguments as Map<dynamic, dynamic>);
      }
      return true;
    });
  });

  tearDown(() {
    container.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(urlLauncherChannel, null);
    dotenv.clean();
  });

  for (final option in aiOptions) {
    for (final (platform, isWeb, destination) in [
      ('web', true, 'opens in a new tab'),
      ('mobile', false, 'opens in your browser'),
    ]) {
      testWidgets(
        'WHEN a privacy notice is configured on $platform\n'
        'THEN ${option.id} shows the link, named as "$destination"',
        (tester) async {
          PlatformInfo.isTestingForWeb = isWeb;
          addTearDown(() => PlatformInfo.isTestingForWeb = false);
          dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});
          final semantics = tester.ensureSemantics();

          await pumpOptionItem(tester, option);

          expect(
            find.descendant(of: privacyNoticeLink(option), matching: find.text(linkLabel)),
            findsOneWidget,
          );
          expect(
            tester.getSemantics(find.bySemanticsLabel('$linkLabel ($destination)')),
            matchesSemantics(
              label: '$linkLabel ($destination)',
              isLink: true,
              hasTapAction: true,
              hasFocusAction: true,
              isFocusable: true,
            ),
          );
          semantics.dispose();
        },
      );
    }

    testWidgets(
      'WHEN a privacy notice is configured\n'
      'THEN the ${option.id} link has a tap target of at least 24 px high',
      (tester) async {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});

        await pumpOptionItem(tester, option);

        final tapTarget = find.descendant(
          of: privacyNoticeLink(option),
          matching: find.byType(InkWell),
        );
        expect(tester.getSize(tapTarget).height, greaterThanOrEqualTo(24));
      },
    );

    testWidgets(
      'WHEN the privacy notice link of ${option.id} is tapped\n'
      'THEN the configured URL opens in the browser, outside the app',
      (tester) async {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});
        await pumpOptionItem(tester, option);

        await tester.tap(find.text(linkLabel));
        await tester.pump();

        expect(launchCalls, hasLength(1));
        expect(launchCalls.single['url'], privacyNoticeUrl);
        expect(launchCalls.single['useWebView'], isFalse);
        expect(launchCalls.single['useSafariVC'], isFalse);
      },
    );

    testWidgets(
      'WHEN ${option.id} is already on\n'
      'THEN the privacy notice link is still shown and opens',
      (tester) async {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});
        await pumpOptionItem(tester, option, context: enabledContext());
        expect(find.byKey(const ValueKey('setting_option_switch_on')), findsWidgets);

        await tester.tap(find.text(linkLabel));
        await tester.pump();

        expect(launchCalls.single['url'], privacyNoticeUrl);
      },
    );

    testWidgets(
      'WHEN the privacy notice link of ${option.id} is focused with Tab and Enter is pressed\n'
      'THEN the configured URL opens',
      (tester) async {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});
        await pumpOptionItem(tester, option);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(launchCalls.single['url'], privacyNoticeUrl);
      },
    );

    testWidgets(
      'WHEN no app on the phone can open the privacy notice\n'
      'THEN tapping the link of ${option.id} SHOULD NOT throw',
      (tester) async {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(urlLauncherChannel, (_) async => false);
        await pumpOptionItem(tester, option);

        await tester.tap(find.text(linkLabel));
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
    );

    for (final locale in [const Locale('en', 'US'), const Locale('ar')]) {
      testWidgets(
        'WHEN ${option.id} is shown on a 320 px phone at 200 % text size in $locale\n'
        'THEN the explanation, the link and the switch fit without overflow',
        (tester) async {
          usePhoneScreen(tester, locale: locale);
          dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});

          await pumpOptionItem(tester, option);

          expect(tester.takeException(), isNull);
          expect(privacyNoticeLink(option), findsOneWidget);
          expect(
            tester.getRect(privacyNoticeLink(option)).right,
            lessThanOrEqualTo(320),
          );
        },
      );
    }

    testWidgets(
      'WHEN only the ecosystem sets a privacy notice, as in a mobile store build\n'
      'THEN ${option.id} links the ecosystem URL',
      (tester) async {
        dotenv.testLoad();
        await pumpOptionItem(tester, option, ecosystemUrl: ecosystemPrivacyNoticeUrl);

        await tester.tap(find.text(linkLabel));
        await tester.pump();

        expect(launchCalls.single['url'], ecosystemPrivacyNoticeUrl);
      },
    );

    testWidgets(
      'WHEN both the ecosystem and env.file set a privacy notice\n'
      'THEN ${option.id} links the ecosystem URL',
      (tester) async {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});
        await pumpOptionItem(tester, option, ecosystemUrl: ecosystemPrivacyNoticeUrl);

        await tester.tap(find.text(linkLabel));
        await tester.pump();

        expect(launchCalls.single['url'], ecosystemPrivacyNoticeUrl);
      },
    );

    testWidgets(
      'WHEN no privacy notice is configured\n'
      'THEN ${option.id} SHOULD NOT show the link',
      (tester) async {
        dotenv.testLoad();

        await pumpOptionItem(tester, option);

        expect(privacyNoticeLink(option), findsNothing);
        expect(find.text(linkLabel), findsNothing);
      },
    );

    testWidgets(
      'WHEN the configured privacy notice is not http(s)\n'
      'THEN ${option.id} SHOULD NOT show the link',
      (tester) async {
        dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': 'javascript:alert(1)'});

        await pumpOptionItem(tester, option);

        expect(privacyNoticeLink(option), findsNothing);
      },
    );
  }

  testWidgets(
    'WHEN a privacy notice is configured\n'
    'THEN a non-AI option SHOULD NOT show the link',
    (tester) async {
      dotenv.testLoad(mergeWith: {'PRIVACY_NOTICE_URL': privacyNoticeUrl});
      final option = ReadReceiptPreferenceOption(FakeUpdateServerSettingInteractor());

      await pumpOptionItem(tester, option);

      expect(privacyNoticeLink(option), findsNothing);
      expect(find.text(linkLabel), findsNothing);
    },
  );

  testWidgets(
    'the AI options say what they send to the AI service',
    (tester) async {
      dotenv.testLoad();

      await pumpOptionItem(tester, aiOptions[0]);
      expect(
        find.text(
          'Each incoming email, with its content, is sent to the AI service of your organisation to apply your labels using their description. Turn off to stop.',
        ),
        findsOneWidget,
      );

      await pumpOptionItem(tester, aiOptions[1]);
      expect(
        find.text(
          'Use AI to help write and improve your emails. When you use it on selected text, that text is sent to the AI service of your organisation. When you open it from the composer toolbar, the whole email you are writing is sent, quoted messages included.',
        ),
        findsOneWidget,
      );
    },
  );
}
