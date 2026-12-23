import 'package:core/presentation/constants/constants_ui.dart';
import 'package:core/presentation/utils/theme_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:linagora_design_flutter/style/linagora_text_theme.dart';

// Kept apart from theme_utils_test.dart: ConstantsUI.fontFamilyFallback and
// the ThemeUtils styles are static finals, read once per test isolate. The
// test binding reports Android, so this file sees the mobile values.
void main() {
  group('Passing a null fontFamilyFallback', () {
    const inherited = TextStyle(
      fontFamily: 'packages/linagora_design_flutter/TwakeInter',
      fontFamilyFallback: ['packages/linagora_design_flutter/Roboto'],
    );

    test('TextTheme.apply keeps the fallback the style already has', () {
      final theme = const TextTheme(bodyMedium: inherited)
          .apply(fontFamilyFallback: null);

      expect(
        theme.bodyMedium?.fontFamilyFallback,
        inherited.fontFamilyFallback,
      );
    });

    test('TextStyle.copyWith keeps the fallback the style already has', () {
      expect(
        inherited.copyWith(fontFamilyFallback: null).fontFamilyFallback,
        inherited.fontFamilyFallback,
      );
    });
  });

  group('ThemeUtils.buildAppTheme on mobile', () {
    test('has no fallback chain to apply', () {
      expect(ConstantsUI.fontFamilyFallback, isNull);
    });

    testWidgets(
      'text theme slots carry no fallback from the design system',
      (tester) async {
        final theme = await _buildTheme(tester);
        final textTheme = theme.textTheme;
        final slots = <String, TextStyle?>{
          'displayLarge': textTheme.displayLarge,
          'displayMedium': textTheme.displayMedium,
          'displaySmall': textTheme.displaySmall,
          'headlineLarge': textTheme.headlineLarge,
          'headlineMedium': textTheme.headlineMedium,
          'headlineSmall': textTheme.headlineSmall,
          'titleLarge': textTheme.titleLarge,
          'titleMedium': textTheme.titleMedium,
          'titleSmall': textTheme.titleSmall,
          'labelLarge': textTheme.labelLarge,
          'labelMedium': textTheme.labelMedium,
          'labelSmall': textTheme.labelSmall,
          'bodyLarge': textTheme.bodyLarge,
          'bodyMedium': textTheme.bodyMedium,
          'bodySmall': textTheme.bodySmall,
        };

        slots.forEach(_expectNoFallback);
      },
    );

    testWidgets(
      'typography extension slots carry no fallback from the design system',
      (tester) async {
        final theme = await _buildTheme(tester);
        final extension = theme.extension<LinagoraTextThemeExtension>();
        expect(extension, isNotNull);

        final slots = <String, TextStyle>{
          'titleSemibold': extension!.titleSemibold,
          'titleSmall2': extension.titleSmall2,
          'bodyLargeBold': extension.bodyLargeBold,
          'bodyLarge1': extension.bodyLarge1,
          'bodyLarge2': extension.bodyLarge2,
          'bodyMedium1': extension.bodyMedium1,
          'bodyMedium2': extension.bodyMedium2,
          'bodyMedium3': extension.bodyMedium3,
          'bodyMedium4': extension.bodyMedium4,
        };

        slots.forEach(_expectNoFallback);
      },
    );

    test('legacy text style helpers carry no fallback', () {
      _expectNoFallback(
        'defaultTextStyleInterFont',
        ThemeUtils.defaultTextStyleInterFont,
      );
      _expectNoFallback('textStyleBodyBody1', ThemeUtils.textStyleBodyBody1());
    });
  });
}

Future<ThemeData> _buildTheme(WidgetTester tester) async {
  late ThemeData theme;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) {
          theme = ThemeUtils.buildAppTheme(context);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return theme;
}

// Mobile relies on the platform's own font fallback. Any list here comes from
// the design system, and one built with `package:` names families such as
// `packages/linagora_design_flutter/Roboto` that do not exist.
void _expectNoFallback(String slot, TextStyle? style) {
  expect(style, isNotNull, reason: '$slot is missing from the app theme');
  expect(
    style!.fontFamilyFallback,
    anyOf(isNull, isEmpty),
    reason: '$slot kept a fallback chain on mobile',
  );
}
