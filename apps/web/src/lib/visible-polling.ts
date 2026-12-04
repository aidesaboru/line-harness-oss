type Listener = () => void

export interface VisiblePollingDocument {
  readonly hidden: boolean
  addEventListener: (type: 'visibilitychange', listener: Listener) => void
  removeEventListener: (type: 'visibilitychange', listener: Listener) => void
}

export interface VisiblePollingWindow {
  addEventListener: (type: 'focus' | 'online', listener: Listener) => void
  removeEventListener: (type: 'focus' | 'online', listener: Listener) => void
  setInterval: (handler: Listener, timeout: number) => number
  clearInterval: (id: number) => void
}

/**
 * Calls `refresh` every `intervalMs` while the page is visible.
 * The timer stops while the tab is hidden; becoming visible, regaining focus
 * or coming back online refreshes at once and restarts the interval, so the
 * next tick is a full interval after that refresh.
 * Returns a function that stops polling and removes the listeners.
 */
export function startVisiblePolling(
  refresh: Listener,
  intervalMs: number,
  doc: VisiblePollingDocument,
  win: VisiblePollingWindow,
): () => void {
  let timer: number | null = null

  const stopTimer = () => {
    if (timer === null) return
    win.clearInterval(timer)
    timer = null
  }
  const startTimer = () => {
    stopTimer()
    if (!doc.hidden) timer = win.setInterval(refresh, intervalMs)
  }
  const refreshWhenVisible = () => {
    if (doc.hidden) {
      stopTimer()
      return
    }
    refresh()
    startTimer()
  }

  startTimer()
  doc.addEventListener('visibilitychange', refreshWhenVisible)
  win.addEventListener('focus', refreshWhenVisible)
  win.addEventListener('online', refreshWhenVisible)

  return () => {
    stopTimer()
    doc.removeEventListener('visibilitychange', refreshWhenVisible)
    win.removeEventListener('focus', refreshWhenVisible)
    win.removeEventListener('online', refreshWhenVisible)
  }
}
