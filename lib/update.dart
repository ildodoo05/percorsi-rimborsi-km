import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' as sign;
import 'package:http/http.dart' as http;
import 'package:pub_semver/pub_semver.dart';
import 'package:path_provider/path_provider.dart';

const installed = '0.1.0-beta.2';
const repo = 'ildodoo05/percorsi-rimborsi-km';
const publicKey = '82SuGcs15pIne7xPcTVZN/6Z9EwQmvBt2ZKIUkfLzs0=';
const apk = 'Percorsi-Android.apk', setup = 'Percorsi-Windows-Setup.exe';
String? newest(List releases, String current) {
  var max = Version.parse(current);
  String? tag;
  for (final r in releases) {
    final s = r['tag_name'];
    if (r['draft'] != false ||
        s is! String ||
        !RegExp(r'^v\d+\.\d+\.\d+(-beta\.\d+)?$').hasMatch(s))
      continue;
    final v = Version.parse(s.substring(1));
    if (v > max) {
      max = v;
      tag = s;
    }
  }
  return tag;
}

Future<Map> verifyManifest(
  String raw,
  String tag, {
  String key = publicKey,
}) async {
  final envelope = jsonDecode(raw);
  final bytes = base64Decode(envelope['payload']);
  final sig = sign.Signature(
    base64Decode(envelope['signature']),
    publicKey: sign.SimplePublicKey(
      base64Decode(key),
      type: sign.KeyPairType.ed25519,
    ),
  );
  if (!await sign.Ed25519().verify(bytes, signature: sig))
    throw const FormatException();
  final m = jsonDecode(utf8.decode(bytes));
  if (m['tag'] != tag || m['repo'] != repo) throw const FormatException();
  return m;
}

Future<String?> latest() async {
  final r = await http
      .get(
        Uri.https('api.github.com', '/repos/$repo/releases', {
          'per_page': '30',
        }),
        headers: {'User-Agent': 'Percorsi/$installed'},
      )
      .timeout(const Duration(seconds: 15));
  if (r.statusCode != 200) throw const HttpException('GitHub');
  return newest(jsonDecode(r.body), installed);
}

Uri asset(String tag, String filename) =>
    Uri.https('github.com', '/$repo/releases/download/$tag/$filename');
Future<File> fetchUpdate(String tag, String name) async {
  final manifest = await http
      .get(asset(tag, 'update.json'))
      .timeout(const Duration(seconds: 20));
  if (manifest.statusCode != 200) throw const HttpException('Manifest');
  final meta = (await verifyManifest(manifest.body, tag))['files'][name];
  final int size = meta['size'];
  if (size <= 0 || size > 250000000) throw const FormatException();
  final dir = Directory(
    '${(await getTemporaryDirectory()).path}/percorsi-updates',
  );
  await dir.create(recursive: true);
  final f = File('${dir.path}/$tag-$name');
  Future<bool> valid() => sha256
      .bind(f.openRead())
      .first
      .then((d) => d.toString() == meta['sha256']);
  if (await f.exists() && await f.length() == size && await valid()) return f;
  final client = http.Client();
  try {
    final res = await client
        .send(http.Request('GET', asset(tag, name)))
        .timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) throw const HttpException('Download');
    int received = 0;
    final partial = File('${f.path}.part');
    await res.stream
        .timeout(const Duration(seconds: 45))
        .map((chunk) {
          received += chunk.length;
          if (received > size) throw const FormatException();
          return chunk;
        })
        .pipe(partial.openWrite());
    if (received != size ||
        (await sha256.bind(partial.openRead()).first).toString() !=
            meta['sha256'])
      throw const FormatException();
    await partial.rename(f.path);
    return f;
  } finally {
    client.close();
  }
}
