import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname } from 'node:path';
import type { Page } from '@playwright/test';

/**
 * Browser performance harness for `run-tests.sh --perf` (web equivalent of the
 * Flutter `traceAction` driver). Copy this file once into the target project at
 * `e2e/perf/perf-helper.ts`. It observes Web Vitals and frame jank around a user
 * journey and writes `build/perf_summary.json` for slim parsing.
 */

export type PerfSummary = {
  lcp_ms: number;
  inp_ms: number;
  cls: number;
  tbt_ms: number;
  jank_frame_pct: number;
  frames: number;
};

type LayoutShiftEntry = PerformanceEntry & { hadRecentInput: boolean; value: number };

type Recorder = {
  lcp: number;
  cls: number;
  tbt: number;
  inp: number;
  frameDeltas: number[];
  stop: boolean;
};

export async function collectPerfSummary(
  page: Page,
  journey: () => Promise<void>,
  reportKey = 'perf_summary',
): Promise<PerfSummary> {
  // 1. Start observers and a rAF frame recorder inside the page.
  await page.evaluate(() => {
    const w = window as unknown as { __perf: Recorder };
    const rec: Recorder = { lcp: 0, cls: 0, tbt: 0, inp: 0, frameDeltas: [], stop: false };
    w.__perf = rec;

    new PerformanceObserver((list) => {
      for (const e of list.getEntries()) rec.lcp = Math.max(rec.lcp, e.startTime);
    }).observe({ type: 'largest-contentful-paint', buffered: true });

    new PerformanceObserver((list) => {
      for (const e of list.getEntries() as unknown as LayoutShiftEntry[]) {
        if (!e.hadRecentInput) rec.cls += e.value;
      }
    }).observe({ type: 'layout-shift', buffered: true });

    new PerformanceObserver((list) => {
      for (const e of list.getEntries()) rec.tbt += Math.max(0, e.duration - 50);
    }).observe({ type: 'longtask', buffered: true });

    // Approximation: worst interaction latency observed during the journey.
    new PerformanceObserver((list) => {
      for (const e of list.getEntries()) rec.inp = Math.max(rec.inp, e.duration);
    }).observe({ type: 'event', buffered: true, durationThreshold: 16 } as PerformanceObserverInit);

    let last = performance.now();
    const tick = (now: number) => {
      if (rec.stop) return;
      rec.frameDeltas.push(now - last);
      last = now;
      requestAnimationFrame(tick);
    };
    requestAnimationFrame(tick);
  });

  // 2. Run the user journey (scroll, taps, route switches).
  await journey();
  await page.waitForTimeout(250);

  // 3. Read and stop recorders.
  const raw = await page.evaluate(() => {
    const w = window as unknown as { __perf: Recorder };
    w.__perf.stop = true;
    return { ...w.__perf, frameDeltas: [...w.__perf.frameDeltas] };
  });

  const frames = raw.frameDeltas.length;
  const janky = raw.frameDeltas.filter((d) => d > 33.4).length;
  const summary: PerfSummary = {
    lcp_ms: round(raw.lcp),
    inp_ms: round(raw.inp),
    cls: Number(raw.cls.toFixed(4)),
    tbt_ms: round(raw.tbt),
    jank_frame_pct: frames ? Number(((100 * janky) / frames).toFixed(2)) : 0,
    frames,
  };

  const out = { [reportKey]: summary };
  mkdirSync(dirname('build/perf_summary.json'), { recursive: true });
  writeFileSync('build/perf_summary.json', JSON.stringify(out, null, 2));
  return summary;
}

/** Forces GC via CDP and returns used JS heap bytes (Chromium only). */
export async function usedHeapBytes(page: Page): Promise<number> {
  const client = await page.context().newCDPSession(page);
  await client.send('HeapProfiler.collectGarbage');
  const { usedSize } = (await client.send('Runtime.getHeapUsage')) as { usedSize: number };
  await client.detach();
  return usedSize;
}

function round(n: number): number {
  return Math.round(n * 10) / 10;
}
