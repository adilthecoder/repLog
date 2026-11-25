import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import '../domain/models.dart';
import '../data/store.dart';

class Portability {
  static const maxBytes = 40 * 1024 * 1024;
  static Future<SecretKey> _key(String password, List<int> salt) => Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 210000,
    bits: 256,
  ).deriveKey(secretKey: SecretKey(utf8.encode(password)), nonce: salt);
  static Future<Uint8List> encode(Json data, String password) async {
    final bytes = utf8.encode(jsonEncode(data));
    if (bytes.length > maxBytes) {
      throw const FormatException('Backup exceeds 40 MB limit.');
    }
    if (password.isEmpty) return Uint8List.fromList(bytes);
    if (password.length < 8) {
      throw const FormatException(
        'Use at least 8 characters for backup encryption.',
      );
    }
    final salt = List<int>.generate(16, (_) => Random.secure().nextInt(256));
    final key = await _key(password, salt);
    final box = await AesGcm.with256bits().encrypt(bytes, secretKey: key);
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'replog-encrypted',
          'version': 1,
          'salt': base64Encode(salt),
          'nonce': base64Encode(box.nonce),
          'mac': base64Encode(box.mac.bytes),
          'data': base64Encode(box.cipherText),
        }),
      ),
    );
  }

  static Future<Json> decode(List<int> bytes, String password) async {
    if (bytes.length > maxBytes * 2) {
      throw const FormatException('File exceeds 80 MB limit.');
    }
    Json j;
    try {
      j = jsonDecode(utf8.decode(bytes)) as Json;
    } catch (_) {
      throw const FormatException('Not a valid RepLog JSON file.');
    }
    if (j['format'] == 'replog-encrypted') {
      if (j['version'] != 1) {
        throw const FormatException('Unsupported encrypted backup version.');
      }
      try {
        final salt = base64Decode(j['salt']);
        final nonce = base64Decode(j['nonce']);
        final mac = base64Decode(j['mac']);
        if (salt.length != 16 || nonce.length != 12 || mac.length != 16) {
          throw const FormatException('Invalid encryption parameters.');
        }
        final plain = await AesGcm.with256bits().decrypt(
          SecretBox(base64Decode(j['data']), nonce: nonce, mac: Mac(mac)),
          secretKey: await _key(password, salt),
        );
        j = jsonDecode(utf8.decode(plain)) as Json;
      } catch (_) {
        throw const FormatException(
          'Incorrect password or damaged encrypted backup.',
        );
      }
    }
    validateBackup(j);
    return j;
  }

  static Future<bool> save(Json data, String password) async {
    final bytes = await encode(data, password);
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Save RepLog backup',
      fileName: 'RepLog-${today()}.${password.isEmpty ? 'json' : 'replog'}',
      bytes: bytes,
    );
    return path != null;
  }

  static Future<Uint8List?> pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      withData: false,
    );
    if (result == null) return null;
    final f = result.files.single;
    if (f.size > maxBytes * 2) {
      throw const FormatException('File is too large.');
    }
    return f.bytes ?? await File(f.path!).readAsBytes();
  }

  static Future<String?> image() async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 80,
    );
    if (f == null) return null;
    final bytes = await f.readAsBytes();
    if (bytes.length > 1000000) {
      throw const FormatException('Choose an image smaller than 1 MB.');
    }
    return base64Encode(bytes);
  }
}
