import { html } from 'hono/html';

const style = `body{margin:0;min-height:100vh;display:grid;place-items:center;background:#0e1226;
color:#fff4de;font:18px/1.5 system-ui,sans-serif;text-align:center}main{max-width:26rem;padding:2rem}
h1{color:#ffd585}strong{display:block;margin:1.5rem 0;padding:1rem;border:2px solid #ffd585;
font:700 2.2rem ui-monospace,monospace;letter-spacing:.15em;user-select:all}p{color:#a5adc5}`;

const page = (title: string, body: ReturnType<typeof html>) =>
	html`<!doctype html>
		<html lang="en">
			<head>
				<meta charset="utf-8" />
				<meta name="viewport" content="width=device-width" />
				<meta name="robots" content="noindex" />
				<title>${title}</title>
				<style>${style}</style>
			</head>
			<body>
				<main>
					<h1>${title}</h1>
					${body}
				</main>
			</body>
		</html>`;

export const codePage = (code: string) =>
	page(
		'Almost there',
		html`Type this code into the game to finish signing in:
			<strong>${code.slice(0, 4)}-${code.slice(4)}</strong>
			<p>
				It works once and lasts 10 minutes. Only use it if you just pressed Sign in yourself, and
				never send it to anyone: it opens your online save.
			</p>`,
	);

export const errorPage = (message: string) =>
	page(
		'Sign-in stopped',
		html`${message}
			<p>Go back to the game and press Sign in again.</p>`,
	);
