import { runInDurableObject } from 'cloudflare:test';
import { env } from 'cloudflare:workers';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { sha256 } from '../src/crypto';
import type { IdentityObject, PlayerObject } from '../src/players/objects';
import { browserLogin, call, saveCode, signIn } from './helpers';

afterEach(() => vi.unstubAllGlobals());

const put = (token: string, code: string, base_revision: string | null) =>
	call('/v1/account/save', { method: 'PUT', token, json: { code, base_revision } });

/** The names of everything an object holds. */
const stored = (object: DurableObjectStub<PlayerObject> | DurableObjectStub<IdentityObject>) =>
	runInDurableObject(object as DurableObjectStub, (_, { storage }) =>
		[...storage.kv.list()].map(([name]) => name),
	);

describe('saves', () => {
	it('returns what was stored', async () => {
		const { token } = await signIn('apple', 'save-1');
		expect((await call('/v1/account/save', { token })).status).toBe(404);
		const stored = await (await put(token, saveCode('one'), null)).json<any>();
		const loaded = await (await call('/v1/account/save', { token })).json<any>();
		expect(loaded).toEqual(stored);
		expect(loaded.code).toBe(saveCode('one'));
	});

	it('refuses progress that grew from an older save and sends the newer one', async () => {
		const { token } = await signIn('apple', 'save-2');
		const first = await (await put(token, saveCode('one'), null)).json<any>();
		const second = await (await put(token, saveCode('two'), first.revision)).json<any>();
		for (const base of [null, first.revision]) {
			const late = await put(token, saveCode('late'), base);
			expect(late.status).toBe(409);
			expect(await late.json()).toMatchObject({ error: { code: 'conflict', current: second } });
		}
		expect(await (await call('/v1/account/save', { token })).json()).toEqual(second);
	});

	it('accepts the same progress again without a new revision', async () => {
		const { token } = await signIn('apple', 'save-3');
		const first = await (await put(token, saveCode('one'), null)).json<any>();
		expect(await (await put(token, saveCode('one'), null)).json()).toEqual(first);
	});

	it('accepts only one of two devices that save at the same moment', async () => {
		const { token } = await signIn('apple', 'save-4');
		const first = await (await put(token, saveCode('start'), null)).json<any>();
		const codes = ['a', 'b', 'c', 'd'].map(saveCode);
		const replies = await Promise.all(codes.map((code) => put(token, code, first.revision)));
		expect(replies.map(({ status }) => status).sort()).toEqual([200, 409, 409, 409]);
		const winner = await replies.find(({ status }) => status === 200)?.json<any>();
		expect(await (await call('/v1/account/save', { token })).json()).toEqual(winner);
	});

	it.each([
		['plain text', 'hello'],
		['broken base64', 'BLS1:%%%'],
		['another format', `BLS1:${btoa('{"format":"other","version":3}')}`],
		['an oversized code', saveCode('x'.repeat(48 * 1024 + 200))],
	])('refuses %s', async (_name, code) => {
		const { token } = await signIn('apple', 'save-5');
		expect((await put(token, code, null)).status).toBe(400);
	});

	it('refuses a body too large to read', async () => {
		const { token } = await signIn('apple', 'save-6');
		expect((await put(token, 'x'.repeat(200 * 1024), null)).status).toBe(413);
	});

	it('keeps players apart', async () => {
		const one = await signIn('apple', 'apart-1');
		const two = await signIn('apple', 'apart-2');
		await put(one.token, saveCode('mine'), null);
		expect((await call('/v1/account/save', { token: two.token })).status).toBe(404);
	});
});

