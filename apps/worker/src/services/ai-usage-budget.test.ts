import { describe, expect, test, vi } from 'vitest';
import {
  alertAiBudgetExceededOnce,
  DEFAULT_AI_BUDGET_LIMITS,
  estimateNeurons,
  parseAiBudgetLimits,
  readAiBudgetStatus,
  recordAiUsage,
  type AiBudgetStatus,
} from './ai-usage-budget.js';

const MODEL = '@cf/meta/llama-3.3-70b-instruct-fp8-fast' as const;
// 2026-12-05 09:00 JST
const now = new Date('2026-12-05T00:00:00.000Z');

type LedgerRow = { usageDate: string; neurons: number; requests: number; unmetered: number };

/** In-memory stand-in for the ai_usage_daily / ai_usage_alerts statements. */
function budgetDb(initialLedger: LedgerRow[] = [], initialAlerts: string[] = []) {
  const ledger = initialLedger.map((row) => ({ ...row }));
  const alerts = new Set(initialAlerts);
  const calls: Array<{ sql: string; binds: unknown[] }> = [];
  const db = {
    prepare(sql: string) {
      let binds: unknown[] = [];
      const statement = {
        bind(...values: unknown[]) {
          binds = values;
          calls.push({ sql, binds });
          return statement;
        },
        async first<T>() {
          if (sql.includes('FROM ai_usage_daily')) {
            const [day, from, to] = binds.map(String);
            const inMonth = ledger.filter((row) => row.usageDate >= from && row.usageDate <= to);
            return {
              daily_neurons: inMonth.filter((row) => row.usageDate === day).reduce((sum, row) => sum + row.neurons, 0),
              monthly_neurons: inMonth.reduce((sum, row) => sum + row.neurons, 0),
            } as T;
          }
          if (sql.includes('FROM ai_usage_alerts')) {
            return (alerts.has(String(binds[0])) ? { found: 1 } : null) as T | null;
          }
          throw new Error(`unexpected first(): ${sql}`);
        },
        async run() {
          if (sql.startsWith('INSERT INTO ai_usage_daily')) {
            const [usageDate, , , requests, unmetered, , , , , neurons] = binds;
            const existing = ledger.find((row) => row.usageDate === usageDate);
            if (existing) {
              existing.requests += Number(requests);
              existing.unmetered += Number(unmetered);
              existing.neurons += Number(neurons);
            } else {
              ledger.push({
                usageDate: String(usageDate),
                requests: Number(requests),
                unmetered: Number(unmetered),
                neurons: Number(neurons),
              });
            }
            return { success: true, meta: { changes: 1 } };
          }
          if (sql.startsWith('INSERT INTO ai_usage_alerts')) {
            alerts.add(String(binds[0]));
            return { success: true, meta: { changes: 1 } };
          }
          throw new Error(`unexpected run(): ${sql}`);
        },
      };
      return statement;
    },
  } as unknown as D1Database;
  return { db, ledger, alerts, calls };
}

function exceededStatus(overrides: Partial<AiBudgetStatus> = {}): AiBudgetStatus {
  return {
    day: '2026-12-05',
    month: '2026-12',
    dailyNeurons: 51_000,
    monthlyNeurons: 120_000,
    limits: DEFAULT_AI_BUDGET_LIMITS,
    exceeded: 'daily',
    ...overrides,
  };
}

describe('estimateNeurons', () => {
  test('matches the Workers AI dashboard total for the last 24 hours before the fix', () => {
    const neurons = estimateNeurons(MODEL, { promptTokens: 5_280_000, completionTokens: 620_000 });

    expect(neurons).toBeGreaterThan(260_000);
    expect(neurons).toBeLessThan(275_000);
  });

  test('rounds a single small call up to a whole neuron', () => {
    expect(estimateNeurons(MODEL, { promptTokens: 1, completionTokens: 0 })).toBe(1);
    expect(estimateNeurons(MODEL, { promptTokens: 0, completionTokens: 0 })).toBe(0);
  });
});

describe('parseAiBudgetLimits', () => {
  test('uses the defaults when the variables are unset or blank', () => {
    expect(parseAiBudgetLimits({})).toEqual(DEFAULT_AI_BUDGET_LIMITS);
    expect(parseAiBudgetLimits({ AI_DAILY_NEURON_LIMIT: ' ' })).toEqual(DEFAULT_AI_BUDGET_LIMITS);
  });

  test('accepts non-negative integers, including 0 as a stop switch', () => {
    expect(parseAiBudgetLimits({ AI_DAILY_NEURON_LIMIT: '0', AI_MONTHLY_NEURON_LIMIT: '900000' }))
      .toEqual({ dailyNeurons: 0, monthlyNeurons: 900_000 });
  });

  test('falls back to the default and names the invalid variable without its value', () => {
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => undefined);

    expect(parseAiBudgetLimits({ AI_DAILY_NEURON_LIMIT: '-1', AI_MONTHLY_NEURON_LIMIT: '1.5' }))
      .toEqual(DEFAULT_AI_BUDGET_LIMITS);
    expect(warn.mock.calls.map(([line]) => JSON.parse(String(line)))).toEqual([
      { event: 'ai_budget_limit_invalid', name: 'AI_DAILY_NEURON_LIMIT' },
      { event: 'ai_budget_limit_invalid', name: 'AI_MONTHLY_NEURON_LIMIT' },
    ]);
    warn.mockRestore();
  });
});

