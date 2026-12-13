const { loadEnv } = require('./crypto');

loadEnv();

const SUPABASE_URL = (process.env.NEXT_PUBLIC_SUPABASE_URL || '').replace(/\/+$/, '');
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

  const res = await fetch(`${SUPABASE_URL}/rest/v1/${table}`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      apikey: SERVICE_KEY,
      Prefer: 'resolution=merge-duplicates,return=minimal',
    },
    body: JSON.stringify(rows),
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

async function syncAll(allFn, verbose = false) {
  if (!isConfigured()) return;
  if (syncing) {
    pendingResync = true;
    return;
  }
  syncing = true;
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
      syncAll(allFn, verbose);
    }
  }
}

function scheduleSync(allFn) {
  if (!isConfigured()) return;
  if (syncTimer) clearTimeout(syncTimer);
  syncTimer = setTimeout(() => {
    syncTimer = null;
    syncAll(allFn, false);
  }, 800);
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

module.exports = { syncAll, scheduleSync };
