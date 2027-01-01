const encoder = new TextEncoder();

/** No I, L, O, U, 0 or 1, so a code cannot be misread. 30 letters, 8 long: about 39 bits. */
const CODE_LETTERS = 'ABCDEFGHJKMNPQRSTVWXYZ23456789';
const CODE_LENGTH = 8;

export function base64url(bytes: ArrayBuffer | Uint8Array): string {
	return Buffer.from(bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes)).toString(
		'base64url',
	);
}

export async function sha256(text: string): Promise<string> {
	return base64url(await crypto.subtle.digest('SHA-256', encoder.encode(text)));
}

export async function hmac(secret: string, text: string): Promise<string> {
	const key = await crypto.subtle.importKey(
		'raw',
		encoder.encode(secret),
		{ name: 'HMAC', hash: 'SHA-256' },
		false,
		['sign'],
	);
	return base64url(await crypto.subtle.sign('HMAC', key, encoder.encode(text)));
}

/** A one-time code for a person to type. Bytes that would favour some letters are redrawn. */
export function typedCode(): string {
	const limit = 256 - (256 % CODE_LETTERS.length);
	let code = '';
	while (code.length < CODE_LENGTH) {
		const byte = crypto.getRandomValues(new Uint8Array(1))[0] ?? 255;
		if (byte < limit) code += CODE_LETTERS[byte % CODE_LETTERS.length];
	}
	return code;
}

/** What a player typed, without the spaces, dashes and lower case they may add. */
export function cleanCode(typed: string): string {
	return typed.toUpperCase().replace(/[^A-Z0-9]/g, '');
}
