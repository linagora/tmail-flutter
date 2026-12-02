import 'package:flutter_test/flutter_test.dart';
import 'package:workplace/presentation/model/drive_pick_documents.dart';

const _validDocument = {'id': 'ok', 'name': 'ok.pdf', 'size': 100, 'mimeType': 'application/pdf'};

void main() {
  test('returns an empty list for a null payload', () {
    expect(parseDrivePickDocuments(null), isEmpty);
  });

  test('throws FormatException for a non-list payload', () {
    expect(() => parseDrivePickDocuments(1), throwsFormatException);
  });

  test('parses all document fields', () {
    final documents = parseDrivePickDocuments([
      {
        'id': 'doc1',
        'name': 'report.pdf',
        'size': 1024,
        'mimeType': 'application/pdf',
        'sharingLink': 'https://sharing.example.com/file',
        'downloadLink': 'https://download.example.com/file',
      },
    ]);
    expect(documents.length, 1);
    expect(documents.first.id, 'doc1');
    expect(documents.first.name, 'report.pdf');
    expect(documents.first.size, 1024);
    expect(documents.first.mimeType, 'application/pdf');
    expect(documents.first.sharingLink, Uri.parse('https://sharing.example.com/file'));
    expect(documents.first.downloadLink, Uri.parse('https://download.example.com/file'));
  });

  test('parses multiple documents', () {
    final documents = parseDrivePickDocuments([
      {'id': 'd1', 'name': 'a.pdf', 'size': 100, 'mimeType': 'application/pdf'},
      {'id': 'd2', 'name': 'b.png', 'size': 200, 'mimeType': 'image/png'},
    ]);
    expect(documents.length, 2);
    expect(documents.map((d) => d.id), containsAllInOrder(['d1', 'd2']));
  });

  group('document field edge cases', () {
    test('document entry with only required fields parses without error', () {
      final documents = parseDrivePickDocuments([
        {'id': 'd1', 'name': 'file.txt', 'size': 0, 'mimeType': 'text/plain'},
      ]);
      expect(documents.first.sharingLink, isNull);
      expect(documents.first.downloadLink, isNull);
    });

    test('document entry with size zero is valid', () {
      final documents = parseDrivePickDocuments([
        {'id': 'd0', 'name': 'empty.bin', 'size': 0, 'mimeType': 'application/octet-stream'},
      ]);
      expect(documents.first.size, 0);
    });

    test('document list with many items preserves order', () {
      final docs = List.generate(
        10,
        (i) => {'id': 'doc$i', 'name': 'f$i.pdf', 'size': i * 100, 'mimeType': 'application/pdf'},
      );
      final documents = parseDrivePickDocuments(docs);
      expect(documents.length, 10);
      expect(documents.map((d) => d.id), List.generate(10, (i) => 'doc$i'));
    });

    test('malformed document entry is skipped, valid ones kept', () {
      final documents = parseDrivePickDocuments([
        {'id': 'good', 'name': 'ok.pdf', 'size': 100, 'mimeType': 'application/pdf'},
        'not-an-object',
        {'id': 'also-good', 'name': 'ok2.pdf', 'size': 200, 'mimeType': 'image/png'},
      ]);
      expect(documents.length, 2);
      expect(documents.map((d) => d.id), containsAllInOrder(['good', 'also-good']));
    });

    test('document with negative size is filtered out', () {
      final documents = parseDrivePickDocuments([
        {'id': 'bad', 'name': 'bad.pdf', 'size': -1, 'mimeType': 'application/pdf'},
        {'id': 'good', 'name': 'good.pdf', 'size': 100, 'mimeType': 'application/pdf'},
      ]);
      expect(documents.length, 1);
      expect(documents.first.id, 'good');
    });

    test('document with non-http(s) url scheme is filtered out', () {
      final documents = parseDrivePickDocuments([
        {'id': 'unsafe', 'name': 'evil.pdf', 'size': 100, 'mimeType': 'application/pdf', 'downloadLink': 'javascript:alert(1)'},
        {'id': 'safe', 'name': 'safe.pdf', 'size': 100, 'mimeType': 'application/pdf', 'downloadLink': 'https://drive.example.com/file'},
      ]);
      expect(documents.length, 1);
      expect(documents.first.id, 'safe');
    });

    test('document with http url scheme is accepted', () {
      final documents = parseDrivePickDocuments([
        {'id': 'http-doc', 'name': 'file.pdf', 'size': 100, 'mimeType': 'application/pdf', 'downloadLink': 'http://drive.example.com/file'},
      ]);
      expect(documents.length, 1);
    });

    test('document with no url (null links) is accepted', () {
      final documents = parseDrivePickDocuments([
        {'id': 'no-url', 'name': 'file.pdf', 'size': 100, 'mimeType': 'application/pdf'},
      ]);
      expect(documents.length, 1);
    });
  });

  group('missing required fields', () {
    test('document missing id is skipped', () {
      final documents = parseDrivePickDocuments([
        {'name': 'file.pdf', 'size': 100, 'mimeType': 'application/pdf'},
        _validDocument,
      ]);
      expect(documents.length, 1);
      expect(documents.first.id, 'ok');
    });

    test('document missing name is skipped', () {
      final documents = parseDrivePickDocuments([
        {'id': 'bad', 'size': 100, 'mimeType': 'application/pdf'},
        _validDocument,
      ]);
      expect(documents.length, 1);
      expect(documents.first.id, 'ok');
    });

    test('document missing size is skipped', () {
      final documents = parseDrivePickDocuments([
        {'id': 'bad', 'name': 'bad.pdf', 'mimeType': 'application/pdf'},
        _validDocument,
      ]);
      expect(documents.length, 1);
      expect(documents.first.id, 'ok');
    });

    test('document missing mimeType is kept with a null mimeType', () {
      final documents = parseDrivePickDocuments([
        {'id': 'no-mime', 'name': 'no-mime.pdf', 'size': 100},
        _validDocument,
      ]);
      expect(documents.length, 2);
      expect(documents.first.mimeType, isNull);
    });

    test('all documents missing required field → empty list', () {
      final documents = parseDrivePickDocuments([
        {'name': 'a.pdf', 'size': 100, 'mimeType': 'application/pdf'},
        {'id': 'b', 'size': 100, 'mimeType': 'application/pdf'},
      ]);
      expect(documents, isEmpty);
    });
  });
}
