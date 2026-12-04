import 'package:collection/collection.dart';
import 'package:core/presentation/extensions/color_extension.dart';
import 'package:core/utils/app_logger.dart';
import 'package:flutter/material.dart';

extension StringExtension on String {

  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);

  static final RegExp _bidiAndControlCharacters = RegExp(
    r'[\u0000-\u001F\u007F-\u009F\u061C\u200E\u200F\u2028\u2029\u202A-\u202E\u2066-\u2069]',
  );

  /// Removes bidirectional overrides/isolates and control characters so a
  /// crafted file/display name cannot visually reorder its extension
  /// (e.g. "invoice\u202Efdp.exe" shown as "invoiceexe.pdf"). Unlike a
  /// filesystem-safe name, punctuation is preserved for readability.
  String get sanitizedBidiForDisplay =>
      replaceAll(_bidiAndControlCharacters, '');


  /// User-perceived characters (grapheme clusters) holding a letter, so Devanagari marks and conjuncts stay whole.
  static Iterable<String> _letterClusters(String text) => text.characters.where(_letter.hasMatch);

  String get firstLetterToUpperCase {
    try {
      final listWord = split(' ');
      if (listWord.length > 1) {
        final firstLetterOfFirstWord = _letterClusters(listWord[0]).firstOrNull;
        final firstLetterOfSecondWord = _letterClusters(listWord[1]).firstOrNull;

        if (firstLetterOfFirstWord != null && firstLetterOfSecondWord != null) {
          return '${firstLetterOfFirstWord.toUpperCase()}${firstLetterOfSecondWord.toUpperCase()}';
        } else if (firstLetterOfFirstWord != null && firstLetterOfSecondWord == null) {
          return '${firstLetterOfFirstWord.toUpperCase()}${firstLetterOfFirstWord.toUpperCase()}';
        } else if (firstLetterOfFirstWord == null && firstLetterOfSecondWord != null) {
          return '${firstLetterOfSecondWord.toUpperCase()}${firstLetterOfSecondWord.toUpperCase()}';
        } else {
          return '';
        }
      } else {
        final letters = _letterClusters(this).take(2);
        if (letters.isNotEmpty) {
          return letters.join().toUpperCase();
        } else {
          final firstLetter = substring(0, length > 1 ? 2 : 1);
          return firstLetter.toUpperCase();
        }
      }
    } catch (e) {
      logWarning('StringExtension::firstLetterToUpperCase(): $e');
      return '';
    }
  }

  String get firstCharacterToUpperCase => characters.take(1).toString().toUpperCase();

  bool get hasLetter => _letter.hasMatch(this);

  String get fileExtension {
    int dotIndex = lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == length - 1) {
      return '';
    }
    return substring(dotIndex + 1);
  }

  String get imageMimeType {
    switch (fileExtension.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'svg':
        return 'image/svg+xml';
      case 'bmp':
        return 'image/bmp';
      case 'ico':
        return 'image/x-icon';
      case 'tif':
      case 'tiff':
        return 'image/tiff';
      case 'heic':
      case 'heif':
        return 'image/heif';
      case 'avif':
        return 'image/avif';
      default:
        return 'application/octet-stream'; // Unknown type
    }
  }

  List<Color> get gradientColors {
    return AppColor.mapGradientColor[_generateGradientColorIndex()];
  }

  int _generateGradientColorIndex() {
    try {
      if (isNotEmpty && codeUnits.isNotEmpty) {
        return codeUnits.sum % AppColor.mapGradientColor.length;
      } else {
        return 0;
      }
    } catch (e) {
      logWarning('StringExtension::_generateGradientColorIndex(): $e');
      return 0;
    }
  }

  String get trimmed => trim();
}