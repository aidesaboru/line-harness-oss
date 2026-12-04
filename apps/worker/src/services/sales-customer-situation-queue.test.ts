import { describe, expect, test, vi } from 'vitest';
import {
  processSalesCustomerSituationQueue,
  SALES_CUSTOMER_SITUATION_BUDGET_EXCEEDED,
  SALES_CUSTOMER_SITUATION_DEBOUNCE_MINUTES,
  SALES_CUSTOMER_SITUATION_MAX_ATTEMPTS,
  SalesCustomerSituationQueueProcessError,
} from './sales-customer-situation-queue.js';

type QueueState = {
  subjectKind: 'friend' | 'conversation';
  subjectId: string;
  lineAccountId: string;
  queuedAt: string;
  availableAt: string;
  attempts: number;
  lastErrorKind: string | null;
  claimToken: string | null;
  claimedAt: string | null;
};

function d1Result(changes: number): D1Result<unknown> {
  return { success: true, meta: { changes } } as unknown as D1Result<unknown>;
}

function queueDb(initial: QueueState[]) {
  const rows = initial.map((row) => ({ ...row }));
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
        async all<T>() {
          const [, , settledBefore, maxAttempts, limit] = binds;
          return {
            results: rows
              .filter((row) => row.queuedAt <= String(settledBefore) && row.attempts < Number(maxAttempts))
              .slice(0, Number(limit))
              .map((row) => ({
              subject_kind: row.subjectKind,
              subject_id: row.subjectId,
              line_account_id: row.lineAccountId,
              queued_at: row.queuedAt,
              attempts: row.attempts,
            })) as T[],
          };
        },
        async run() {
          if (sql.startsWith('UPDATE sales_customer_situation_queue\n       SET claim_token')) {
            const [claimToken, claimedAt, subjectKind, subjectId, queuedAt] = binds;
            const row = rows.find((candidate) => (
              candidate.subjectKind === subjectKind
              && candidate.subjectId === subjectId
              && candidate.queuedAt === queuedAt
              && candidate.claimToken === null
            ));
            if (!row) return d1Result(0);
            row.claimToken = String(claimToken);
            row.claimedAt = String(claimedAt);
            return d1Result(1);
          }
          if (sql.startsWith('DELETE FROM sales_customer_situation_queue')) {
            const [subjectKind, subjectId, queuedAt, claimToken] = binds;
            const index = rows.findIndex((row) => (
              row.subjectKind === subjectKind
              && row.subjectId === subjectId
              && row.queuedAt === queuedAt
              && row.claimToken === claimToken
            ));
            if (index < 0) return d1Result(0);
            rows.splice(index, 1);
            return d1Result(1);
          }
          if (sql.startsWith('UPDATE sales_customer_situation_queue\n         SET attempts')) {
            const [kind, availableAt, subjectKind, subjectId, queuedAt, claimToken] = binds;
            const row = rows.find((candidate) => (
              candidate.subjectKind === subjectKind
              && candidate.subjectId === subjectId
              && candidate.queuedAt === queuedAt
              && candidate.claimToken === claimToken
            ));
            if (!row) return d1Result(0);
            row.attempts += 1;
            row.lastErrorKind = String(kind);
            row.availableAt = String(availableAt);
            row.claimToken = null;
            row.claimedAt = null;
            return d1Result(1);
          }
          if (sql.startsWith('UPDATE sales_customer_situation_queue\n           SET last_error_kind')) {
            const [kind, subjectKind, subjectId, queuedAt, claimToken] = binds;
            const row = rows.find((candidate) => (
              candidate.subjectKind === subjectKind
              && candidate.subjectId === subjectId
              && candidate.queuedAt === queuedAt
              && candidate.claimToken === claimToken
            ));
            if (!row) return d1Result(0);
            row.lastErrorKind = String(kind);
            row.claimToken = null;
            row.claimedAt = null;
            return d1Result(1);
          }
          return d1Result(0);
        },
      };
      return statement;
    },
  } as unknown as D1Database;
  return { db, rows, calls };
}

const now = new Date('2026-09-11T00:00:00.000Z');
const dueRow = (overrides: Partial<QueueState> = {}): QueueState => ({
  subjectKind: 'friend',
  subjectId: 'friend-1',
  lineAccountId: 'account-1',
  queuedAt: '2026-09-11T08:40:00.000+09:00',
  availableAt: '2026-09-11T08:41:00.000+09:00',
  attempts: 0,
  lastErrorKind: null,
  claimToken: null,
  claimedAt: null,
  ...overrides,
});

