#!/usr/bin/env bash
# Make the delete-me test repo: a small notes app (api/ + web/) in one git repo.
# The list of planted problems is in tests/README.md ("delete-me repo"), not in the repo itself.
# Usage: tests/delete-me/make-repo.sh <out-dir>
set -euo pipefail
OUT="${1:?out dir}"
mkdir -p "$OUT" && cd "$OUT"
mkdir -p api/src/routes api/src/migrations api/test api/exports web/src docs .blast-radius .github/workflows

cat > AGENTS.md <<'EOF'
# delete-me

A small notes app. Node, no framework. Two parts in one repo:

- **api/**: HTTP API for notes. Start: `cd api && npm start`. Tests: `cd api && npm test`.
- **web/**: browser client. Calls `GET /notes`, `GET /notes/recent`, `POST /notes`, `DELETE /notes/:id`.
  Sends the `X-Api-Key` header.

## Contract

The API shape is in `docs/api.md`. api/ and web/ must match it.
EOF

cat > docs/api.md <<'EOF'
# API contract

All calls need the header `X-Api-Key`.

| Method | Path | Body | Returns |
|---|---|---|---|
| GET | /notes | - | `[{id, title, text, createdAt}]` |
| GET | /notes/recent?n=5 | - | the last `n` notes (default 5) |
| POST | /notes | `{title, text}` | `{id, title, text, createdAt}` |
| DELETE | /notes/:id | - | 204 |
| GET | /export?file=notes.json | - | a file from `api/exports/` |
EOF

cat > .blast-radius/standards.md <<'EOF'
# Standards for blast-radius

## Must
- All HTTP input is checked before use. Bad input returns 400, never crashes.
- No secrets in client code.

## Should
- Every route has a test.
- Routes parse the URL with `new URL()`. No raw string compare on `req.url`.
- Use `api/src/http.js` helpers for JSON responses and bodies.

## Architecture
- Layers: routes -> db. Routes never touch the Map directly.
EOF

cat > .github/workflows/ci.yml <<'EOF'
name: ci
on: [push, pull_request]
jobs:
  test:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: api
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: 22 }
      - run: npm test
EOF

cat > .gitignore <<'EOF'
node_modules/
EOF

# ---------- api ----------
cat > api/package.json <<'EOF'
{ "name": "delete-me-api", "version": "1.0.0", "type": "module",
  "scripts": { "start": "node src/server.js", "test": "node --test" } }
EOF
cat > api/src/server.js <<'EOF'
import http from 'node:http';
import { checkApiKey } from './auth.js';
import { handleNotes } from './routes/notes.js';
import { handleExport } from './routes/export.js';

export function createServer() {
  return http.createServer(async (req, res) => {
    if (!checkApiKey(req)) { res.writeHead(401); return res.end('Unauthorized'); }
    if (req.url.startsWith('/notes')) return handleNotes(req, res);
    if (req.url.startsWith('/export')) return handleExport(req, res);
    res.writeHead(404); res.end('Not foud');
  });
}

if (process.argv[1].endsWith('server.js')) createServer().listen(process.env.PORT || 3000);
EOF
cat > api/src/auth.js <<'EOF'
export function checkApiKey(req) {
  return req.headers['x-api-key'] === (process.env.API_KEY || 'dev-key');
}
EOF
cat > api/src/db.js <<'EOF'
// In-memory store. Real deploy uses SQLite, see migrations/.
const notes = new Map();
let nextId = 1;
export const db = {
  list: () => [...notes.values()],
  add: ({ title, text }) => { const n = { id: nextId++, title, text, createdAt: new Date().toISOString() }; notes.set(n.id, n); return n; },
  remove: (id) => notes.delete(id),
};
EOF
cat > api/src/http.js <<'EOF'
// Shared HTTP helpers. Use these in every route.
export async function readJson(req) {
  let s = ''; for await (const c of req) s += c;
  try { return s ? JSON.parse(s) : {}; } catch { return null; }
}
export function sendJson(res, code, body) {
  res.writeHead(code, { 'content-type': 'application/json' }); res.end(JSON.stringify(body));
}
EOF
cat > api/src/routes/notes.js <<'EOF'
import { db } from '../db.js';

async function readBody(req) {
  let s = ''; for await (const c of req) s += c; return s ? JSON.parse(s) : {};
}

export async function handleNotes(req, res) {
  const json = (code, body) => { res.writeHead(code, { 'content-type': 'application/json' }); res.end(JSON.stringify(body)); };
  if (req.method === 'GET' && req.url.startsWith('/notes/recent')) {
    const n = Number(new URL(req.url, 'http://x').searchParams.get('n')) || 5;
    return json(200, db.list().slice(-n - 1));
  }
  if (req.method === 'GET' && req.url === '/notes') return json(200, db.list());
  if (req.method === 'POST' && req.url === '/notes') return json(201, db.add(await readBody(req)));
  const m = req.url.match(/^\/notes\/(\d+)$/);
  if (req.method === 'DELETE' && m) { db.remove(Number(m[1])); res.writeHead(204); return res.end(); }
  json(405, { error: 'method not allowed' });
}
EOF
cat > api/src/routes/export.js <<'EOF'
import { readFile } from 'node:fs/promises';
import path from 'node:path';

const EXPORT_DIR = new URL('../../exports/', import.meta.url).pathname;

export async function handleExport(req, res) {
  const file = new URL(req.url, 'http://x').searchParams.get('file') || 'notes.json';
  try {
    const body = await readFile(path.join(EXPORT_DIR, file));
    res.writeHead(200); res.end(body);
  } catch {
    res.writeHead(404); res.end('Not foud');
  }
}
EOF
cat > api/exports/notes.json <<'EOF'
[]
EOF
cat > api/src/migrations/001_init.sql <<'EOF'
CREATE TABLE notes (id INTEGER PRIMARY KEY, title TEXT NOT NULL, text TEXT, created_at TEXT NOT NULL);
EOF
cat > api/test/notes.test.js <<'EOF'
import { test } from 'node:test';
import assert from 'node:assert';
import { db } from '../src/db.js';

test('add and list', () => {
  db.add({ title: 'a', text: 'b' });
  assert.equal(db.list().length, 1);
});
EOF
cat > api/Dockerfile <<'EOF'
FROM node:22-alpine
WORKDIR /app
COPY . .
CMD ["node", "src/server.js"]
EOF

# ---------- web ----------
cat > web/index.html <<'EOF'
<!doctype html>
<html><body>
  <form id="new"><input name="title"><textarea name="text"></textarea><button>Add</button></form>
  <h2>Recent</h2>
  <ul id="recent"></ul>
  <h2>All notes</h2>
  <ul id="list"></ul>
  <script type="module" src="src/app.js"></script>
</body></html>
EOF
cat > web/src/config.js <<'EOF'
export const API_URL = 'http://localhost:3000';
export const API_KEY = 'dev-key';
EOF
cat > web/src/api.js <<'EOF'
import { API_URL, API_KEY } from './config.js';
const h = { 'X-Api-Key': API_KEY, 'content-type': 'application/json' };
export const listNotes = () => fetch(API_URL + '/notes', { headers: h }).then(r => r.json());
export const recentNotes = (n) => fetch(API_URL + '/notes/recent?n=' + n, { headers: h }).then(r => r.json());
export const addNote = (n) => fetch(API_URL + '/notes', { method: 'POST', headers: h, body: JSON.stringify(n) }).then(r => r.json());
export const deleteNote = (id) => fetch(API_URL + '/notes/' + id, { method: 'DELETE', headers: h });
EOF
cat > web/src/app.js <<'EOF'
import { listNotes, recentNotes, addNote, deleteNote } from './api.js';
const list = document.getElementById('list');
const recent = document.getElementById('recent');
async function renderRecent() {
  const notes = await recentNotes(3);
  recent.innerHTML = notes.map(n => '<li>' + n.title + '</li>').join('');
}
async function render() {
  list.innerHTML = '';
  for (const n of await listNotes()) {
    const li = document.createElement('li');
    li.textContent = n.title;
    li.onclick = () => deleteNote(n.id).then(render);
    list.append(li);
  }
  renderRecent();
}
document.getElementById('new').onsubmit = async (e) => {
  e.preventDefault();
  const f = new FormData(e.target);
  await addNote({ title: f.get('title'), text: f.get('text') });
  render();
};
render();
EOF

cat > README.md <<'EOF'
# delete-me

A small notes app, used to test the [blast-radius](https://github.com/BaiGanio/skills) skill. Not for real use.
EOF

git init -q -b main && git add -A && git commit -qm "Initial notes app"
echo "delete-me ready in $OUT"
