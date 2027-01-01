import type { Context } from 'hono';

/** An expected failure. `code` is what the game switches on, so never rename one. */
export type Failure =
	| { code: 'bad_request'; message: string }
	| { code: 'signed_out'; message: string }
	| { code: 'login_failed'; message: string }
	| { code: 'login_unavailable'; message: string }
	| { code: 'identity_in_use'; message: string }
	| { code: 'no_save'; message: string }
	| { code: 'conflict'; message: string; current: unknown }
	| { code: 'too_large'; message: string }
	| { code: 'rate_limited'; message: string };

export type Result<T> = { ok: true; data: T } | { ok: false; error: Failure };

const STATUS = {
	bad_request: 400,
	signed_out: 401,
	login_failed: 401,
	login_unavailable: 404,
	identity_in_use: 409,
	no_save: 404,
	conflict: 409,
	too_large: 413,
	rate_limited: 429,
} as const;

export const ok = <T>(data: T): Result<T> => ({ ok: true, data });
export const err = (error: Failure): Result<never> => ({ ok: false, error });

export function fail(c: Context, error: Failure): Response {
	return c.json({ error }, STATUS[error.code]);
}
