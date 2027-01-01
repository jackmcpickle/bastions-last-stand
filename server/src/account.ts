import { Hono } from 'hono';
import * as players from './players/service';
import type { Player } from './players/types';
import { fail } from './result';
import * as saves from './saves/service';
import type { SaveBody } from './saves/types';

/** Everything that needs a session: the account itself and its save. */
export const account = new Hono<{ Bindings: Env; Variables: { player: Player } }>();

account.use(async (c, next) => {
	const player = await players.authenticate(c.env, c.req.header('Authorization'));
	if (!player.ok) return fail(c, player.error);
	const { success } = await c.env.SAVE_LIMIT.limit({ key: player.data.id });
	if (!success) return fail(c, { code: 'rate_limited', message: 'Too many saves. Wait a minute.' });
	c.set('player', player.data);
	return next();
});

account.get('/', (c) => c.json(players.account(c.get('player'))));

account.delete('/', async (c) => {
	await players.remove(c.env, c.get('player'));
	return c.body(null, 204);
});

account.get('/save', async (c) => {
	const save = await saves.load(c.env, c.get('player').id);
	return save.ok ? c.json(save.data) : fail(c, save.error);
});

account.put('/save', async (c) => {
	const body = await c.req.json<Partial<SaveBody>>().catch(() => null);
	const base = body?.base_revision;
	if (typeof body?.code !== 'string' || (base !== null && typeof base !== 'string')) {
		return fail(c, { code: 'bad_request', message: 'Send code and base_revision.' });
	}
	const save = await saves.store(c.env, c.get('player').id, {
		code: body.code,
		base_revision: base,
	});
	return save.ok ? c.json(save.data) : fail(c, save.error);
});
