const { loadEnv } = require('./crypto');

loadEnv();

const SUPABASE_URL = (process.env.NEXT_PUBLIC_SUPABASE_URL || '').replace(/\/rest\/v1\/?$/, '').replace(/\/+$/, '');
const SERVICE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || '';

const TABLES = [
  'roles',
  'users',
  'companies',
  'company_packages',
  'package_items',
  'leads',
  'projects',
  'project_items',
  'tasks',
  'comments',
  'attachments',
  'notifications',
  'activity_log',
  'daily_posts',
];

function isConfigured() {
  return Boolean(SUPABASE_URL && SERVICE_KEY && SERVICE_KEY !== 'your-service-role-key-here');
}

async function syncTable(allFn, table, verbose = false) {
  let rows;
  try {
    rows = allFn(`SELECT * FROM ${table}`);
  } catch (err) {
    if (verbose) console.log(`⚠️  Skipping ${table} (not found locally)`);
    return;
  }

  if (!rows || rows.length === 0) {
    if (verbose) console.log(`—  ${table}: 0 rows`);
    return;
  }

  const cleanedRows = rows.map((row) => {
    const clean = { ...row };
    for (const [k, v] of Object.entries(clean)) {
      if (v === '' && (k.endsWith('_at') || k.endsWith('_date') || k === 'due_date' || k === 'completed_at')) {
        clean[k] = null;
      }
    }
    return clean;
  });

  const res = await fetch(`${SUPABASE_URL}/rest/v1/${table}`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      apikey: SERVICE_KEY,
      Prefer: 'resolution=merge-duplicates,return=minimal',
    },
    body: JSON.stringify(cleanedRows),
  });

  if (!res.ok) {
    const text = await res.text();
    console.error(`❌ Supabase sync ${table}: ${res.status} ${text}`);
  } else if (verbose) {
    console.log(`✅ ${table}: synced ${rows.length} rows`);
  }
}

let syncTimer = null;
let syncing = false;
let pendingResync = false;
let activeSyncPromise = null;

async function syncAll(allFn, verbose = false) {
  if (!isConfigured()) return;
  if (syncing) {
    pendingResync = true;
    return activeSyncPromise;
  }
  syncing = true;
  activeSyncPromise = (async () => {
    try {
      for (const table of TABLES) {
        await syncTable(allFn, table, verbose);
      }
    } catch (err) {
      console.error('Supabase sync error:', err.message);
    } finally {
      syncing = false;
      if (pendingResync) {
        pendingResync = false;
        await syncAll(allFn, verbose);
      }
    }
  })();
  return activeSyncPromise;
}

function flushSync() {
  return activeSyncPromise || Promise.resolve();
}

function scheduleSync(allFn) {
  if (!isConfigured()) return;
  if (process.env.VERCEL) {
    syncAll(allFn, false);
    return;
  }
  if (syncTimer) clearTimeout(syncTimer);
  syncTimer = setTimeout(() => {
    syncTimer = null;
    syncAll(allFn, false);
  }, 800);
}

async function pullTable(db, table) {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/${table}?select=*`, {
    headers: {
      apikey: SERVICE_KEY,
    },
  });
  if (!res.ok) return 0;
  const rows = await res.json();
  if (!Array.isArray(rows) || rows.length === 0) return 0;

  const cols = Object.keys(rows[0]);
  const placeholders = cols.map(() => '?').join(', ');
  const stmt = db.prepare(`INSERT OR REPLACE INTO ${table} (${cols.join(', ')}) VALUES (${placeholders})`);

  for (const row of rows) {
    const values = cols.map((c) => {
      const v = row[c];
      if (v === null || v === undefined) return null;
      if (typeof v === 'boolean') return v ? 1 : 0;
      if (typeof v === 'object') return JSON.stringify(v);
      return v;
    });
    stmt.run(...values);
  }
  return rows.length;
}

async function pullAll(db) {
  if (!isConfigured()) return;
  try {
    db.exec('PRAGMA foreign_keys = OFF;');
    for (const table of TABLES) {
      try {
        await pullTable(db, table);
      } catch (err) {
        // Ignore individual table pull errors
      }
    }
    db.exec('PRAGMA foreign_keys = ON;');
  } catch (err) {
    console.error('Supabase pull error:', err.message);
  }
}

if (require.main === module) {
  if (!isConfigured()) {
    console.error('❌ Please set NEXT_PUBLIC_SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in .env');
    process.exit(1);
  }
  const { all } = require('./db');
  console.log(`Syncing local SQLite data to ${SUPABASE_URL}...\n`);
  syncAll(all, true).then(() => {
    console.log('\nDone!');
  });
}

module.exports = { syncAll, scheduleSync, pullAll, flushSync };
