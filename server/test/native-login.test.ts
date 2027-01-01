import 'reflect-metadata';
import { X509CertificateGenerator } from '@peculiar/x509';
import { afterEach, expect, it, vi } from 'vitest';
import { call, outside } from './helpers';

afterEach(() => vi.unstubAllGlobals());

const KEY_URL = 'https://static.gc.apple.com/public-key/gc-test.cer';
const RSA = { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' };
const DAY = 24 * 60 * 60 * 1000;

/** Making an RSA key is slow, so these tests share one. */
const appleKeys = crypto.subtle.generateKey(
	{ ...RSA, modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]) },
	true,
	['sign', 'verify'],
) as Promise<CryptoKeyPair>;

/** What a phone sends after GameKit signed it, with Apple's side played by our own key. */
async function gameCenterLogin({ bundle = 'test.bundle', age = 0, expires = DAY } = {}) {
	const keys = await appleKeys;
	const certificate = await X509CertificateGenerator.createSelfSigned({
		name: 'CN=Test',
		keys,
		signingAlgorithm: RSA,
		notBefore: new Date(Date.now() - 2 * DAY),
		notAfter: new Date(Date.now() + expires),
	});
	const salt = crypto.getRandomValues(new Uint8Array(4));
	const timestamp = Date.now() - age;
	const time = Buffer.alloc(8);
	time.writeBigUInt64BE(BigInt(timestamp));
	const signed = Buffer.concat([Buffer.from(`T:_player${bundle}`), time, salt]);
	const signature = await crypto.subtle.sign(RSA.name, keys.privateKey, signed);
	const seen = outside({ [KEY_URL]: () => new Response(certificate.rawData) });
	const json = {
		team_player_id: 'T:_player',
		public_key_url: KEY_URL,
		signature: Buffer.from(signature).toString('base64'),
		salt: Buffer.from(salt).toString('base64'),
		timestamp,
	};
	return { json, seen };
}

it('signs in with a Game Center signature', async () => {
	const { json } = await gameCenterLogin();
	const response = await call('/v1/login/game-center', { json });
	expect(response.status).toBe(200);
	expect(await response.json()).toMatchObject({ providers: ['game_center'] });
});

it('refuses a Game Center signature for another player, app or time', async () => {
	const { json } = await gameCenterLogin();
	const other = { ...json, team_player_id: 'T:_victim' };
	expect((await call('/v1/login/game-center', { json: other })).status).toBe(401);
	const moved = { ...json, timestamp: json.timestamp + 1 };
	expect((await call('/v1/login/game-center', { json: moved })).status).toBe(401);
	const app = await gameCenterLogin({ bundle: 'other.bundle' });
	expect((await call('/v1/login/game-center', { json: app.json })).status).toBe(401);
});

it('refuses an old Game Center signature and an expired certificate', async () => {
	const old = await gameCenterLogin({ age: 11 * 60 * 1000 });
	expect((await call('/v1/login/game-center', { json: old.json })).status).toBe(401);
	const expired = await gameCenterLogin({ expires: -DAY });
	expect((await call('/v1/login/game-center', { json: expired.json })).status).toBe(401);
});

it.each([
	'https://evil.test/public-key/gc.cer',
	'http://static.gc.apple.com/public-key/gc.cer',
	'https://static.gc.apple.com.evil.test/gc.cer',
	'https://static.gc.apple.com@evil.test/gc.cer',
	'not a url.cer',
])('never fetches a Game Center key from %s', async (public_key_url) => {
	const { json, seen } = await gameCenterLogin();
	const response = await call('/v1/login/game-center', { json: { ...json, public_key_url } });
	expect(response.status).toBe(401);
	expect(seen).not.toHaveBeenCalled();
});

it('signs in with a Play Games code', async () => {
	outside({
		'https://oauth2.googleapis.com/token': (body) =>
			body.get('code') === 'good'
				? Response.json({ access_token: 'a' })
				: new Response(null, { status: 400 }),
		'https://games.googleapis.com/games/v1/applications/123/verify': () =>
			Response.json({ player_id: 'p1' }),
	});
	const response = await call('/v1/login/play-games', { json: { code: 'good' } });
	expect(await response.json()).toMatchObject({ providers: ['play_games'] });
	expect((await call('/v1/login/play-games', { json: { code: 'bad' } })).status).toBe(401);
});

it('refuses a Play Games token that belongs to another game', async () => {
	outside({
		'https://oauth2.googleapis.com/token': () => Response.json({ access_token: 'a' }),
		'https://games.googleapis.com/games/v1/applications/123/verify': () =>
			new Response(null, { status: 403 }),
	});
	expect((await call('/v1/login/play-games', { json: { code: 'good' } })).status).toBe(401);
});

it('refuses a request with missing fields', async () => {
	expect((await call('/v1/login/game-center', { json: { salt: 'x' } })).status).toBe(400);
	expect((await call('/v1/login/play-games', { json: {} })).status).toBe(400);
});
