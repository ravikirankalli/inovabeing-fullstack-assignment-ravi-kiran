-- run once or let backend create tables
CREATE TABLE IF NOT EXISTS users (id serial PRIMARY KEY, email TEXT UNIQUE, password_hash TEXT, created_at TIMESTAMP DEFAULT now());
CREATE TABLE IF NOT EXISTS campaigns (id serial PRIMARY KEY, name TEXT, meta JSONB, created_by INT REFERENCES users(id), created_at TIMESTAMP DEFAULT now());
CREATE TABLE IF NOT EXISTS leads (id serial PRIMARY KEY, campaign_id INT REFERENCES campaigns(id) ON DELETE CASCADE, email TEXT, phone TEXT, stage TEXT DEFAULT 'new', score INT DEFAULT 0, meta JSONB, created_at TIMESTAMP DEFAULT now(), updated_at TIMESTAMP DEFAULT now());
