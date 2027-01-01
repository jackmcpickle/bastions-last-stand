import { createRemoteJWKSet, jwtVerify, SignJWT } from 'jose';
import { cleanCode, hmac, sha256, typedCode } from '../crypto';
import type { Identity } from '../players/types';
import { err, ok, type Result } from '../result';
import * as tickets from './tickets';

/**
 * Apple and Google sign-in through the browser, for every platform the game runs on.
 *
 * 1. The game keeps a random verifier and opens /start with its SHA-256, the challenge.
 * 2. After the login, the page shows a one-time code for the player to type into the game.
 * 3. The game trades the verifier and the code for a session.
 *
 * Someone who tricks a player into opening a login link still lacks the code, and someone
 * who sees the code still lacks the verifier.
 */
export const BROWSER_PROVIDERS = ['apple', 'google'] as const;
export type BrowserProvider = (typeof BROWSER_PROVIDERS)[number];

const STATE_AUDIENCE = 'login-state';
const failed = err({ code: 'login_failed', message: 'That login did not work. Try again.' });

const clientId = (env: Env, provider: BrowserProvider): string =>
	provider === 'apple' ? env.APPLE_SERVICES_ID : env.GOOGLE_CLIENT_ID;
const redirectUri = (env: Env, provider: BrowserProvider) =>
	`${env.PUBLIC_URL}/v1/login/${provider}/callback`;
const stateKey = (env: Env) => new TextEncoder().encode(env.SESSION_SECRET);
/** The PKCE verifier is worked out again at the callback, so it never travels or is stored. */
const pkceVerifier = (env: Env, nonce: string) => hmac(env.SESSION_SECRET, `pkce:${nonce}`);

export function isAvailable(env: Env, provider: BrowserProvider): boolean {
	if (!clientId(env, provider)) return false;
	return provider === 'apple' || env.GOOGLE_CLIENT_SECRET !== '';
}

/** Where to send the browser to log in. */
export async function startUrl(
	env: Env,
	provider: BrowserProvider,
	challenge: string,
): Promise<string> {
	const nonce = crypto.randomUUID();
	const state = await new SignJWT({ provider, challenge })
		.setProtectedHeader({ alg: 'HS256' })
		.setJti(nonce)
		.setAudience(STATE_AUDIENCE)
		.setExpirationTime('10m')
		.sign(stateKey(env));
	const shared = {
		client_id: clientId(env, provider),
		redirect_uri: redirectUri(env, provider),
		state,
		nonce,
	};
	if (provider === 'apple') {
		const query = { ...shared, response_type: 'code id_token', response_mode: 'form_post' };
		return `https://appleid.apple.com/auth/authorize?${new URLSearchParams(query)}`;
	}
	const query = {
		...shared,
		response_type: 'code',
		// Only the opaque account id: no email, name or picture
		scope: 'openid',
		prompt: 'select_account',
		code_challenge: await sha256(await pkceVerifier(env, nonce)),
		code_challenge_method: 'S256',
	};
	return `https://accounts.google.com/o/oauth2/v2/auth?${new URLSearchParams(query)}`;
}

/** Finishes the login the provider sent back and returns the code to show the player. */
export async function finish(
	env: Env,
	provider: BrowserProvider,
	params: Record<string, unknown>,
): Promise<Result<string>> {
	const state = await jwtVerify(String(params.state ?? ''), stateKey(env), {
		audience: STATE_AUDIENCE,
		algorithms: ['HS256'],
	})
		.then(({ payload }) => payload)
		.catch(() => null);
	if (!state?.jti || state.provider !== provider || typeof state.challenge !== 'string') {
		return failed;
	}
	const idToken =
		provider === 'apple' ? params.id_token : await googleIdToken(env, params.code, state.jti);
	if (typeof idToken !== 'string') return failed;
	const subject = await verifiedSubject(env, provider, idToken, state.jti);
	if (!subject) return failed;
	const code = typedCode();
	await tickets.put(env, state.challenge, {
		identity: { provider, subject },
		code_hash: await sha256(code),
	});
	return ok(code);
}

/** The identity behind a typed code, which works once. */
export async function redeem(env: Env, verifier: string, typed: string): Promise<Result<Identity>> {
	const codeHash = await sha256(cleanCode(typed));
	const identity = await tickets.redeem(env, await sha256(verifier), codeHash);
	if (identity) return ok(identity);
	return err({ code: 'login_failed', message: 'That code is wrong or has expired.' });
}

async function googleIdToken(env: Env, code: unknown, nonce: string): Promise<unknown> {
	if (typeof code !== 'string') return null;
	const response = await fetch('https://oauth2.googleapis.com/token', {
		method: 'POST',
		body: new URLSearchParams({
			grant_type: 'authorization_code',
			code,
			client_id: env.GOOGLE_CLIENT_ID,
			client_secret: env.GOOGLE_CLIENT_SECRET,
			redirect_uri: redirectUri(env, 'google'),
			code_verifier: await pkceVerifier(env, nonce),
		}),
	});
	if (!response.ok) return null;
	return (await response.json<{ id_token?: unknown }>()).id_token;
}

async function verifiedSubject(
	env: Env,
	provider: BrowserProvider,
	idToken: string,
	nonce: string,
): Promise<string | null> {
	// Made for each login: a fetch shared between requests is not allowed in a Worker.
	const keys = createRemoteJWKSet(
		new URL(
			provider === 'apple'
				? 'https://appleid.apple.com/auth/keys'
				: 'https://www.googleapis.com/oauth2/v3/certs',
		),
	);
	const claims = await jwtVerify(idToken, keys, {
		issuer:
			provider === 'apple'
				? 'https://appleid.apple.com'
				: ['https://accounts.google.com', 'accounts.google.com'],
		audience: clientId(env, provider),
		algorithms: ['RS256'],
	})
		.then(({ payload }) => payload)
		.catch(() => null);
	return claims?.sub && claims.nonce === nonce ? claims.sub : null;
}
