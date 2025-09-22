import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  final String baseUrl;
  ApiClient(this.baseUrl);

  Future<String?> token() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('jwt');
  }

  Future<void> saveToken(String t) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jwt', t);
  }

  Future<Map<String, dynamic>> postAuth(String path, Map body) async {
    final res = await http.post(Uri.parse('$baseUrl$path'),
        headers: {'content-type':'application/json'}, body: jsonEncode(body));
    return jsonDecode(res.body);
  }

  Future<http.Response> get(String path) async {
    final t = await token();
    return http.get(Uri.parse('$baseUrl$path'), headers: {'Authorization': 'Bearer $t'});
  }
  Future<http.Response> post(String path, Map body) async {
    final t = await token();
    return http.post(Uri.parse('$baseUrl$path'), headers: {'Authorization':'Bearer $t','content-type':'application/json'}, body: jsonEncode(body));
  }
}
