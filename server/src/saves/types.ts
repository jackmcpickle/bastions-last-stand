/** `base_revision` is the revision this progress grew from, or null for a first save. */
export type SaveBody = { code: string; base_revision: string | null };

export type SaveDetail = { code: string; revision: string; saved_at: number };

/** `save` is the one now online: the new one, or the one that stood in its way. */
export type StoreOutcome =
	| { accepted: true; save: SaveDetail }
	| { accepted: false; save: SaveDetail | null };
