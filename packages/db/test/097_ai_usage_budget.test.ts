import { readFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import Database from 'better-sqlite3'
import { afterEach, beforeEach, describe, expect, it } from 'vitest'

const pkgRoot = join(dirname(fileURLToPath(import.meta.url)), '..')
const migrationSql = readFileSync(join(pkgRoot, 'migrations', '097_ai_usage_budget.sql'), 'utf8')

const UPSERT_USAGE = `
  INSERT INTO ai_usage_daily (
    usage_date, feature, model, request_count, unmetered_request_count,
    prompt_tokens, completion_tokens, estimated_prompt_tokens,
    estimated_completion_tokens, neurons, updated_at
  ) VALUES (?, 'sales_customer_situation', 'model-a', ?, ?, ?, ?, 0, 0, ?, '2026-12-05T09:00:00.000+09:00')
  ON CONFLICT(usage_date, feature, model) DO UPDATE SET
    request_count = request_count + excluded.request_count,
    unmetered_request_count = unmetered_request_count + excluded.unmetered_request_count,
    prompt_tokens = prompt_tokens + excluded.prompt_tokens,
    completion_tokens = completion_tokens + excluded.completion_tokens,
    neurons = neurons + excluded.neurons,
    updated_at = excluded.updated_at`

describe('097 AI usage budget', () => {
  let db: Database.Database

  beforeEach(() => {
    db = new Database(':memory:')
    db.exec(migrationSql)
  })

  afterEach(() => db.close())

  it('accumulates usage per JST day, feature, and model', () => {
    db.prepare(UPSERT_USAGE).run('2026-12-05', 1, 0, 3500, 560, 208)
    db.prepare(UPSERT_USAGE).run('2026-12-05', 2, 1, 4000, 600, 230)
    db.prepare(UPSERT_USAGE).run('2026-12-06', 1, 0, 100, 10, 5)

    expect(db.prepare(`
      SELECT usage_date, request_count, unmetered_request_count, prompt_tokens, completion_tokens, neurons
      FROM ai_usage_daily ORDER BY usage_date
    `).all()).toEqual([
      {
        usage_date: '2026-12-05',
        request_count: 3,
        unmetered_request_count: 1,
        prompt_tokens: 7500,
        completion_tokens: 1160,
        neurons: 438,
      },
      {
        usage_date: '2026-12-06',
        request_count: 1,
        unmetered_request_count: 0,
        prompt_tokens: 100,
        completion_tokens: 10,
        neurons: 5,
      },
    ])
  })

  it('supports the Worker budget query for today and the current month', () => {
    db.prepare(UPSERT_USAGE).run('2026-11-30', 1, 0, 1, 1, 9999)
    db.prepare(UPSERT_USAGE).run('2026-12-01', 1, 0, 1, 1, 700)
    db.prepare(UPSERT_USAGE).run('2026-12-05', 1, 0, 1, 1, 400)

    // Same statement as readAiBudgetStatus in apps/worker/src/services/ai-usage-budget.ts.
    expect(db.prepare(`
      SELECT
        COALESCE(SUM(CASE WHEN usage_date = ? THEN neurons ELSE 0 END), 0) AS daily_neurons,
        COALESCE(SUM(neurons), 0) AS monthly_neurons
      FROM ai_usage_daily
      WHERE usage_date >= ? AND usage_date <= ?
    `).get('2026-12-05', '2026-12-01', '2026-12-31')).toEqual({ daily_neurons: 400, monthly_neurons: 1100 })
  })

  it('rejects malformed dates, negative usage, and more unmetered calls than calls', () => {
    expect(() => db.prepare(UPSERT_USAGE).run('2026/12/05', 1, 0, 1, 1, 1)).toThrow(/CHECK/)
    expect(() => db.prepare(UPSERT_USAGE).run('2026-12-05', 1, 0, -1, 1, 1)).toThrow(/CHECK/)
    expect(() => db.prepare(UPSERT_USAGE).run('2026-12-05', 1, 2, 1, 1, 1)).toThrow(/CHECK/)
  })

  it('records each exceeded period only once', () => {
    const insertAlert = db.prepare(`
      INSERT INTO ai_usage_alerts (alert_key, used_neurons, limit_neurons, created_at)
      VALUES (?, ?, ?, '2026-12-05T09:00:00.000+09:00')
      ON CONFLICT(alert_key) DO NOTHING
    `)

    expect(insertAlert.run('daily:2026-12-05', 51000, 50000).changes).toBe(1)
    expect(insertAlert.run('daily:2026-12-05', 52000, 50000).changes).toBe(0)
    expect(insertAlert.run('monthly:2026-12', 610000, 600000).changes).toBe(1)
  })
})
