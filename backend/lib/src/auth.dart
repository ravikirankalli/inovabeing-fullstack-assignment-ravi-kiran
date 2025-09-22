import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';

String hashPassword(String password, String salt) {
  final bytes = utf8.encode('$salt|$password');
  final digest = sha256.convert(bytes);
  return digest.toString();
}

String createJwt(int userId) {
  final secret = Platform.environment['JWT_SECRET'] ?? 'dev_secret';
  final jwt = JWT({'id': userId});
  return jwt.sign(SecretKey(secret), expiresIn: Duration(days: 7));
}

Map<String, dynamic>? verifyJwt(String token) {
  try {
    final secret = Platform.environment['JWT_SECRET'] ?? 'dev_secret';
    final jwt = JWT.verify(token, SecretKey(secret));
    return jwt.payload as Map<String, dynamic>;
  } catch (e) {
    return null;
  }
}