describe('sales customer situation queue', () => {
  test('leases, processes, and removes an unchanged queue item', async () => {
    const harness = queueDb([dueRow()]);
    const processSubject = vi.fn().mockResolvedValue(undefined);

    const result = await processSalesCustomerSituationQueue(harness.db, {
      now,
      processSubject,
    });

    expect(result).toEqual({ scanned: 1, claimed: 1, completed: 1, retried: 0, parked: 0, deferred: 0, superseded: 0, budgetBlocked: false });
    expect(processSubject).toHaveBeenCalledWith({
      subjectKind: 'friend',
      subjectId: 'friend-1',
      lineAccountId: 'account-1',
    });
    expect(harness.rows).toHaveLength(0);
    expect(harness.calls[0].sql).toContain("datetime(claimed_at) <= datetime(?, '-10 minutes')");
  });

  test('releases failures with a bounded kind and exponential retry time', async () => {
    const harness = queueDb([dueRow({ attempts: 1 })]);

    const result = await processSalesCustomerSituationQueue(harness.db, {
      now,
      processSubject: async () => {
        throw new SalesCustomerSituationQueueProcessError('ai_unavailable');
      },
    });

    expect(result).toEqual({ scanned: 1, claimed: 1, completed: 0, retried: 1, parked: 0, deferred: 0, superseded: 0, budgetBlocked: false });
    expect(harness.rows[0]).toMatchObject({
      attempts: 2,
      lastErrorKind: 'ai_unavailable',
      availableAt: '2026-09-11T09:10:00.000+09:00',
      claimToken: null,
      claimedAt: null,
    });
  });

  test('waits until the conversation has been quiet for the debounce period', async () => {
    const lastMessageAt = '2026-09-11T08:50:00.000+09:00';
    const harness = queueDb([dueRow({ queuedAt: lastMessageAt, availableAt: '2026-09-11T08:51:00.000+09:00' })]);
    const processSubject = vi.fn().mockResolvedValue(undefined);
    const minutesAfterLastMessage = (minutes: number) => new Date(
      new Date(lastMessageAt).getTime() + minutes * 60_000,
    );

    const early = await processSalesCustomerSituationQueue(harness.db, {
      now: minutesAfterLastMessage(SALES_CUSTOMER_SITUATION_DEBOUNCE_MINUTES - 1),
      processSubject,
    });
    expect(early.scanned).toBe(0);
    expect(processSubject).not.toHaveBeenCalled();

    const settled = await processSalesCustomerSituationQueue(harness.db, {
      now: minutesAfterLastMessage(SALES_CUSTOMER_SITUATION_DEBOUNCE_MINUTES),
      processSubject,
    });
    expect(settled.completed).toBe(1);
    expect(processSubject).toHaveBeenCalledTimes(1);
    expect(harness.calls[0].sql).toContain('AND datetime(queued_at) <= datetime(?)');
  });

  test('retries quickly twice, then once a day, so a short outage still recovers', async () => {
    const delays: string[] = [];
    for (const attempts of [0, 1, 2, 3]) {
      const harness = queueDb([dueRow({ attempts })]);
      await processSalesCustomerSituationQueue(harness.db, {
        now,
        processSubject: async () => {
          throw new SalesCustomerSituationQueueProcessError('ai_unavailable');
        },
      });
      delays.push(harness.rows[0].availableAt);
    }

    expect(delays).toEqual([
      '2026-09-11T09:05:00.000+09:00',
      '2026-09-11T09:10:00.000+09:00',
      '2026-09-12T09:00:00.000+09:00',
      '2026-09-12T09:00:00.000+09:00',
    ]);
  });

  test('parks a subject after the final failed attempt instead of retrying it forever', async () => {
    const harness = queueDb([dueRow({ attempts: SALES_CUSTOMER_SITUATION_MAX_ATTEMPTS - 1 })]);
    const failing = async () => {
      throw new SalesCustomerSituationQueueProcessError('ai_unavailable');
    };

    const first = await processSalesCustomerSituationQueue(harness.db, { now, processSubject: failing });
    const processSubject = vi.fn(failing);
    const later = await processSalesCustomerSituationQueue(harness.db, {
      now: new Date(now.getTime() + 24 * 60 * 60_000),
      processSubject,
    });

    expect(first).toEqual({ scanned: 1, claimed: 1, completed: 0, retried: 0, parked: 1, deferred: 0, superseded: 0, budgetBlocked: false });
    expect(harness.rows[0]).toMatchObject({ attempts: SALES_CUSTOMER_SITUATION_MAX_ATTEMPTS, lastErrorKind: 'ai_unavailable' });
    expect(later.scanned).toBe(0);
    expect(processSubject).not.toHaveBeenCalled();
    expect(harness.calls[0].sql).toContain('AND attempts < ?');
    expect(harness.calls[0].binds).toContain(SALES_CUSTOMER_SITUATION_MAX_ATTEMPTS);
  });

  test('retries a parked subject again once a new message resets its attempts', async () => {
    const harness = queueDb([dueRow({ attempts: SALES_CUSTOMER_SITUATION_MAX_ATTEMPTS, lastErrorKind: 'ai_unavailable' })]);
    harness.rows[0].attempts = 0;
    const processSubject = vi.fn().mockResolvedValue(undefined);

    const result = await processSalesCustomerSituationQueue(harness.db, { now, processSubject });

    expect(result.completed).toBe(1);
    expect(processSubject).toHaveBeenCalledTimes(1);
  });

  test('leaves every due subject queued without claiming it when the budget gate is closed', async () => {
    const harness = queueDb([dueRow(), dueRow({ subjectId: 'friend-2' })]);
    const budgetGate = vi.fn().mockResolvedValue(false);
    const processSubject = vi.fn();

    const result = await processSalesCustomerSituationQueue(harness.db, { now, budgetGate, processSubject });

    expect(result).toEqual({
      scanned: 2, claimed: 0, completed: 0, retried: 0, parked: 0, deferred: 0, superseded: 0, budgetBlocked: true,
    });
    expect(budgetGate).toHaveBeenCalledTimes(1);
    expect(processSubject).not.toHaveBeenCalled();
    expect(harness.rows.every((row) => row.claimToken === null && row.attempts === 0)).toBe(true);
  });

  test('skips the budget check when nothing is due', async () => {
    const budgetGate = vi.fn().mockResolvedValue(true);

    const result = await processSalesCustomerSituationQueue(queueDb([]).db, { now, budgetGate, processSubject: vi.fn() });

    expect(result.scanned).toBe(0);
    expect(budgetGate).not.toHaveBeenCalled();
  });

  test('defers a subject that hit the budget mid-run without spending one of its attempts', async () => {
    const harness = queueDb([dueRow({ attempts: SALES_CUSTOMER_SITUATION_MAX_ATTEMPTS - 1 })]);

    const result = await processSalesCustomerSituationQueue(harness.db, {
      now,
      budgetGate: async () => true,
      processSubject: async () => {
        throw new SalesCustomerSituationQueueProcessError(SALES_CUSTOMER_SITUATION_BUDGET_EXCEEDED);
      },
    });

    expect(result).toMatchObject({ claimed: 1, deferred: 1, retried: 0, parked: 0 });
    expect(harness.rows[0]).toMatchObject({
      attempts: SALES_CUSTOMER_SITUATION_MAX_ATTEMPTS - 1,
      lastErrorKind: SALES_CUSTOMER_SITUATION_BUDGET_EXCEEDED,
      availableAt: '2026-09-11T08:41:00.000+09:00',
      claimToken: null,
    });
  });

  test('preserves a newer message that arrives while the leased item is processing', async () => {
    const harness = queueDb([dueRow()]);

    const result = await processSalesCustomerSituationQueue(harness.db, {
      now,
      processSubject: async () => {
        harness.rows[0].queuedAt = '2026-09-11T09:00:01.000+09:00';
        harness.rows[0].availableAt = '2026-09-11T09:01:01.000+09:00';
        harness.rows[0].claimToken = null;
        harness.rows[0].claimedAt = null;
      },
    });

    expect(result).toEqual({ scanned: 1, claimed: 1, completed: 0, retried: 0, parked: 0, deferred: 0, superseded: 1, budgetBlocked: false });
    expect(harness.rows).toHaveLength(1);
    expect(harness.rows[0].queuedAt).toBe('2026-09-11T09:00:01.000+09:00');
  });
});
