import { env } from 'cloudflare:workers';
import { exportJWK, generateKeyPair, SignJWT } from 'jose';
import { vi } from 'vitest';
import app from '../src/index';
import { sha256 } from '../src/crypto';

type Options = { method?: string; token?: string; json?: unknown; form?: Record<string, string> };

export function call(path: string, options: Options = {}, settings: Partial<Env> = {}) {
	const headers = new Headers({ 'CF-Connecting-IP': crypto.randomUUID() });
	if (options.token) headers.set('Authorization', `Bearer ${options.token}`);
	if (options.json !== undefined) headers.set('Content-Type', 'application/json');
	return app.request(
		`https://api.test${path}`,
		{
			method: options.method ?? (options.json || options.form ? 'POST' : 'GET'),
			headers,
			body: options.form ? new URLSearchParams(options.form) : JSON.stringify(options.json),
		},
		{ ...env, ...settings },
	);
}

/** Stands in for the outside world. An address that is not listed fails the test. */
export function outside(replies: Record<string, (body: URLSearchParams) => Response>) {
	const seen = vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
		const address = input instanceof Request ? input.url : String(input);
		const reply = replies[address];
		if (!reply) throw new Error(`Unexpected request to ${address}`);
		return reply(init?.body instanceof URLSearchParams ? init.body : new URLSearchParams());
	});
	vi.stubGlobal('fetch', seen);
	return seen;
}

const KEYS = {
	apple: 'https://appleid.apple.com/auth/keys',
	google: 'https://www.googleapis.com/oauth2/v3/certs',
};
/** Making an RSA key is slow, so the tests in a file share one. */
const providerKeys = generateKeyPair('RS256');
const CLAIMS = {
	apple: { iss: 'https://appleid.apple.com', aud: 'test.services' },
	google: { iss: 'https://accounts.google.com', aud: 'test.google' },
};

/**
 * Goes through a browser login as the provider would, up to the page with the code.
 * `claims` overrides what the provider signs.
 */
export async function browserLogin(
	provider: 'apple' | 'google',
	subject: string,
	claims: Record<string, unknown> = {},
) {
	const verifier = crypto.randomUUID() + crypto.randomUUID();
	const start = await call(`/v1/login/${provider}/start?challenge=${await sha256(verifier)}`);
	const query = new URL(start.headers.get('Location') ?? '').searchParams;
	const { publicKey, privateKey } = await providerKeys;
	const idToken = await new SignJWT({
		...CLAIMS[provider],
		sub: subject,
		nonce: query.get('nonce'),
		...claims,
	})
		.setProtectedHeader({ alg: 'RS256', kid: 'k' })
		.setIssuedAt()
		.setExpirationTime((claims.exp as number | undefined) ?? '5m')
		.sign(privateKey);
	const jwk = { ...(await exportJWK(publicKey)), kid: 'k', alg: 'RS256' };
	const exchanges: URLSearchParams[] = [];
	outside({
		[KEYS[provider]]: () => Response.json({ keys: [jwk] }),
		'https://oauth2.googleapis.com/token': (body) => {
			exchanges.push(body);
			return Response.json({ id_token: idToken });
		},
	});
	const state = query.get('state') ?? '';
	const page =
		provider === 'apple'
			? await call('/v1/login/apple/callback', { form: { state, id_token: idToken, code: 'c' } })
			: await call(`/v1/login/google/callback?${new URLSearchParams({ state, code: 'c' })}`);
	const html = await page.text();
	const code = html.match(/<strong>([A-Z0-9]{4}-[A-Z0-9]{4})<\/strong>/)?.[1] ?? '';
	return { verifier, code, status: page.status, html, query, exchanges, state };
}

export async function signIn(
	provider: 'apple' | 'google',
	subject: string,
	token?: string,
): Promise<{ status: number; token: string; providers: string[]; error?: { code: string } }> {
	const { verifier, code } = await browserLogin(provider, subject);
	const response = await call('/v1/login/redeem', { json: { verifier, code }, token });
	return { status: response.status, ...(await response.json<any>()) };
}

export function saveCode(note: string): string {
	const envelope = { format: 'bastions-last-stand-save', version: 3, data: { note } };
	return `BLS1:${Buffer.from(JSON.stringify(envelope)).toString('base64')}`;
}
