import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import Database from 'better-sqlite3'
import { afterEach, beforeEach, describe, expect, it } from 'vitest'

const __dirname = dirname(fileURLToPath(import.meta.url))
const migrationSql = readFileSync(
  join(__dirname, '..', 'migrations', '096_friend_message_activity.sql'),
  'utf8',
)

const FRIEND_IDS = ['f1', 'f2', 'f3', 'f4'] as const

const ACTIVITY_COLUMNS = [
  'last_visible_message_id',
  'last_visible_message_at',
  'last_visible_human_reply_at',
  'last_visible_customer_message_id',
  'last_visible_customer_message_at',
  'last_incoming_at',
  'last_human_reply_at',
  'last_machine_reply_at',
] as const

type ActivityColumn = typeof ACTIVITY_COLUMNS[number]
type Activity = Record<ActivityColumn, string | null>

interface MessageInput {
  id: string
  friend_id: string
  direction: 'incoming' | 'outgoing'
  message_type?: string
  source?: string | null
  delivery_type?: string | null
  deleted_at?: string | null
  created_at: string
}

const EMPTY_ACTIVITY: Activity = Object.fromEntries(
  ACTIVITY_COLUMNS.map((column) => [column, null]),
) as Activity

// The aggregations that the chat list and unanswered inbox ran against
// messages_log before this table existed. The table must reproduce them.
const LEGACY_SQL = {
  chatActivity: `
    SELECT friend_id, MAX(created_at) AS value
    FROM messages_log
    WHERE (delivery_type IS NULL OR delivery_type != 'test')
      AND deleted_at IS NULL
    GROUP BY friend_id`,
  chatPreview: `
    SELECT friend_id, id AS value FROM (
      SELECT friend_id, id,
        ROW_NUMBER() OVER (PARTITION BY friend_id ORDER BY created_at DESC, id DESC) AS rn
      FROM messages_log
      WHERE (delivery_type IS NULL OR delivery_type != 'test')
        AND deleted_at IS NULL
    ) WHERE rn = 1`,
  chatHumanReply: `
    SELECT friend_id, MAX(created_at) AS value
    FROM messages_log
    WHERE direction = 'outgoing'
      AND source IN ('manual', 'scheduled_manual', 'line_official')
      AND (delivery_type IS NULL OR delivery_type != 'test')
      AND deleted_at IS NULL
    GROUP BY friend_id`,
  chatCustomerMessage: `
    SELECT friend_id, id, created_at FROM (
      SELECT friend_id, id, created_at,
        ROW_NUMBER() OVER (PARTITION BY friend_id ORDER BY created_at DESC, id DESC) AS rn
      FROM messages_log
      WHERE direction = 'incoming'
        AND message_type != 'postback'
        AND (delivery_type IS NULL OR delivery_type != 'test')
        AND deleted_at IS NULL
    ) WHERE rn = 1`,
  inboxAgg: `
    SELECT
      friend_id,
      MAX(CASE WHEN direction='incoming' AND (source IS NULL OR source != 'postback') THEN created_at END) AS last_incoming,
      MAX(CASE WHEN direction='outgoing' AND source IN ('manual', 'scheduled_manual', 'line_official') THEN created_at END) AS last_manual,
      MAX(CASE WHEN direction='outgoing' AND source IN
          ('auto_reply','automation','automation_backfill','scenario','broadcast')
        THEN created_at END) AS last_machine
    FROM messages_log
    GROUP BY friend_id`,
}

function createDatabase(): Database.Database {
  const db = new Database(':memory:')
  db.exec(`
    PRAGMA foreign_keys = ON;
    CREATE TABLE friends (id TEXT PRIMARY KEY);
    CREATE TABLE messages_log (
      id TEXT PRIMARY KEY,
      friend_id TEXT NOT NULL REFERENCES friends (id) ON DELETE CASCADE,
      direction TEXT NOT NULL CHECK (direction IN ('incoming', 'outgoing')),
      message_type TEXT NOT NULL,
      content TEXT NOT NULL,
      delivery_type TEXT CHECK (delivery_type IN ('push', 'reply', 'test')),
      source TEXT,
      deleted_at TEXT,
      marked_as_read_at TEXT,
      created_at TEXT NOT NULL
    );
  `)
  const insertFriend = db.prepare('INSERT INTO friends (id) VALUES (?)')
  for (const id of FRIEND_IDS) insertFriend.run(id)
  return db
}

function insertMessage(db: Database.Database, message: MessageInput): void {
  db.prepare(`
    INSERT INTO messages_log (
      id, friend_id, direction, message_type, content, source, delivery_type, deleted_at, created_at
    ) VALUES (?, ?, ?, ?, '本文', ?, ?, ?, ?)
  `).run(
    message.id,
    message.friend_id,
    message.direction,
    message.message_type ?? 'text',
    message.source ?? null,
    message.delivery_type ?? null,
    message.deleted_at ?? null,
    message.created_at,
  )
}

