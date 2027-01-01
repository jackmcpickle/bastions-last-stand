import { runDurableObjectAlarm, runInDurableObject } from 'cloudflare:test';
import { env } from 'cloudflare:workers';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { sha256 } from '../src/crypto';
import { browserLogin, call, signIn } from './helpers';

afterEach(() => vi.unstubAllGlobals());

describe.each(['apple', 'google'] as const)('%s login', (provider) => {
	it('trades the code from the page for a session', async () => {
		const session = await signIn(provider, `${provider}-new`);
		expect(session).toMatchObject({ status: 200, providers: [provider] });
		const account = await call('/v1/account', { token: session.token });
		expect(await account.json()).toEqual({ providers: [provider] });
	});

	it('accepts the code in lower case without its dash', async () => {
		const { verifier, code } = await browserLogin(provider, 'typed');
		const typed = ` ${code.toLowerCase().replace('-', ' ')} `;
		const response = await call('/v1/login/redeem', { json: { verifier, code: typed } });
		expect(response.status).toBe(200);
	});

	it('takes each code once', async () => {
		const { verifier, code } = await browserLogin(provider, 'once');
		const json = { verifier, code };
		expect((await call('/v1/login/redeem', { json })).status).toBe(200);
		expect((await call('/v1/login/redeem', { json })).status).toBe(401);
	});

	it('takes a code once even from two requests at the same moment', async () => {
		const { verifier, code } = await browserLogin(provider, 'twice');
		const redeem = () => call('/v1/login/redeem', { json: { verifier, code } });
		const replies = await Promise.all([redeem(), redeem()]);
		expect(replies.map(({ status }) => status).sort()).toEqual([200, 401]);
	});

	it('needs the verifier of the game that started it', async () => {
		const { code } = await browserLogin(provider, 'stolen-code');
		const json = { verifier: 'someone else', code };
		expect((await call('/v1/login/redeem', { json })).status).toBe(401);
	});

	it('needs the code as well as the verifier', async () => {
		const { verifier } = await browserLogin(provider, 'sent-link');
		const json = { verifier, code: 'AAAA-AAAA' };
		expect((await call('/v1/login/redeem', { json })).status).toBe(401);
	});

	it.each([
		['a token for another app', { aud: 'someone.else' }],
		['a token from another issuer', { iss: 'https://evil.test' }],
		['a token from another login', { nonce: 'replayed' }],
		['an expired token', { exp: 1000 }],
	])('refuses %s', async (_name, claims) => {
		const { status, code } = await browserLogin(provider, 'forged', claims);
		expect(status).toBe(401);
		expect(code).toBe('');
	});
});

it('asks Google for nothing but the account id, with PKCE', async () => {
	const { query, exchanges } = await browserLogin('google', 'private');
	expect(query.get('scope')).toBe('openid');
	expect(query.get('code_challenge_method')).toBe('S256');
	expect(await sha256(exchanges[0]?.get('code_verifier') ?? '')).toBe(query.get('code_challenge'));
});

it('asks Apple for no name or email', async () => {
	const { query } = await browserLogin('apple', 'private');
	expect(query.has('scope')).toBe(false);
});

it('refuses a state made for the other provider or changed on the way', async () => {
	const { state } = await browserLogin('apple', 'mixed');
	const google = await call(
		`/v1/login/google/callback?${new URLSearchParams({ state, code: 'c' })}`,
	);
	expect(google.status).toBe(401);
	const changed = await call('/v1/login/apple/callback', { form: { state: `${state}x` } });
	expect(changed.status).toBe(401);
});

it('does not take a login state as a session', async () => {
	const { state } = await browserLogin('apple', 'confused');
	expect((await call('/v1/account', { token: state })).status).toBe(401);
});

it('refuses a start link without a proper challenge', async () => {
	expect((await call('/v1/login/apple/start?challenge=short')).status).toBe(400);
});

it('offers only the logins that are set up', async () => {
	const all = await call('/v1/login');
	expect(await all.json()).toEqual({
		providers: ['apple', 'google', 'game_center', 'play_games'],
	});
	const none = {
		APPLE_SERVICES_ID: '',
		APPLE_BUNDLE_ID: '',
		GOOGLE_CLIENT_ID: '',
		PLAY_GAMES_APP_ID: '',
	} as unknown as Partial<Env>;
	expect(await (await call('/v1/login', {}, none)).json()).toEqual({ providers: [] });
	const start = `/v1/login/apple/start?challenge=${await sha256('v')}`;
	expect((await call(start, {}, none)).status).toBe(404);
	expect((await call('/v1/login/game-center', { json: {} }, none)).status).toBe(404);
	expect((await call('/v1/login/play-games', { json: {} }, none)).status).toBe(404);
});

it('stores the code only as a hash, and for ten minutes', async () => {
	const { verifier, code } = await browserLogin('apple', 'hashed');
	const ticket = env.TICKETS.getByName(await sha256(verifier));
	const stored = () =>
		runInDurableObject(ticket, (_, { storage }) => JSON.stringify([...storage.kv.list()]));
	expect(await stored()).toContain('code_hash');
	expect(await stored()).not.toContain(code.replace('-', ''));
	const alarm = await runInDurableObject(ticket, (_, { storage }) => storage.getAlarm());
	expect((alarm ?? 0) - Date.now()).toBeLessThanOrEqual(10 * 60 * 1000);
	expect(await runDurableObjectAlarm(ticket)).toBe(true);
	expect(await stored()).toBe('[]');
	const late = await call('/v1/login/redeem', { json: { verifier, code } });
	expect(late.status).toBe(401);
});

it('refuses a late code even if it is still stored', async () => {
	const { verifier, code } = await browserLogin('apple', 'late');
	vi.useFakeTimers({ now: Date.now() + 11 * 60 * 1000, toFake: ['Date'] });
	const late = await call('/v1/login/redeem', { json: { verifier, code } });
	vi.useRealTimers();
	expect(late.status).toBe(401);
});
