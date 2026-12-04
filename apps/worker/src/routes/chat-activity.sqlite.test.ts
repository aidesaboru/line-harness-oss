import { readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import Database from 'better-sqlite3';
import { Hono } from 'hono';
import { afterAll, describe, expect, test } from 'vitest';
import { chats } from './chats.js';
import {
  computeUnansweredInbox,
  countUnanswered,
} from '../services/unanswered-inbox.js';

// Runs the chat list route and the unanswered inbox against a real SQLite
// database built from the production bootstrap (including the 096 triggers),
// and compares them with the messages_log aggregations they used before
// friend_message_activity existed.

const BOOTSTRAP_SQL = readFileSync(
  resolve(dirname(fileURLToPath(import.meta.url)), '../../../../packages/db/bootstrap.sql'),
  'utf8',
);

const LEGACY_INBOX_CANDIDATES_SQL = `
  WITH agg AS (
    SELECT
      friend_id,
      MAX(CASE WHEN direction='incoming' AND (source IS NULL OR source != 'postback') THEN created_at END) AS last_incoming,
      MAX(CASE WHEN direction='outgoing' AND source IN ('manual', 'scheduled_manual', 'line_official') THEN created_at END) AS last_manual,
      MAX(CASE WHEN direction='outgoing' AND source IN
          ('auto_reply','automation','automation_backfill','scenario','broadcast')
        THEN created_at END) AS last_machine
    FROM messages_log
    GROUP BY friend_id
  )
  SELECT f.id AS friend_id, f.display_name, f.picture_url, f.line_account_id,
    COALESCE(la.name, '(未分類)') AS account_name,
    agg.last_incoming, agg.last_manual, agg.last_machine
  FROM friends f
  LEFT JOIN line_accounts la ON la.id = f.line_account_id
  JOIN agg ON agg.friend_id = f.id
  WHERE f.is_following = 1
    AND (la.id IS NULL OR la.is_active = 1)
    AND COALESCE(
      (SELECT is_long_term FROM chats c WHERE c.friend_id = f.id ORDER BY c.created_at DESC LIMIT 1),
      0
    ) = 0
    AND agg.last_incoming IS NOT NULL
    AND (agg.last_manual IS NULL OR agg.last_manual < agg.last_incoming)
  ORDER BY agg.last_incoming ASC`;

const LEGACY_LAST_MANUAL_CTE = `
  WITH last_manual AS (
    SELECT friend_id, MAX(created_at) AS lm
    FROM messages_log
    WHERE direction='outgoing' AND source IN ('manual', 'scheduled_manual', 'line_official')
    GROUP BY friend_id
  )`;

const LEGACY_RECENT_INCOMINGS_SQL = `${LEGACY_LAST_MANUAL_CTE}
  SELECT ml.friend_id, ml.message_type, ml.content, ml.created_at
  FROM messages_log ml
  LEFT JOIN last_manual lm ON lm.friend_id = ml.friend_id
  WHERE ml.direction='incoming'
    AND (ml.source IS NULL OR ml.source != 'postback')
    AND (lm.lm IS NULL OR ml.created_at > lm.lm)
  ORDER BY ml.friend_id, ml.created_at DESC`;

const LEGACY_RECENT_AUTO_REPLY_OUTGOINGS_SQL = `${LEGACY_LAST_MANUAL_CTE}
  SELECT ml.friend_id, ml.created_at
  FROM messages_log ml
  LEFT JOIN last_manual lm ON lm.friend_id = ml.friend_id
  WHERE ml.direction='outgoing'
    AND ml.source='auto_reply'
    AND ml.delivery_type='reply'
    AND (lm.lm IS NULL OR ml.created_at > lm.lm)
  ORDER BY ml.friend_id, ml.created_at ASC`;

const VISIBLE = `(delivery_type IS NULL OR delivery_type != 'test') AND deleted_at IS NULL`;
const LEGACY_CHAT_LIST_SQL = `
  WITH activity AS (
    SELECT friend_id, MAX(created_at) AS last_message_at FROM messages_log WHERE ${VISIBLE} GROUP BY friend_id
    UNION ALL SELECT friend_id, last_message_at FROM chats
    UNION ALL SELECT id AS friend_id, created_at AS last_message_at FROM friends WHERE is_following = 1
  ),
  deduped AS (SELECT friend_id, MAX(last_message_at) AS last_message_at FROM activity GROUP BY friend_id),
  ranked_any AS (
    SELECT friend_id,
      CASE WHEN message_type = 'text' THEN SUBSTR(content, 1, 200) ELSE NULL END AS content,
      direction, message_type, created_at,
      ROW_NUMBER() OVER (PARTITION BY friend_id ORDER BY created_at DESC) AS rn
    FROM messages_log WHERE ${VISIBLE}
  ),
  last_human_reply AS (
    SELECT friend_id, MAX(created_at) AS last_human_reply_at FROM messages_log
    WHERE direction = 'outgoing' AND source IN ('manual', 'scheduled_manual', 'line_official') AND ${VISIBLE}
    GROUP BY friend_id
  ),
  ranked_customer_message AS (
    SELECT friend_id, id, created_at,
      ROW_NUMBER() OVER (PARTITION BY friend_id ORDER BY created_at DESC, id DESC) AS rn
    FROM messages_log WHERE direction = 'incoming' AND message_type != 'postback' AND ${VISIBLE}
  )
  SELECT
    f.id,
    COALESCE(rm.created_at, c.last_message_at) AS lastMessageAt,
    rm.content AS lastMessageContent,
    rm.direction AS lastMessageDirection,
    rm.message_type AS lastMessageType,
    lhr.last_human_reply_at AS lastHumanReplyAt,
    lcm.id AS latestCustomerMessageId,
    lcm.created_at AS latestCustomerMessageAt
  FROM deduped d
  INNER JOIN friends f ON f.id = d.friend_id
  LEFT JOIN chats c ON c.id = (SELECT id FROM chats WHERE friend_id = f.id ORDER BY created_at DESC LIMIT 1)
  LEFT JOIN ranked_any rm ON rm.friend_id = f.id AND rm.rn = 1
  LEFT JOIN last_human_reply lhr ON lhr.friend_id = f.id
  LEFT JOIN ranked_customer_message lcm ON lcm.friend_id = f.id AND lcm.rn = 1
  WHERE (? IS NULL OR f.line_account_id = ?)
  ORDER BY d.last_message_at DESC`;

type SqlRewrite = (sql: string, binds: unknown[]) => string;

function d1(db: Database.Database, rewrite: SqlRewrite = (sql) => sql): D1Database {
  const statement = (sql: string, binds: unknown[]) => ({
    bind: (...args: unknown[]) => statement(sql, args),
    all: async () => ({
      results: db.prepare(rewrite(sql, binds)).all(...binds),
      success: true,
      meta: {},
    }),
    first: async () => db.prepare(rewrite(sql, binds)).get(...binds) ?? null,
  });
  return { prepare: (sql: string) => statement(sql, []) } as unknown as D1Database;
}

// Swaps the three unanswered-inbox queries for their pre-096 versions.
function legacyInboxRewrite(used: Set<string>): SqlRewrite {
  return (sql, binds) => {
    if (!sql.includes('friend_message_activity')) return sql;
    expect(binds).toEqual([]);
    if (sql.includes('FROM friends f')) {
      used.add('candidates');
      return LEGACY_INBOX_CANDIDATES_SQL;
    }
    if (sql.includes("ml.source='auto_reply'")) {
      used.add('autoReplies');
      return LEGACY_RECENT_AUTO_REPLY_OUTGOINGS_SQL;
    }
    used.add('incomings');
    return LEGACY_RECENT_INCOMINGS_SQL;
  };
}

function seededRandom(seed: number): () => number {
  let state = seed;
  return () => {
    state = (state * 1103515245 + 12345) % 2147483648;
    return state / 2147483648;
  };
}

function pick<T>(random: () => number, values: readonly T[]): T {
  return values[Math.floor(random() * values.length)];
}

const FRIEND_COUNT = 10;
const TEXTS = ['在庫はありますか', 'メニュー', 'ありがとうございます', '注文番号を確認してください'];
const SOURCES = [null, 'user', 'postback', 'manual', 'scheduled_manual', 'line_official', 'auto_reply', 'broadcast', 'scenario', 'forms'];

function timestamp(seconds: number): string {
  return new Date(Date.UTC(2026, 11, 1, 0, 0, seconds)).toISOString().replace('Z', '+09:00');
}

function seedDatabase(seed: number): Database.Database {
  const random = seededRandom(seed);
  const db = new Database(':memory:');
  db.exec(BOOTSTRAP_SQL);
  db.exec(`
    INSERT INTO line_accounts (id, channel_id, name, channel_access_token, channel_secret, is_active)
    VALUES ('acc-a', 'ch-a', '本店', 't', 's', 1), ('acc-b', 'ch-b', '支店', 't', 's', 1);
    INSERT INTO auto_replies (id, keyword, match_type, response_content) VALUES ('ar-1', 'メニュー', 'exact', '返信');
  `);
  // Timestamps are unique: the legacy preview ranking had no tie-breaker.
  let clock = 0;
  const next = () => timestamp((clock += 1 + Math.floor(random() * 4)));
  for (let index = 0; index < FRIEND_COUNT; index++) {
    const friendId = `friend-${index}`;
    db.prepare(`
      INSERT INTO friends (id, line_user_id, display_name, is_following, line_account_id, created_at)
      VALUES (?, ?, ?, ?, ?, ?)
    `).run(friendId, `U${index}`, `友だち${index}`, random() < 0.8 ? 1 : 0, pick(random, ['acc-a', 'acc-b']), next());
    if (random() < 0.4) {
      db.prepare(`
        INSERT INTO chats (id, friend_id, status, last_message_at, is_long_term, created_at)
        VALUES (?, ?, 'unread', ?, ?, ?)
      `).run(`chat-${index}`, friendId, next(), random() < 0.2 ? 1 : 0, next());
    }
  }
  const insert = db.prepare(`
    INSERT INTO messages_log (id, friend_id, direction, message_type, content, source, delivery_type, created_at)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?)
  `);
  for (let index = 0; index < 160; index++) {
    const direction = pick(random, ['incoming', 'outgoing'] as const);
    const source = pick(random, SOURCES);
    insert.run(
      `msg-${String(index).padStart(3, '0')}`,
      `friend-${Math.floor(random() * FRIEND_COUNT)}`,
      direction,
      pick(random, ['text', 'text', 'text', 'image', 'postback']),
      pick(random, TEXTS),
      source,
      source === 'auto_reply' ? pick(random, ['reply', 'reply', 'push']) : pick(random, [null, null, 'push', 'test']),
      next(),
    );
  }
  db.prepare(`UPDATE messages_log SET deleted_at = ? WHERE rowid % 9 = 0`).run(next());
  return db;
}

async function chatList(db: Database.Database, lineAccountId: string | null, search?: string) {
  const app = new Hono<{ Bindings: { DB: D1Database }; Variables: { staff: { id: string; name: string; role: 'owner' } } }>();
  app.use('*', async (c, next) => {
    c.set('staff', { id: 'staff-1', name: 'オーナー', role: 'owner' });
    c.env = { DB: d1(db) };
    await next();
  });
  app.route('/', chats);
  const params = new URLSearchParams();
  if (lineAccountId) params.set('lineAccountId', lineAccountId);
  if (search) params.set('q', search);
  const res = await app.request(`/api/chats?${params}`);
  expect(res.status).toBe(200);
  const body = (await res.json()) as { data: Array<Record<string, unknown>> };
  return body.data.filter((item) => item.conversationType === 'user');
}

describe.each([1, 7, 42, 96, 2026])('friend_message_activity on real SQLite (seed %i)', (seed) => {
  const db = seedDatabase(seed);
  afterAll(() => db.close());

  test('unanswered inbox matches the legacy messages_log aggregation', async () => {
    const used = new Set<string>();
    const legacyDb = d1(db, legacyInboxRewrite(used));

    const current = await computeUnansweredInbox(d1(db), { pageSize: 2000 });
    const legacy = await computeUnansweredInbox(legacyDb, { pageSize: 2000 });

    expect(used).toEqual(new Set(['candidates', 'incomings', 'autoReplies']));
    expect(current.total).toBeGreaterThan(0);
    expect(current).toEqual(legacy);
    expect(await countUnanswered(d1(db))).toEqual(await countUnanswered(legacyDb));
  });

  test.each([null, 'acc-a'])('chat list matches the legacy aggregation (account %s)', async (lineAccountId) => {
    const legacyRows = db.prepare(LEGACY_CHAT_LIST_SQL).all(lineAccountId, lineAccountId) as Array<Record<string, unknown>>;
    const legacyUnanswered = await computeUnansweredInbox(d1(db, legacyInboxRewrite(new Set())), { pageSize: 2000 });
    const unansweredAt = new Map(legacyUnanswered.rows.map((row) => [row.friendId, row.lastIncomingAt]));

    const rows = await chatList(db, lineAccountId);

    expect(rows.length).toBeGreaterThan(0);
    expect(rows.map((row) => ({
      id: row.id,
      lastMessageAt: row.lastMessageAt,
      lastMessageContent: row.lastMessageContent,
      lastMessageDirection: row.lastMessageDirection,
      lastMessageType: row.lastMessageType,
      lastHumanReplyAt: row.lastHumanReplyAt,
      latestCustomerMessageId: row.latestCustomerMessageId,
      latestCustomerMessageAt: row.latestCustomerMessageAt,
      needsReply: row.needsReply,
      lastUnansweredAt: row.lastUnansweredAt,
    }))).toEqual(legacyRows.map((row) => ({
      ...row,
      lastMessageContent: row.lastMessageContent || null,
      needsReply: unansweredAt.has(String(row.id)),
      lastUnansweredAt: unansweredAt.get(String(row.id)) ?? null,
    })));
  });

  test('chat list search matches the latest text preview like before', async () => {
    const legacyRows = db.prepare(LEGACY_CHAT_LIST_SQL).all('acc-a', 'acc-a') as Array<Record<string, unknown>>;

    const rows = await chatList(db, 'acc-a', '在庫');

    expect(rows.map((row) => row.id)).toEqual(
      legacyRows
        .filter((row) => String(row.lastMessageContent ?? '').includes('在庫'))
        .map((row) => row.id),
    );
  });
});
