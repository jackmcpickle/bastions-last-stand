import { DurableObject } from 'cloudflare:workers';
import type { SaveBody, SaveDetail, StoreOutcome } from '../saves/types';
import type { Identity, Player } from './types';

/**
 * One player and their save. Every method reads and writes without waiting in between, so
 * nothing else can happen half way, and two devices saving at once cannot both win.
 */
export class PlayerObject extends DurableObject<Env> {
	find(): Player | null {
		return this.ctx.storage.kv.get<Player>('player') ?? null;
	}

	/** Adds a login. Makes the player if `create` allows it, and answers null if it does not. */
	join(id: string, identity: Identity, create: boolean): Player | null {
		const player = this.find() ?? (create ? { id, created_at: Date.now(), identities: [] } : null);
		if (!player) return null;
		const known = player.identities.some(
			({ provider, subject }) => provider === identity.provider && subject === identity.subject,
		);
		if (known) return player;
		const joined = { ...player, identities: [...player.identities, identity] };
		this.ctx.storage.kv.put('player', joined);
		return joined;
	}

	loadSave(): SaveDetail | null {
		return this.ctx.storage.kv.get<SaveDetail>('save') ?? null;
	}

	/** Accepts progress that grew from the save held here, or that is the same. */
	storeSave({ code, base_revision }: SaveBody): StoreOutcome {
		const current = this.loadSave();
		if (current?.code === code) return { accepted: true, save: current };
		if ((current?.revision ?? null) !== base_revision) return { accepted: false, save: current };
		const save = { code, revision: crypto.randomUUID(), saved_at: Date.now() };
		this.ctx.storage.kv.put('save', save);
		return { accepted: true, save };
	}

	async erase(): Promise<void> {
		await this.ctx.storage.deleteAll();
	}
}

/** Which player one login belongs to. */
export class IdentityObject extends DurableObject<Env> {
	/** Takes the login for `player` if it is free, and returns whose it is. */
	claim(player: string): string {
		const owner = this.ctx.storage.kv.get<string>('player');
		if (owner) return owner;
		this.ctx.storage.kv.put('player', player);
		return player;
	}

	async release(player: string): Promise<void> {
		if (this.ctx.storage.kv.get<string>('player') === player) await this.ctx.storage.deleteAll();
	}
}