describe('accounts', () => {
	it('needs a session for everything', async () => {
		for (const token of [undefined, 'nonsense']) {
			expect((await call('/v1/account', { token })).status).toBe(401);
			expect((await call('/v1/account/save', { token })).status).toBe(401);
			expect((await call('/v1/account', { method: 'DELETE', token })).status).toBe(401);
		}
	});

	it('links a second login to the same save', async () => {
		const apple = await signIn('apple', 'linked');
		await put(apple.token, saveCode('shared'), null);
		const linked = await signIn('google', 'linked', apple.token);
		expect(linked.providers).toEqual(['apple', 'google']);
		const google = await signIn('google', 'linked');
		const save = await (await call('/v1/account/save', { token: google.token })).json<any>();
		expect(save.code).toBe(saveCode('shared'));
	});

	it('does not take a login away from another account', async () => {
		await signIn('google', 'taken');
		const apple = await signIn('apple', 'wants-taken');
		const linked = await signIn('google', 'taken', apple.token);
		expect(linked).toMatchObject({ status: 409, error: { code: 'identity_in_use' } });
	});

	it('gives a login to only one of two accounts that link it at once', async () => {
		const one = await signIn('apple', 'racer-1');
		const two = await signIn('apple', 'racer-2');
		const first = await browserLogin('google', 'raced');
		const second = await browserLogin('google', 'raced');
		const link = ({ verifier, code }: { verifier: string; code: string }, token: string) =>
			call('/v1/login/redeem', { json: { verifier, code }, token });
		const replies = await Promise.all([link(first, one.token), link(second, two.token)]);
		expect(replies.map(({ status }) => status).sort()).toEqual([200, 409]);
	});

	it('deletes everything and ends old sessions, even after signing up again', async () => {
		const old = await signIn('apple', 'leaver');
		await put(old.token, saveCode('gone'), null);
		const player = env.PLAYERS.getByName((await sha256('apple:leaver')).slice(0, 32));
		const identity = env.IDENTITIES.getByName('apple:leaver');
		expect([await stored(player), await stored(identity)]).toEqual([
			['player', 'save'],
			['player'],
		]);
		expect((await call('/v1/account', { method: 'DELETE', token: old.token })).status).toBe(204);
		expect([await stored(player), await stored(identity)]).toEqual([[], []]);
		expect((await call('/v1/account', { token: old.token })).status).toBe(401);
		await new Promise((resolve) => setTimeout(resolve, 5));
		const again = await signIn('apple', 'leaver');
		expect((await call('/v1/account/save', { token: again.token })).status).toBe(404);
		expect((await call('/v1/account', { token: old.token })).status).toBe(401);
	});
});

describe('the edge', () => {
	it('lets only the game read answers from a browser', async () => {
		const ask = (origin: string) =>
			env &&
			import('../src/index').then(({ default: app }) =>
				app.request('https://api.test/v1/login', { headers: { Origin: origin } }, env),
			);
		const allowed = await ask('https://game.test');
		expect(allowed.headers.get('Access-Control-Allow-Origin')).toBe('https://game.test');
		expect((await ask('https://evil.test')).headers.has('Access-Control-Allow-Origin')).toBe(false);
		expect(allowed.headers.get('Cache-Control')).toBe('no-store');
	});

	it('limits logins per address and saves per player', async () => {
		const full = { limit: async () => ({ success: false }) };
		const login = await call('/v1/login', {}, { LOGIN_LIMIT: full } as Partial<Env>);
		expect(login.status).toBe(429);
		const { token } = await signIn('apple', 'busy');
		const save = await call('/v1/account/save', { token }, { SAVE_LIMIT: full } as Partial<Env>);
		expect(save.status).toBe(429);
	});

	it('hides what went wrong inside', async () => {
		const quiet = vi.spyOn(console, 'error').mockImplementation(() => {});
		const { token } = await signIn('apple', 'broken');
		const broken = { find: () => Promise.reject(new Error('secret detail')) };
		const settings = { PLAYERS: { getByName: () => broken } } as unknown as Partial<Env>;
		const response = await call('/v1/account', { token }, settings);
		expect(response.status).toBe(503);
		expect(await response.text()).not.toContain('secret detail');
		quiet.mockRestore();
	});
});
