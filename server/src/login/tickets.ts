import { DurableObject } from 'cloudflare:workers';
import type { Identity } from '../players/types';

/** A finished browser login, waiting for the player to type its code into the game. */
export type Ticket = { identity: Identity; code_hash: string };

const TICKET_MS = 10 * 60 * 1000;

/** One login, named after its challenge. It deletes itself when used or out of time. */
export class TicketObject extends DurableObject<Env> {
	async keep(ticket: Ticket): Promise<void> {
		const expires = Date.now() + TICKET_MS;
		this.ctx.storage.kv.put('ticket', { ...ticket, expires });
		await this.ctx.storage.setAlarm(expires);
	}

	/** The identity, once, for the right code. */
	async redeem(codeHash: string): Promise<Identity | null> {
		const ticket = this.ctx.storage.kv.get<Ticket & { expires: number }>('ticket');
		// An alarm can run late, so the time is checked here too.
		if (!ticket || ticket.code_hash !== codeHash || ticket.expires <= Date.now()) return null;
		this.ctx.storage.kv.delete('ticket');
		await this.ctx.storage.deleteAll();
		return ticket.identity;
	}

	override async alarm(): Promise<void> {
		await this.ctx.storage.deleteAll();
	}
}

export async function put(env: Env, challenge: string, ticket: Ticket): Promise<void> {
	await env.TICKETS.getByName(challenge).keep(ticket);
}

export async function redeem(
	env: Env,
	challenge: string,
	codeHash: string,
): Promise<Identity | null> {
	return env.TICKETS.getByName(challenge).redeem(codeHash);
}
