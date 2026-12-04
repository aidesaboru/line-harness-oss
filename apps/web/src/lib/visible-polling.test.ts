import { describe, expect, it, vi } from 'vitest'
import {
  startVisiblePolling,
  type VisiblePollingDocument,
  type VisiblePollingWindow,
} from './visible-polling'

function fakeBrowser(initiallyHidden = false) {
  const listeners = new Map<string, Set<() => void>>()
  const timers = new Map<number, { handler: () => void; timeout: number }>()
  let nextTimerId = 1
  let hidden = initiallyHidden

  const on = (type: string, listener: () => void) => {
    const set = listeners.get(type) ?? new Set()
    set.add(listener)
    listeners.set(type, set)
  }
  const off = (type: string, listener: () => void) => listeners.get(type)?.delete(listener)

  const doc: VisiblePollingDocument = {
    get hidden() {
      return hidden
    },
    addEventListener: on,
    removeEventListener: off,
  }
  const win: VisiblePollingWindow = {
    addEventListener: on,
    removeEventListener: off,
    setInterval: (handler, timeout) => {
      const id = nextTimerId++
      timers.set(id, { handler, timeout })
      return id
    },
    clearInterval: (id) => {
      timers.delete(id)
    },
  }

  return {
    doc,
    win,
    timers,
    listenerCount: () => [...listeners.values()].reduce((sum, set) => sum + set.size, 0),
    tick: () => [...timers.values()].forEach((timer) => timer.handler()),
    setHidden: (next: boolean) => {
      hidden = next
      listeners.get('visibilitychange')?.forEach((listener) => listener())
    },
    emit: (type: 'focus' | 'online') => listeners.get(type)?.forEach((listener) => listener()),
  }
}

describe('startVisiblePolling', () => {
  it('refreshes on each interval tick while visible without refreshing at start', () => {
    const browser = fakeBrowser()
    const refresh = vi.fn()

    startVisiblePolling(refresh, 20_000, browser.doc, browser.win)

    expect(refresh).not.toHaveBeenCalled()
    expect([...browser.timers.values()].map((timer) => timer.timeout)).toEqual([20_000])
    browser.tick()
    browser.tick()
    expect(refresh).toHaveBeenCalledTimes(2)
  })

  it('stops the timer while hidden and refreshes once as soon as the page is visible again', () => {
    const browser = fakeBrowser()
    const refresh = vi.fn()
    startVisiblePolling(refresh, 20_000, browser.doc, browser.win)

    browser.setHidden(true)

    expect(browser.timers.size).toBe(0)
    expect(refresh).not.toHaveBeenCalled()

    browser.setHidden(false)

    expect(refresh).toHaveBeenCalledTimes(1)
    expect(browser.timers.size).toBe(1)
  })

  it('does not start a timer when the page starts hidden', () => {
    const browser = fakeBrowser(true)
    const refresh = vi.fn()

    startVisiblePolling(refresh, 30_000, browser.doc, browser.win)
    browser.emit('online')

    expect(browser.timers.size).toBe(0)
    expect(refresh).not.toHaveBeenCalled()
  })

  it('refreshes immediately on focus or reconnect and restarts a single interval', () => {
    const browser = fakeBrowser()
    const refresh = vi.fn()
    startVisiblePolling(refresh, 60_000, browser.doc, browser.win)

    browser.emit('focus')
    browser.emit('online')

    expect(refresh).toHaveBeenCalledTimes(2)
    expect(browser.timers.size).toBe(1)
  })

  it('removes the timer and every listener when stopped', () => {
    const browser = fakeBrowser()
    const refresh = vi.fn()
    const stop = startVisiblePolling(refresh, 20_000, browser.doc, browser.win)

    stop()
    browser.setHidden(false)
    browser.emit('focus')

    expect(browser.timers.size).toBe(0)
    expect(browser.listenerCount()).toBe(0)
    expect(refresh).not.toHaveBeenCalled()
  })
})
