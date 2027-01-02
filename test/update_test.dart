import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:percorsi/update.dart';
import 'package:cryptography/cryptography.dart';

void main() {
  test('Ordine versioni, bozze, stessa versione e downgrade', () {
    final releases = [
      for (final v in [
        'v0.1.0-beta.3',
        'v0.1.0-beta.12',
        'v0.1.0-beta.2',
        'test',
      ])
        {'tag_name': v, 'draft': false},
      {'tag_name': 'v9.0.0', 'draft': true},
    ];
    expect(newest(releases, '0.1.0-beta.2'), 'v0.1.0-beta.12');
    expect(newest(releases, '0.1.0-beta.12'), isNull);
    expect(newest(releases, '0.1.0'), isNull);
  });
  test(
    'Firma Ed25519 e rifiuto di manifest alterato o versione diversa',
    () async {
      final alg = Ed25519();
      final pair = await alg.newKeyPair();
      final key = base64Encode((await pair.extractPublicKey()).bytes);
      final bytes = utf8.encode(jsonEncode({'repo': repo, 'tag': 'v1.0.0'}));
      final signature = await alg.sign(bytes, keyPair: pair);
      final env = {
        'payload': base64Encode(bytes),
        'signature': base64Encode(signature.bytes),
      };
      expect(
        (await verifyManifest(jsonEncode(env), 'v1.0.0', key: key))['repo'],
        repo,
      );
      await expectLater(
        verifyManifest(jsonEncode(env), 'v1.0.1', key: key),
        throwsFormatException,
      );
      env['payload'] = base64Encode([...bytes, 32]);
      await expectLater(
        verifyManifest(jsonEncode(env), 'v1.0.0', key: key),
        throwsFormatException,
      );
    },
  );
}
