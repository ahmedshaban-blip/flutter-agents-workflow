import { defineConfig, devices } from '@playwright/test';

/**
 * Copied to `playwright.config.ts` in the target project by scripts/install.sh
 * (non-destructive). Projects:
 *   - visual: `*.visual.spec.ts`  (run with `--tag visual`; the web replacement for Flutter goldens)
 *   - perf:   `*.perf.spec.ts`    (run with `--perf`; budgets in CONVENTIONS.md §5)
 *   - e2e:    `*.e2e.spec.ts`
 * Tests must run against a PRODUCTION build (`npm run build` + start), never the dev server.
 */
const PORT = Number(process.env.PORT ?? 3000);
const BASE_URL = process.env.BASE_URL ?? `http://localhost:${PORT}`;

export default defineConfig({
  testDir: './e2e',
  timeout: 60_000,
  fullyParallel: true,
  reporter: [['line']],
  expect: {
    toHaveScreenshot: { animations: 'disabled', maxDiffPixelRatio: 0 },
  },
  use: {
    baseURL: BASE_URL,
    locale: 'ar',
    colorScheme: 'light',
    reducedMotion: 'reduce',
    viewport: { width: 1280, height: 800 },
  },
  webServer: {
    // Replace with your production start command, e.g. 'npm run build && npm run start' (nextjs)
    // or 'npm run build && npm run preview -- --port 3000 --host 0.0.0.0' (vite).
    command: process.env.APP_START_CMD ?? `npm run start -- --port ${PORT}`,
    url: BASE_URL,
    reuseExistingServer: true,
    timeout: 180_000,
  },
  projects: [
    { name: 'visual', testMatch: /.*\.visual\.spec\.ts/, use: { ...devices['Desktop Chrome'] } },
    { name: 'perf', testMatch: /.*\.perf\.spec\.ts/, timeout: 180_000, use: { ...devices['Desktop Chrome'] } },
    { name: 'e2e', testMatch: /.*\.e2e\.spec\.ts/, use: { ...devices['Desktop Chrome'] } },
  ],
});
