import { err, ok, type Result } from '../result';
import type { SaveBody, SaveDetail } from './types';

const PREFIX = 'BLS1:';
const FORMAT = 'bastions-last-stand-save';
/** A finished campaign on both sides is a few kilobytes. */
export const MAX_CODE = 64 * 1024;

export async function load(env: Env, player: string): Promise<Result<SaveDetail>> {
	const save = await env.PLAYERS.getByName(player).loadSave();
	return save ? ok(save) : err({ code: 'no_save', message: 'No online save yet.' });
}

/** Stores progress, unless the online save is no longer the one it grew from. */
export async function store(env: Env, player: string, body: SaveBody): Promise<Result<SaveDetail>> {
	if (!isSaveCode(body.code)) return err({ code: 'bad_request', message: 'Not a save code.' });
	const { accepted, save } = await env.PLAYERS.getByName(player).storeSave(body);
	if (accepted) return ok(save);
	return err({
		code: 'conflict',
		message: 'The online save changed on another device.',
		current: save,
	});
}

/** Keeps other data out. The game checks the progress itself before it applies a code. */
function isSaveCode(code: string): boolean {
	if (code.length > MAX_CODE || !code.startsWith(PREFIX)) return false;
	const body = code.slice(PREFIX.length);
	if (!/^[A-Za-z0-9+/]+={0,2}$/.test(body)) return false;
	try {
		const envelope = JSON.parse(Buffer.from(body, 'base64').toString('utf8'));
		return envelope?.format === FORMAT && Number.isInteger(envelope.version);
	} catch {
		return false;
	}
}
