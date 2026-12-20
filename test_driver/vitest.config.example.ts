import { defineConfig } from 'vitest/config';

/**
 * Copied to `vitest.config.ts` in the target project by scripts/install.sh (non-destructive)
 * unless one already exists. `coverage` MUST live under `test` and use `lcovonly`
 * (writes coverage/lcov.info only) — the file that scripts/final-qa.sh parses.
 * Set `environment: 'jsdom'` or 'happy-dom' for React/DOM tests (requires that package).
 */
export default defineConfig({
  test: {
    environment: 'jsdom',
    include: ['test/**/*.test.{ts,tsx,js,jsx}'],
    coverage: {
      provider: 'v8',
      reporter: ['text', 'lcovonly'],
      include: ['src/**'],
      reportsDirectory: 'coverage',
    },
  },
});
