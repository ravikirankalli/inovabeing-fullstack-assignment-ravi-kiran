import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'db.dart';
import 'auth.dart';
import 'webhook.dart';

class ApiRoutes {
  final DatabaseService db;
  final Router router = Router();

  ApiRoutes(this.db) {
    router.post('/auth/register', _register);
    router.post('/auth/login', _login);

    // Campaigns
    router.get('/campaigns', _listCampaigns);
    router.post('/campaigns', _createCampaign);
    router.put('/campaigns/<id>', _updateCampaign);
    router.delete('/campaigns/<id>', _deleteCampaign);

    // Leads
    router.post('/campaigns/<cid>/leads', _createLead);
    router.get('/leads', _listLeads); // allow ?stage=
    router.put('/leads/<id>', _updateLead);
    router.delete('/leads/<id>', _deleteLead);

    // webhook (no normal JWT protection, but requires X-API-KEY)
    router.post('/webhooks/leads.ingest', WebhookHandler(db).handle);

    // analytics
    router.get('/analytics/dashboard', _dashboard);
  }

  // JWT middleware wrapper (skips endpoints like /auth/* and /webhooks/*)
  Middleware jwtMiddleware() {
    return (Handler innerHandler) {
      return (Request request) async {
        final path = request.requestedUri.path;
        if (path.startsWith('/api/auth') || path.startsWith('/api/webhooks')) {
          return innerHandler(request);
        }
        final authHeader = request.headers['authorization'];
        if (authHeader == null || !authHeader.startsWith('Bearer ')) {
          return Response.forbidden(jsonEncode({'error':'missing token'}), headers: {'content-type':'application/json'});
        }
        final token = authHeader.substring(7);
        final payload = verifyJwt(token);
        if (payload == null) {
          return Response.forbidden(jsonEncode({'error':'invalid token'}), headers: {'content-type':'application/json'});
        }
        // add user to context
        final updated = request.change(context: {'userId': payload['id']});
        return innerHandler(updated);
      };
    };
  }

  // Implementation of handlers (register/login/campaigns/leads/analytics)...
  // For brevity include minimal handler examples; expand in your repository.

  Future<Response> _register(Request req) async {
    final body = jsonDecode(await req.readAsString()) as Map;
    final email = (body['email'] as String).trim().toLowerCase();
    final password = body['password'] as String;
    final salt = DateTime.now().millisecondsSinceEpoch.toString();
    final hash = hashPassword(password, salt);
    try {
      final result = await db.conn.query(
          'INSERT INTO users (email, password_hash) VALUES (@email, @hash) RETURNING id;',
          substitutionValues: {'email': email, 'hash': '$salt:$hash'}
      );
      final userId = result.first[0] as int;
      final token = createJwt(userId);
      return Response.ok(jsonEncode({'token': token}), headers: {'content-type':'application/json'});
    } catch (e) {
      return Response(400, body: jsonEncode({'error':'user exists or bad request'}), headers: {'content-type':'application/json'});
    }
  }

  Future<Response> _login(Request req) async {
    final body = jsonDecode(await req.readAsString()) as Map;
    final email = (body['email'] as String).trim().toLowerCase();
    final password = body['password'] as String;
    final rows = await db.conn.query('SELECT id,password_hash FROM users WHERE email=@email', substitutionValues: {'email': email});
    if (rows.isEmpty) return Response(401, body: jsonEncode({'error':'invalid'}), headers: {'content-type':'application/json'});
    final row = rows.first;
    final stored = (row[1] as String).split(':');
    final salt = stored[0];
    final storedHash = stored[1];
    final hash = hashPassword(password, salt);
    if (hash != storedHash) return Response(401, body: jsonEncode({'error':'invalid'}), headers: {'content-type':'application/json'});
    final token = createJwt(row[0] as int);
    return Response.ok(jsonEncode({'token': token}), headers: {'content-type':'application/json'});
  }

  // TODO: implement campaign and leads handlers (create/read/update/delete) with proper 4xx/5xx codes
  // Example: _createCampaign reads JSON => insert into campaigns => return 201 or 400
  Future<Response> _listCampaigns(Request req) async {
    final rows = await db.conn.query('SELECT id,name,meta,created_at FROM campaigns ORDER BY created_at DESC;');
    final results = rows.map((r) => {'id': r[0], 'name': r[1], 'meta': r[2], 'created_at': r[3].toString()}).toList();
    return Response.ok(jsonEncode(results), headers: {'content-type':'application/json'});
  }

  // Add the rest similarly...
  Future<Response> _createCampaign(Request req) async { /* ... */ return Response.notFound(''); }
  Future<Response> _updateCampaign(Request req, String id) async { /* ... */ return Response.notFound(''); }
  Future<Response> _deleteCampaign(Request req, String id) async { /* ... */ return Response.notFound(''); }
  Future<Response> _createLead(Request req, String cid) async { /* ... */ return Response.notFound(''); }
  Future<Response> _listLeads(Request req) async { /* ... */ return Response.notFound(''); }
  Future<Response> _updateLead(Request req, String id) async { /* ... */ return Response.notFound(''); }
  Future<Response> _deleteLead(Request req, String id) async { /* ... */ return Response.notFound(''); }

  Future<Response> _dashboard(Request req) async {
    // sample KPIs: leads created, qualified rate, win rate, avg lead score
    final total = (await db.conn.query('SELECT COUNT(*) FROM leads')).first[0] as int;
    final qualified = (await db.conn.query("SELECT COUNT(*) FROM leads WHERE stage='qualified'")).first[0] as int;
    final won = (await db.conn.query("SELECT COUNT(*) FROM leads WHERE stage='won'")).first[0] as int;
    final avgScoreRow = (await db.conn.query("SELECT AVG(score) FROM leads")).first[0];
    final avgScore = avgScoreRow == null ? 0 : (avgScoreRow as double).round();
    return Response.ok(jsonEncode({
      'total_leads': total,
      'qualified_rate': total == 0 ? 0 : (qualified / total),
      'win_rate': total == 0 ? 0 : (won / total),
      'avg_lead_score': avgScore
    }), headers: {'content-type':'application/json'});
  }
}