describe('readAiBudgetStatus', () => {
  const limits = { dailyNeurons: 1_000, monthlyNeurons: 5_000 };

  test('sums today and the current JST month only', async () => {
    const harness = budgetDb([
      { usageDate: '2026-11-30', neurons: 9_999, requests: 1, unmetered: 0 },
      { usageDate: '2026-12-01', neurons: 700, requests: 1, unmetered: 0 },
      { usageDate: '2026-12-05', neurons: 400, requests: 1, unmetered: 0 },
    ]);

    const status = await readAiBudgetStatus(harness.db, limits, now);

    expect(status).toMatchObject({ day: '2026-12-05', month: '2026-12', dailyNeurons: 400, monthlyNeurons: 1_100, exceeded: null });
    expect(harness.calls[0].binds).toEqual(['2026-12-05', '2026-12-01', '2026-12-31']);
  });

  test('uses the JST calendar day, not the UTC one', async () => {
    const harness = budgetDb();
    // 2026-12-04T15:30Z is already 2026-12-05 00:30 in JST.
    const status = await readAiBudgetStatus(harness.db, limits, new Date('2026-12-04T15:30:00.000Z'));

    expect(status.day).toBe('2026-12-05');
  });

  test('reports the daily limit once today reaches it', async () => {
    const harness = budgetDb([{ usageDate: '2026-12-05', neurons: 1_000, requests: 1, unmetered: 0 }]);

    expect((await readAiBudgetStatus(harness.db, limits, now)).exceeded).toBe('daily');
  });

  test('reports the monthly limit first because it pauses longer', async () => {
    const harness = budgetDb([
      { usageDate: '2026-12-02', neurons: 4_000, requests: 1, unmetered: 0 },
      { usageDate: '2026-12-05', neurons: 1_000, requests: 1, unmetered: 0 },
    ]);

    expect((await readAiBudgetStatus(harness.db, limits, now)).exceeded).toBe('monthly');
  });

  test('treats an empty ledger as unused budget', async () => {
    const status = await readAiBudgetStatus(budgetDb().db, DEFAULT_AI_BUDGET_LIMITS, now);

    expect(status).toMatchObject({ dailyNeurons: 0, monthlyNeurons: 0, exceeded: null });
  });
});

describe('recordAiUsage', () => {
  test('charges metered and estimated tokens to the JST day', async () => {
    const harness = budgetDb();

    const neurons = await recordAiUsage(harness.db, {
      feature: 'sales_customer_situation',
      model: MODEL,
      requests: 3,
      unmeteredRequests: 1,
      metered: { promptTokens: 7_000, completionTokens: 1_100 },
      estimated: { promptTokens: 6_000, completionTokens: 1_400 },
    }, now);

    expect(neurons).toBe(estimateNeurons(MODEL, { promptTokens: 13_000, completionTokens: 2_500 }));
    expect(harness.ledger).toEqual([{ usageDate: '2026-12-05', requests: 3, unmetered: 1, neurons }]);
    expect(harness.calls[0].binds).toEqual([
      '2026-12-05', 'sales_customer_situation', MODEL, 3, 1, 7_000, 1_100, 6_000, 1_400, neurons,
      '2026-12-05T09:00:00.000+09:00',
    ]);
  });

  test('writes nothing when no AI call was made', async () => {
    const harness = budgetDb();

    const neurons = await recordAiUsage(harness.db, {
      feature: 'sales_customer_situation',
      model: MODEL,
      requests: 0,
      unmeteredRequests: 0,
      metered: { promptTokens: 0, completionTokens: 0 },
      estimated: { promptTokens: 0, completionTokens: 0 },
    }, now);

    expect(neurons).toBe(0);
    expect(harness.calls).toHaveLength(0);
  });
});

describe('alertAiBudgetExceededOnce', () => {
  test('sends one alert per exceeded day', async () => {
    const harness = budgetDb();
    const send = vi.fn().mockResolvedValue(undefined);

    expect(await alertAiBudgetExceededOnce(harness.db, exceededStatus(), send, now)).toBe(true);
    expect(await alertAiBudgetExceededOnce(harness.db, exceededStatus(), send, now)).toBe(false);

    expect(send).toHaveBeenCalledTimes(1);
    expect(send.mock.calls[0][0]).toContain('今日の上限');
    expect(send.mock.calls[0][0]).toContain('明日に自動で再開');
    expect(harness.alerts).toEqual(new Set(['daily:2026-12-05']));
  });

  test('keys the monthly alert by month and says when it resumes', async () => {
    const harness = budgetDb([], ['daily:2026-12-05']);
    const send = vi.fn().mockResolvedValue(undefined);

    await alertAiBudgetExceededOnce(harness.db, exceededStatus({ exceeded: 'monthly', monthlyNeurons: 600_000 }), send, now);

    expect(send.mock.calls[0][0]).toContain('今月の上限');
    expect(send.mock.calls[0][0]).toContain('来月1日に自動で再開');
    expect(harness.alerts.has('monthly:2026-12')).toBe(true);
  });

  test('does not record the alert when sending fails, so the next run retries', async () => {
    const harness = budgetDb();
    const send = vi.fn().mockRejectedValue(new Error('slack_http_500'));

    await expect(alertAiBudgetExceededOnce(harness.db, exceededStatus(), send, now)).rejects.toThrow('slack_http_500');

    expect(harness.alerts.size).toBe(0);
  });

  test('stays quiet while the budget is available', async () => {
    const harness = budgetDb();
    const send = vi.fn();

    expect(await alertAiBudgetExceededOnce(harness.db, exceededStatus({ exceeded: null }), send, now)).toBe(false);
    expect(send).not.toHaveBeenCalled();
    expect(harness.calls).toHaveLength(0);
  });
});
