import 'dart:io';
import 'package:postgres/postgres.dart';

class DatabaseService {
  late PostgreSQLConnection conn;

  DatabaseService._create();

  static DatabaseService fromEnv() {
    final svc = DatabaseService._create();
    final host = Platform.environment['DB_HOST'] ?? 'localhost';
    final port = int.parse(Platform.environment['DB_PORT'] ?? '5432');
    final db = Platform.environment['DB_NAME'] ?? 'inovadb';
    final user = Platform.environment['DB_USER'] ?? 'postgres';
    final pass = Platform.environment['DB_PASS'] ?? 'postgres';
    svc.conn = PostgreSQLConnection(host, port, db, username: user, password: pass);
    return svc;
  }

  Future<void> init() async {
    await conn.open();
    // create tables if not present (simple migration)
    await conn.query('''
      CREATE TABLE IF NOT EXISTS users (
        id SERIAL PRIMARY KEY,
        email TEXT UNIQUE NOT NULL,
        password_hash TEXT NOT NULL,
        created_at TIMESTAMP DEFAULT now()
      );
      CREATE TABLE IF NOT EXISTS campaigns (
        id SERIAL PRIMARY KEY,
        name TEXT NOT NULL,
        meta JSONB,
        created_by INT REFERENCES users(id),
        created_at TIMESTAMP DEFAULT now()
      );
      CREATE TABLE IF NOT EXISTS leads (
        id SERIAL PRIMARY KEY,
        campaign_id INT REFERENCES campaigns(id) ON DELETE CASCADE,
        email TEXT,
        phone TEXT,
        stage TEXT DEFAULT 'new',
        score INT DEFAULT 0,
        meta JSONB,
        created_at TIMESTAMP DEFAULT now(),
        updated_at TIMESTAMP DEFAULT now()
      );
    ''');
  }
}
