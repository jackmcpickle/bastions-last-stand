import { cloudflareTest } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

export default defineConfig({
	plugins: [
		cloudflareTest({
			wrangler: { configPath: './wrangler.jsonc' },
			miniflare: {
				// Made-up values: tests never reach Apple, Google or Cloudflare.
				bindings: {
					PUBLIC_URL: 'https://api.test',
					ALLOWED_ORIGINS: 'https://game.test',
					SESSION_SECRET: 'only-for-tests',
					APPLE_SERVICES_ID: 'test.services',
					APPLE_BUNDLE_ID: 'test.bundle',
					GOOGLE_CLIENT_ID: 'test.google',
					GOOGLE_CLIENT_SECRET: 'only-for-tests',
					PLAY_GAMES_APP_ID: '123',
				},
			},
		}),
	],
});