function readActivity(db: Database.Database): Map<string, Activity> {
  const rows = db.prepare(`
    SELECT friend_id, ${ACTIVITY_COLUMNS.join(', ')} FROM friend_message_activity
  `).all() as Array<Activity & { friend_id: string }>
  return new Map(rows.map(({ friend_id, ...activity }) => [friend_id, activity]))
}

function legacyActivity(db: Database.Database): Map<string, Activity> {
  const result = new Map<string, Activity>()
  const entry = (friendId: string): Activity => {
    const existing = result.get(friendId)
    if (existing) return existing
    const created = { ...EMPTY_ACTIVITY }
    result.set(friendId, created)
    return created
  }
  type ValueRow = { friend_id: string; value: string }
  for (const row of db.prepare(LEGACY_SQL.chatActivity).all() as ValueRow[]) {
    entry(row.friend_id).last_visible_message_at = row.value
  }
  for (const row of db.prepare(LEGACY_SQL.chatPreview).all() as ValueRow[]) {
    entry(row.friend_id).last_visible_message_id = row.value
  }
  for (const row of db.prepare(LEGACY_SQL.chatHumanReply).all() as ValueRow[]) {
    entry(row.friend_id).last_visible_human_reply_at = row.value
  }
  type CustomerRow = { friend_id: string; id: string; created_at: string }
  for (const row of db.prepare(LEGACY_SQL.chatCustomerMessage).all() as CustomerRow[]) {
    entry(row.friend_id).last_visible_customer_message_id = row.id
    entry(row.friend_id).last_visible_customer_message_at = row.created_at
  }
  type InboxRow = {
    friend_id: string
    last_incoming: string | null
    last_manual: string | null
    last_machine: string | null
  }
  for (const row of db.prepare(LEGACY_SQL.inboxAgg).all() as InboxRow[]) {
    const activity = entry(row.friend_id)
    activity.last_incoming_at = row.last_incoming
    activity.last_human_reply_at = row.last_manual
    activity.last_machine_reply_at = row.last_machine
  }
  return result
}

function expectActivityToMatchLegacy(db: Database.Database): void {
  const actual = readActivity(db)
  const expected = legacyActivity(db)
  for (const friendId of FRIEND_IDS) {
    expect(actual.get(friendId) ?? EMPTY_ACTIVITY, friendId).toEqual(
      expected.get(friendId) ?? EMPTY_ACTIVITY,
    )
  }
}

// Deterministic pseudo-random generator so a failure is reproducible.
function seededRandom(seed: number): () => number {
  let state = seed
  return () => {
    state = (state * 1103515245 + 12345) % 2147483648
    return state / 2147483648
  }
}

function pick<T>(random: () => number, values: readonly T[]): T {
  return values[Math.floor(random() * values.length)]
}

const SOURCES = [
  null, 'user', 'postback', 'manual', 'scheduled_manual', 'line_official',
  'auto_reply', 'automation', 'automation_backfill', 'scenario', 'broadcast', 'forms',
] as const
const DELIVERY_TYPES = [null, null, 'push', 'reply', 'test'] as const
const MESSAGE_TYPES = ['text', 'text', 'image', 'postback', 'sticker'] as const
// Few distinct timestamps on purpose, so created_at ties are common.
const TIMESTAMPS = Array.from(
  { length: 12 },
  (_, index) => `2026-12-01T10:${String(index).padStart(2, '0')}:00.000`,
)

function randomMessage(random: () => number, index: number): MessageInput {
  return {
    id: `m-${String(Math.floor(random() * 1000)).padStart(3, '0')}-${index}`,
    friend_id: pick(random, FRIEND_IDS),
    direction: pick(random, ['incoming', 'outgoing'] as const),
    message_type: pick(random, MESSAGE_TYPES),
    source: pick(random, SOURCES),
    delivery_type: pick(random, DELIVERY_TYPES),
    deleted_at: random() < 0.1 ? '2026-12-01T11:00:00.000' : null,
    created_at: pick(random, TIMESTAMPS),
  }
}

