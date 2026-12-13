import 'package:crypto/crypto.dart';

String transferConflictToken(List<int> key, List<int> data) => Hmac(sha256, key).convert(data).toString();

String fileTextSha256(List<int> bytes) => sha256.convert(bytes).toString();
