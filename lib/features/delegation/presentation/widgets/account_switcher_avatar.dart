import 'package:core/presentation/extensions/string_extension.dart';
import 'package:core/presentation/views/image/avatar_builder.dart';
import 'package:flutter/material.dart';

/// Round initial avatar sized for the account switcher chip or menu tile: the first letter of
/// [name] when it has one, else of [emailAddress]. The color always follows the address.
Widget accountSwitcherAvatar(String emailAddress, double size, {String? name}) {
  // AvatarBuilder always wraps an InkWell that would swallow taps meant for the chip or tile.
  return IgnorePointer(
    child: (AvatarBuilder()
          ..text(avatarInitial(emailAddress, name))
          ..size(size)
          ..avatarColor(emailAddress.gradientColors)
          ..addTextStyle(TextStyle(
            color: Colors.white,
            fontSize: size * 0.44,
            fontWeight: FontWeight.w600,
          )))
        .build(),
  );
}

String avatarInitial(String emailAddress, String? name) {
  final sourceText = avatarSourceText(emailAddress, name);
  return (sourceText.hasLetter ? sourceText : emailAddress).firstCharacterToUpperCase;
}

/// The trimmed [name] when it is not blank, else [emailAddress]: the text an avatar takes its initials from.
String avatarSourceText(String emailAddress, String? name) {
  final trimmedName = name?.trim() ?? '';
  return trimmedName.isNotEmpty ? trimmedName : emailAddress;
}

/// Up to two letter initials of [name], else of [emailAddress] when the name has no letter (e.g. emoji or digits only).
String avatarLetterInitials(String emailAddress, String? name) {
  final nameInitials = avatarSourceText(emailAddress, name).firstLetterToUpperCase;
  return nameInitials.hasLetter ? nameInitials : emailAddress.firstLetterToUpperCase;
}
