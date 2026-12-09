import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/list_shared_media_file_extension.dart';
import 'package:tmail_ui_user/features/composer/presentation/extensions/shared_media_file_extension.dart';

void main() {
  late Directory sandbox;
  late String shareCacheDirectory;
  late File appFile;

  setUp(() {
    sandbox = Directory.systemTemp.createTempSync('share_confinement_test');
    shareCacheDirectory = (Directory('${sandbox.path}/cache')..createSync()).resolveSymbolicLinksSync();
    appFile = File('${sandbox.path}/app_flutter/data.bin')
      ..createSync(recursive: true)
      ..writeAsStringSync('app data');
  });

  tearDown(() => sandbox.deleteSync(recursive: true));

  File cachedCopy(String name) => File('$shareCacheDirectory/$name')..writeAsStringSync('shared');

  SharedMediaFile share(String path, SharedMediaType type, {String? mimeType}) =>
      SharedMediaFile(path: path, type: type, mimeType: mimeType);

  group('SharedMediaFile.confinedTo', () {
    group('keeps a share copy made directly in the share cache', () {
      for (final type in [SharedMediaType.image, SharedMediaType.video, SharedMediaType.file]) {
        test('as $type', () {
          final copy = share(cachedCopy('photo.bin').path, type);

          expect(copy.confinedTo(shareCacheDirectory), same(copy));
        });
      }

      test('for a copied text-format file, keeping its mime type', () {
        final copy = share(cachedCopy('contact.vcf').path, SharedMediaType.file, mimeType: 'text/vcard');

        expect(copy.confinedTo(shareCacheDirectory), same(copy));
      });
    });

    group('marks a file outside the share cache unreadable', () {
      for (final type in [SharedMediaType.image, SharedMediaType.video, SharedMediaType.file]) {
        test('as $type', () {
          expect(share(appFile.path, type).confinedTo(shareCacheDirectory).type, SharedMediaType.unreadable);
        });
      }

      test('when the path climbs out of the cache with ..', () {
        final path = '$shareCacheDirectory/../app_flutter/data.bin';

        expect(share(path, SharedMediaType.file).confinedTo(shareCacheDirectory).type, SharedMediaType.unreadable);
      });

      test('when a link in the cache points outside it', () {
        final link = Link('$shareCacheDirectory/innocent.pdf')..createSync(appFile.path);

        expect(share(link.path, SharedMediaType.file).confinedTo(shareCacheDirectory).type, SharedMediaType.unreadable);
      });

      test('when it sits in a sub-folder of the cache', () {
        final nested = File('$shareCacheDirectory/attachment/blob/mail.pdf')..createSync(recursive: true);

        expect(share(nested.path, SharedMediaType.file).confinedTo(shareCacheDirectory).type, SharedMediaType.unreadable);
      });

      test('when the path names a folder in the cache', () {
        final folder = Directory('$shareCacheDirectory/folder')..createSync();

        expect(share(folder.path, SharedMediaType.file).confinedTo(shareCacheDirectory).type, SharedMediaType.unreadable);
      });

      test('when the share cache is unknown', () {
        expect(share(cachedCopy('photo.png').path, SharedMediaType.image).confinedTo(null).type, SharedMediaType.unreadable);
      });
    });

    group('keeps literal text as text', () {
      test('when it names an existing app file', () {
        final text = share(appFile.path, SharedMediaType.text, mimeType: 'text/plain');

        expect(text.confinedTo(shareCacheDirectory), same(text));
      });

      test('when it names a copy in the share cache', () {
        final text = share(cachedCopy('contact.vcf').path, SharedMediaType.text, mimeType: 'text/plain');

        expect(text.confinedTo(shareCacheDirectory), same(text));
      });

      test('when it is a sentence', () {
        final text = share('See you at 10', SharedMediaType.text);

        expect(text.confinedTo(shareCacheDirectory), same(text));
      });

      test('when it holds a null byte', () {
        final text = share('a\u0000b', SharedMediaType.text);

        expect(text.confinedTo(shareCacheDirectory), same(text));
      });

      test('when the share cache is unknown', () {
        final text = share(cachedCopy('contact.vcf').path, SharedMediaType.text);

        expect(text.confinedTo(null), same(text));
      });
    });

    for (final type in [SharedMediaType.url, SharedMediaType.mailto, SharedMediaType.unreadable]) {
      test('leaves a $type item as it is', () {
        final item = share(appFile.path, type);

        expect(item.confinedTo(shareCacheDirectory), same(item));
      });
    }
  });

  group('List<SharedMediaFile>', () {
    test('confinedTo confines every item of a multi-item share', () {
      final confined = [
        share(cachedCopy('a.pdf').path, SharedMediaType.file),
        share(appFile.path, SharedMediaType.text, mimeType: 'text/plain'),
        share(appFile.path, SharedMediaType.file),
      ].confinedTo(shareCacheDirectory);

      expect(confined.map((file) => file.type), [
        SharedMediaType.file,
        SharedMediaType.text,
        SharedMediaType.unreadable,
      ]);
    });

    test('attachableFiles keeps images, videos and files only', () {
      final attachable = [
        share('a', SharedMediaType.image),
        share('b', SharedMediaType.video),
        share('c', SharedMediaType.file),
        share('d', SharedMediaType.text),
        share('e', SharedMediaType.url),
        share('f', SharedMediaType.mailto),
        share('g', SharedMediaType.unreadable),
      ].attachableFiles;

      expect(attachable.map((file) => file.path), ['a', 'b', 'c']);
    });
  });
}
