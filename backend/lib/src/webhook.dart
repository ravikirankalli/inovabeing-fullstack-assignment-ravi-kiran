import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'db.dart';

class WebhookHandler {
  final DatabaseService db;
  WebhookHandler(this.db);

  Future<Response> handle(Request req) async {
    final expected = Platform.environment['WEBHOOK_API_KEY'] ?? 'dev_webhook_key';
    final key = req.headers['x-api-key'] ?? req.headers['X-API-KEY'];
    if (key == null || key != expected) {
      return Response.forbidden(jsonEncode({'error':'invalid api key'}), headers: {'content-type':'application/json'});
    }
    try {
      final payload = jsonDecode(await req.readAsString());
      // support single object or array
      final items = payload is List ? payload : [payload];
      final results = [];
      for (final item in items) {
        final campaignId = item['campaign_id'] as int? ?? item['campaignId'];
        if (campaignId == null) continue;
        var email = (item['email'] as String? ?? '').trim().toLowerCase();
        var phone = (item['phone'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
        // dedupe by campaign + (email or phone)
        final rows = await db.conn.query('SELECT id FROM leads WHERE campaign_id=@cid AND (email=@em OR phone=@ph) LIMIT 1',
            substitutionValues: {'cid': campaignId, 'em': email, 'ph': phone});
        int leadId;
        if (rows.isNotEmpty) {
          // update existing
          leadId = rows.first[0] as int;
          await db.conn.query('UPDATE leads SET email=@em,phone=@ph,meta=@meta,updated_at=now() WHERE id=@id',
              substitutionValues: {'em': email, 'ph': phone, 'meta': jsonEncode(item), 'id': leadId});
        } else {
          final score = _scoreLead(email, phone, item);
          final res = await db.conn.query(
              'INSERT INTO leads (campaign_id,email,phone,stage,score,meta) VALUES (@cid,@em,@ph,@st,@score,@meta) RETURNING id',
              substitutionValues: {'cid': campaignId, 'em': email, 'ph': phone, 'st': item['stage'] ?? 'new', 'score': score, 'meta': jsonEncode(item)}
          );
          leadId = res.first[0] as int;
        }
        results.add({'leadId': leadId});
      }
      return Response.ok(jsonEncode({'ingested': results.length, 'results': results}), headers: {'content-type':'application/json'});
    } catch (e) {
      return Response.internalServerError(body: jsonEncode({'error': e.toString()}), headers: {'content-type':'application/json'});
    }
  }

  int _scoreLead(String email, String phone, dynamic item) {
    var score = 0;
    if (email.isNotEmpty) score += 40;
    if (phone.isNotEmpty) score += 40;
    if ((item['company'] ?? '').toString().isNotEmpty) score += 10;
    final stage = (item['stage'] ?? '').toString().toLowerCase();
    if (stage == 'qualified') score += 10;
    return score;
  }
}