describe('096_friend_message_activity migration', () => {
  let db: Database.Database

  beforeEach(() => {
    db = createDatabase()
  })

  afterEach(() => db.close())

  it('backfills existing history with the legacy aggregation results', () => {
    const random = seededRandom(96)
    for (let index = 0; index < 200; index++) insertMessage(db, randomMessage(random, index))

    db.exec(migrationSql)

    expect(readActivity(db).size).toBe(new Set(
      (db.prepare('SELECT friend_id FROM messages_log').all() as Array<{ friend_id: string }>)
        .map((row) => row.friend_id),
    ).size)
    expectActivityToMatchLegacy(db)
  })

  it('stays equal to the legacy aggregation across inserts, updates and deletes', () => {
    db.exec(migrationSql)
    const random = seededRandom(2026)

    for (let index = 0; index < 400; index++) {
      const roll = random()
      const ids = (db.prepare('SELECT id FROM messages_log').all() as Array<{ id: string }>)
        .map((row) => row.id)
      if (roll < 0.7 || ids.length === 0) {
        insertMessage(db, randomMessage(random, index))
      } else if (roll < 0.8) {
        db.prepare('UPDATE messages_log SET deleted_at = ? WHERE id = ?')
          .run(random() < 0.7 ? '2026-12-01T11:00:00.000' : null, pick(random, ids))
      } else if (roll < 0.85) {
        db.prepare('UPDATE messages_log SET delivery_type = ?, source = ? WHERE id = ?')
          .run(pick(random, DELIVERY_TYPES), pick(random, SOURCES), pick(random, ids))
      } else if (roll < 0.9) {
        db.prepare('UPDATE messages_log SET created_at = ? WHERE id = ?')
          .run(pick(random, TIMESTAMPS), pick(random, ids))
      } else if (roll < 0.95) {
        db.prepare('UPDATE messages_log SET friend_id = ? WHERE id = ?')
          .run(pick(random, FRIEND_IDS), pick(random, ids))
      } else {
        db.prepare('DELETE FROM messages_log WHERE id = ?').run(pick(random, ids))
      }
      expectActivityToMatchLegacy(db)
    }
  })

  it('keeps test deliveries and unsent messages out of the chat list columns only', () => {
    db.exec(migrationSql)
    insertMessage(db, { id: 'in-1', friend_id: 'f1', direction: 'incoming', source: 'user', created_at: '2026-12-01T09:00:00.000' })
    insertMessage(db, { id: 'reply-1', friend_id: 'f1', direction: 'outgoing', source: 'manual', created_at: '2026-12-01T09:05:00.000' })
    insertMessage(db, { id: 'test-1', friend_id: 'f1', direction: 'outgoing', source: 'manual', delivery_type: 'test', created_at: '2026-12-01T09:10:00.000' })

    expect(readActivity(db).get('f1')).toMatchObject({
      last_visible_message_id: 'reply-1',
      last_visible_message_at: '2026-12-01T09:05:00.000',
      last_visible_human_reply_at: '2026-12-01T09:05:00.000',
      last_human_reply_at: '2026-12-01T09:10:00.000',
    })

    db.prepare(`UPDATE messages_log SET deleted_at = '2026-12-01T09:20:00.000' WHERE id = 'reply-1'`).run()

    expect(readActivity(db).get('f1')).toMatchObject({
      last_visible_message_id: 'in-1',
      last_visible_message_at: '2026-12-01T09:00:00.000',
      last_visible_human_reply_at: null,
      last_human_reply_at: '2026-12-01T09:10:00.000',
    })
  })

  it('separates postback type and postback source like the legacy queries', () => {
    db.exec(migrationSql)
    insertMessage(db, { id: 'text-1', friend_id: 'f2', direction: 'incoming', source: 'user', created_at: '2026-12-01T09:00:00.000' })
    insertMessage(db, { id: 'tap-1', friend_id: 'f2', direction: 'incoming', message_type: 'postback', source: 'postback', created_at: '2026-12-01T09:05:00.000' })

    expect(readActivity(db).get('f2')).toMatchObject({
      last_visible_message_id: 'tap-1',
      last_visible_customer_message_id: 'text-1',
      last_visible_customer_message_at: '2026-12-01T09:00:00.000',
      last_incoming_at: '2026-12-01T09:00:00.000',
    })
  })

  it('does not rewrite the row when only read markers change', () => {
    db.exec(migrationSql)
    insertMessage(db, { id: 'in-1', friend_id: 'f3', direction: 'incoming', source: 'user', created_at: '2026-12-01T09:00:00.000' })
    db.exec(`
      CREATE TABLE activity_writes (friend_id TEXT);
      CREATE TRIGGER count_activity_writes AFTER UPDATE ON friend_message_activity
      BEGIN INSERT INTO activity_writes (friend_id) VALUES (NEW.friend_id); END;
    `)

    db.prepare(`UPDATE messages_log SET marked_as_read_at = '2026-12-01T09:01:00.000' WHERE id = 'in-1'`).run()

    expect(db.prepare('SELECT COUNT(*) AS count FROM activity_writes').get()).toEqual({ count: 0 })
  })

  it('can be applied twice without duplicating objects or rows', () => {
    insertMessage(db, { id: 'in-1', friend_id: 'f4', direction: 'incoming', source: 'user', created_at: '2026-12-01T09:00:00.000' })
    db.exec(migrationSql)
    db.exec(migrationSql)

    expect(readActivity(db).size).toBe(1)
    insertMessage(db, { id: 'in-2', friend_id: 'f4', direction: 'incoming', source: 'user', created_at: '2026-12-01T09:01:00.000' })
    expect(readActivity(db).get('f4')?.last_incoming_at).toBe('2026-12-01T09:01:00.000')
  })
})
