import { type Context, Hono } from 'hono';
import type { Identity } from '../players/types';
import * as players from '../players/service';
import { err, fail, type Result } from '../result';
import * as browser from './browser';
import * as native from './native';
import { codePage, errorPage } from './page';

type App = { Bindings: Env };

const unavailable = err({ code: 'login_unavailable', message: 'That login is not set up yet.' });
const badRequest = err({ code: 'bad_request', message: 'Something is missing.' });
const SHA256 = /^[A-Za-z0-9_-]{43}$/;

export const login = new Hono<App>();

login.use(async (c, next) => {
	const { success } = await c.env.LOGIN_LIMIT.limit({
		key: c.req.header('CF-Connecting-IP') ?? 'local',
	});
	if (success) return next();
	return fail(c, { code: 'rate_limited', message: 'Too many tries. Wait a minute.' });
});

/** The logins that are set up, for the game to offer. */
login.get('/', (c) => {
	const providers: string[] = browser.BROWSER_PROVIDERS.filter((provider) =>
		browser.isAvailable(c.env, provider),
	);
	if (native.hasGameCenter(c.env)) providers.push('game_center');
	if (native.hasPlayGames(c.env)) providers.push('play_games');
	return c.json({ providers });
});

login.post('/redeem', async (c) => {
	const body = await readBody(c);
	if (!hasText(body, 'verifier') || !hasText(body, 'code')) return answer(c, badRequest);
	return answer(c, await browser.redeem(c.env, body.verifier, body.code));
});

login.post('/game-center', async (c) => {
	if (!native.hasGameCenter(c.env)) return answer(c, unavailable);
	const body = await readBody(c);
	const texts = ['team_player_id', 'public_key_url', 'signature', 'salt'];
	if (!texts.every((name) => hasText(body, name)) || typeof body.timestamp !== 'number') {
		return answer(c, badRequest);
	}
	return answer(c, await native.gameCenter(c.env, body as native.GameCenterBody));
});

login.post('/play-games', async (c) => {
	if (!native.hasPlayGames(c.env)) return answer(c, unavailable);
	const body = await readBody(c);
	if (!hasText(body, 'code')) return answer(c, badRequest);
	return answer(c, await native.playGames(c.env, body.code));
});

login.get('/:provider/start', async (c) => {
	const provider = browserProvider(c);
	const challenge = c.req.query('challenge') ?? '';
	if (!provider) return c.html(errorPage('That login is not set up yet.'), 404);
	if (!SHA256.test(challenge)) return c.html(errorPage('That link is incomplete.'), 400);
	return c.redirect(await browser.startUrl(c.env, provider, challenge));
});

// Google comes back with a GET, Apple with a form POST.
login.on(['GET', 'POST'], '/:provider/callback', async (c) => {
	const provider = browserProvider(c);
	if (!provider) return c.html(errorPage('That login is not set up yet.'), 404);
	const params = c.req.method === 'POST' ? await c.req.parseBody() : c.req.query();
	const result = await browser.finish(c.env, provider, params);
	return result.ok ? c.html(codePage(result.data)) : c.html(errorPage(result.error.message), 401);
});

function browserProvider(c: Context<App>): browser.BrowserProvider | null {
	const provider = browser.BROWSER_PROVIDERS.find((name) => name === c.req.param('provider'));
	return provider && browser.isAvailable(c.env, provider) ? provider : null;
}

/** Signs the identity in. A request that is already signed in links it to that account. */
async function answer(c: Context<App>, identity: Result<Identity>): Promise<Response> {
	if (!identity.ok) return fail(c, identity.error);
	const header = c.req.header('Authorization');
	const current = header ? await players.authenticate(c.env, header) : null;
	if (current && !current.ok) return fail(c, current.error);
	const session = await players.signIn(c.env, identity.data, current?.data ?? null);
	return session.ok ? c.json(session.data) : fail(c, session.error);
}

async function readBody(c: Context<App>): Promise<Record<string, unknown>> {
	const body = await c.req.json<unknown>().catch(() => null);
	return body && typeof body === 'object' ? (body as Record<string, unknown>) : {};
}

function hasText<K extends string>(
	body: Record<string, unknown>,
	name: K,
): body is Record<string, unknown> & Record<K, string> {
	const value = body[name];
	return typeof value === 'string' && value !== '' && value.length <= 4096;
}
