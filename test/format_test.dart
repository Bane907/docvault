import 'package:docvault/models/doc_item.dart';
import 'package:docvault/utils/crypto.dart';
import 'package:docvault/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Fmt', () {
    test('formats sizes', () {
      expect(Fmt.size(500), '500 B');
      expect(Fmt.size(1536), '1.5 KB');
      expect(Fmt.size(1048576), '1.0 MB');
    });
    test('formats dates', () {
      expect(Fmt.date(DateTime(2026, 3, 5)), 'Mar 5, 2026');
      expect(Fmt.date(null), '—');
    });
  });

  group('file handling', () {
    test('extension and category', () {
      expect(extOf('Report.Final.PDF'), 'pdf');
      expect(extOf('noext'), '');
      expect(categoryOf('docx'), DocCategory.word);
      expect(categoryOf('xlsx'), DocCategory.excel);
      expect(categoryOf('pptx'), DocCategory.powerpoint);
      expect(categoryOf('webp'), DocCategory.image);
      expect(categoryOf('zip'), DocCategory.other);
    });
    test('validation', () {
      expect(validateFile('a.pdf', 10), isNull);
      expect(validateFile('a.exe', 10), contains('Unsupported'));
      expect(validateFile('a.pdf', 0), 'File is empty');
      expect(validateFile('a.pdf', kMaxBytes + 1), contains('100 MB'));
    });
    test('unsupported formats are not claimed as previewable', () {
      expect(inAppPreviewable('pdf'), isTrue);
      expect(inAppPreviewable('png'), isTrue);
      expect(inAppPreviewable('txt'), isTrue);
      expect(inAppPreviewable('docx'), isFalse);
      expect(inAppPreviewable('xlsx'), isFalse);
      expect(inAppPreviewable('pptx'), isFalse);
    });
  });

  group('input validation', () {
    test('email', () {
      expect(validateEmail('a@b.co'), isNull);
      expect(validateEmail('nope'), isNotNull);
    });
    test('password', () {
      expect(validatePassword('abc12345'), isNull);
      expect(validatePassword('short1'), isNotNull);
      expect(validatePassword('onlyletters'), isNotNull);
    });
  });

  test('DocItem JSON round trip', () {
    final d = DocItem(
      id: 'id1',
      name: 'a.pdf',
      originalName: 'a.pdf',
      ext: 'pdf',
      size: 42,
      storagePath: 'files/id1/a.pdf',
      uploadedAt: DateTime(2026, 1, 2),
      modifiedAt: DateTime(2026, 1, 3),
    );
    final back = DocItem.fromJson(d.toJson());
    expect(back.name, 'a.pdf');
    expect(back.size, 42);
    expect(back.uploadedAt, DateTime(2026, 1, 2));
    expect(d.copyWith(name: 'b.pdf').name, 'b.pdf');
    expect(d.copyWith(name: 'b.pdf').originalName, 'a.pdf');
  });

  group('password hashing', () {
    test('deterministic per salt, different across salts', () {
      final a = hashSecretSync(['secret1', 'saltA']);
      expect(hashSecretSync(['secret1', 'saltA']), a);
      expect(hashSecretSync(['secret1', 'saltB']), isNot(a));
      expect(hashSecretSync(['secret2', 'saltA']), isNot(a));
      expect(a.contains('secret1'), isFalse);
    });
    test('constant-time compare', () {
      expect(constEq('abc', 'abc'), isTrue);
      expect(constEq('abc', 'abd'), isFalse);
      expect(constEq('abc', 'ab'), isFalse);
    });
    test('recovery code format', () {
      final c = newRecoveryCode();
      expect(RegExp(r'^[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}$').hasMatch(c), isTrue);
      expect(normalizeCode(c.toLowerCase()), normalizeCode(c));
      expect(normalizeCode(c).length, 12);
    });
  });
}
