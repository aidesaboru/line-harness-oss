'use client'
import { useEffect, useRef } from 'react'
import { startVisiblePolling } from '@/lib/visible-polling'

/**
 * Polls with `refresh` every `intervalMs` while `enabled` and the page is
 * visible; see startVisiblePolling for the visibility, focus and reconnect
 * behaviour. The latest `refresh` is always used without restarting the timer,
 * so callers can pass a callback that changes on every render.
 */
export function useVisiblePolling(refresh: () => void, intervalMs: number, enabled = true): void {
  const refreshRef = useRef(refresh)

  useEffect(() => {
    refreshRef.current = refresh
  }, [refresh])

  useEffect(() => {
    if (!enabled) return
    return startVisiblePolling(() => refreshRef.current(), intervalMs, document, window)
  }, [enabled, intervalMs])
}
