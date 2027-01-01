export const PROVIDERS = ['apple', 'google', 'game_center', 'play_games'] as const;
export type Provider = (typeof PROVIDERS)[number];

/** Who a login service says this is. `subject` is its opaque id: never an email or name. */
export type Identity = { provider: Provider; subject: string };

export type Player = { id: string; created_at: number; identities: Identity[] };

/** What the game is told about an account. */
export type AccountDetail = { providers: Provider[] };

export type SessionDetail = AccountDetail & { token: string };
