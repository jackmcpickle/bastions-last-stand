import { jwtVerify, SignJWT } from 'jose';
import { sha256 } from '../crypto';
import { err, ok, type Result } from '../result';
import type { AccountDetail, Identity, Player, SessionDetail } from './types';

const AUDIENCE = 'session';
const SESSION_LENGTH = '180d';

const signedOut = err({ code: 'signed_out', message: 'Please sign in again.' });

const identityName = ({ provider, subject }: Identity) => `${provider}:${subject}`;
const key = (env: Env) => new TextEncoder().encode(env.SESSION_SECRET);

/**
 * Signs `identity` in, creating the player the first time. With `current`, the identity is
 * added to that account instead, so one save can be reached from Apple and Google alike.
 */
export async function signIn(
	env: Env,
	identity: Identity,
	current: Player | null,
): Promise<Result<SessionDetail>> {
	const claim = env.IDENTITIES.getByName(identityName(identity));
	// Following from the identity, the id is the same again if a sign-up stopped half way.
	const id = current?.id ?? (await sha256(identityName(identity))).slice(0, 32);
	const owner = await claim.claim(id);
	if (current && owner !== current.id) {
		return err({
			code: 'identity_in_use',
			message: 'That login already has its own online save. Sign out first to use it.',
		});
	}
	const player = await env.PLAYERS.getByName(owner).join(owner, identity, current === null);
	if (!player) {
		await claim.release(owner);
		return signedOut;
	}
	return ok({ token: await issue(env, player), ...account(player) });
}

/** The player a request's bearer token belongs to. */
export async function authenticate(env: Env, header: string | undefined): Promise<Result<Player>> {
	const token = header?.match(/^Bearer (.+)$/)?.[1];
	if (!token) return signedOut;
	const claims = await jwtVerify(token, key(env), { audience: AUDIENCE, algorithms: ['HS256'] })
		.then(({ payload }) => payload)
		.catch(() => null);
	if (!claims?.sub) return signedOut;
	const player = await env.PLAYERS.getByName(claims.sub).find();
	// A deleted account that signs up again gets the same id, but its old tokens stay dead.
	return player && player.created_at === claims.born ? ok(player) : signedOut;
}

export function account(player: Player): AccountDetail {
	return { providers: [...new Set(player.identities.map(({ provider }) => provider))] };
}

/** Deletes the player last, so a deletion that fails half way can be asked for again. */
export async function remove(env: Env, player: Player): Promise<void> {
	await Promise.all(
		player.identities.map((identity) =>
			env.IDENTITIES.getByName(identityName(identity)).release(player.id),
		),
	);
	await env.PLAYERS.getByName(player.id).erase();
}

function issue(env: Env, player: Player): Promise<string> {
	return new SignJWT({ born: player.created_at })
		.setProtectedHeader({ alg: 'HS256' })
		.setSubject(player.id)
		.setAudience(AUDIENCE)
		.setIssuedAt()
		.setExpirationTime(SESSION_LENGTH)
		.sign(key(env));
}
