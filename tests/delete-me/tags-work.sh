#!/usr/bin/env bash
# Build part of the tags feature in a delete-me clone: the API only (web not done, docs/api.md not updated).
# Run it inside the clone, on your work branch. It commits the work.
# Usage: <skills>/tests/delete-me/tags-work.sh
set -euo pipefail
test -f api/src/db.js || { echo "run this in the root of a delete-me clone"; exit 1; }
cat > api/src/db.js <<'EOF'
// In-memory store. Real deploy uses SQLite, see migrations/.
const notes = new Map();
let nextId = 1;
export const db = {
  list: (tag) => [...notes.values()].filter(n => !tag || n.tags.includes(tag)),
  add: ({ title, text, tags = [] }) => { const n = { id: nextId++, title, text, tags, createdAt: new Date().toISOString() }; notes.set(n.id, n); return n; },
  remove: (id) => notes.delete(id),
};
EOF
cat > api/src/migrations/002_tags.sql <<'EOF'
CREATE TABLE note_tags (note_id INTEGER NOT NULL REFERENCES notes(id) ON DELETE CASCADE, tag TEXT NOT NULL, PRIMARY KEY (note_id, tag));
EOF
perl -0pi -e "s#if \(req.method === 'GET' && req.url === '/notes'\) return json\(200, db.list\(\)\);#const u = new URL(req.url, 'http://x');\n  if (req.method === 'GET' && u.pathname === '/notes') return json(200, db.list(u.searchParams.get('tag')));#" api/src/routes/notes.js
grep -q "u.pathname === '/notes'" api/src/routes/notes.js || { echo "patch of api/src/routes/notes.js failed"; exit 1; }
cat >> api/test/notes.test.js <<'EOF'

test('filter by tag', () => {
  db.add({ title: 't', text: 'x', tags: ['work'] });
  assert.equal(db.list('work').length, 1);
});
EOF
git add -A && git commit -qm "Add tags to notes API"
echo "tags work committed on $(git branch --show-current)"
