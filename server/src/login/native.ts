import { X509Certificate } from 'node:crypto';
import type { Identity } from '../players/types';
import { err, ok, type Result } from '../result';

/** Game Center and Play Games, whose logins come from the phone and not from a browser. */
const failed = err({ code: 'login_failed', message: 'That login did not work. Try again.' });

const MAX_AGE_MS = 10 * 60 * 1000;
const MAX_CERTIFICATE = 16 * 1024;

export type GameCenterBody = {
	team_player_id: string;
	public_key_url: string;
	signature: string;
	salt: string;
	timestamp: number;
};

export const hasGameCenter = (env: Env): boolean => env.APPLE_BUNDLE_ID !== '';
export const hasPlayGames = (env: Env): boolean =>
	[env.PLAY_GAMES_APP_ID, env.GOOGLE_CLIENT_ID, env.GOOGLE_CLIENT_SECRET].every(
		(setting) => setting !== '',
	);

/** Checks the signature GameKit's fetchItems(forIdentityVerificationSignature:) gives. */
export async function gameCenter(env: Env, body: GameCenterBody): Promise<Result<Identity>> {
	const age = Math.abs(Date.now() - body.timestamp);
	if (!Number.isSafeInteger(body.timestamp) || age > MAX_AGE_MS) return failed;
	const certificate = await appleCertificate(body.public_key_url);
	if (!certificate) return failed;
	const time = Buffer.alloc(8);
	time.writeBigUInt64BE(BigInt(body.timestamp));
	const signed = Buffer.concat([
		Buffer.from(body.team_player_id, 'utf8'),
		Buffer.from(env.APPLE_BUNDLE_ID, 'utf8'),
		time,
		Buffer.from(body.salt, 'base64'),
	]);
	const key = await crypto.subtle.importKey(
		'spki',
		certificate.publicKey.export({ type: 'spki', format: 'der' }),
		{ name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
		false,
		['verify'],
	);
	const signature = Buffer.from(body.signature, 'base64');
	if (!(await crypto.subtle.verify(key.algorithm.name, key, signature, signed))) return failed;
	return ok({ provider: 'game_center', subject: body.team_player_id });
}

/**
 * Only Apple's own host may supply the key. HTTPS to it is what proves that the key is
 * Apple's, so a redirect elsewhere is refused.
 */
async function appleCertificate(address: string): Promise<X509Certificate | null> {
	const url = URL.parse(address);
	if (url?.origin !== 'https://static.gc.apple.com' || !url.pathname.endsWith('.cer')) return null;
	const response = await fetch(url, { redirect: 'manual' });
	if (response.status !== 200) return null;
	const bytes = Buffer.from(await response.arrayBuffer());
	if (bytes.length > MAX_CERTIFICATE) return null;
	try {
		const certificate = new X509Certificate(bytes);
		const now = Date.now();
		const current =
			Date.parse(certificate.validFrom) <= now && now <= Date.parse(certificate.validTo);
		return current ? certificate : null;
	} catch {
		return null;
	}
}

/** Trades the code from Play Games' requestServerSideAccess for the player's id. */
export async function playGames(env: Env, code: string): Promise<Result<Identity>> {
	const exchange = await fetch('https://oauth2.googleapis.com/token', {
		method: 'POST',
		body: new URLSearchParams({
			grant_type: 'authorization_code',
			code,
			client_id: env.GOOGLE_CLIENT_ID,
			client_secret: env.GOOGLE_CLIENT_SECRET,
			redirect_uri: '',
		}),
	});
	if (!exchange.ok) return failed;
	const { access_token } = await exchange.json<{ access_token?: string }>();
	if (!access_token) return failed;
	const app = encodeURIComponent(env.PLAY_GAMES_APP_ID);
	const verified = await fetch(`https://games.googleapis.com/games/v1/applications/${app}/verify`, {
		headers: { Authorization: `Bearer ${access_token}` },
	});
	if (!verified.ok) return failed;
	const { player_id } = await verified.json<{ player_id?: string }>();
	return player_id ? ok({ provider: 'play_games', subject: player_id }) : failed;
}
