import { Hono } from 'hono';
import { bodyLimit } from 'hono/body-limit';
import { cors } from 'hono/cors';
import { secureHeaders } from 'hono/secure-headers';
import { account } from './account';
import { login } from './login/routes';
import { TicketObject } from './login/tickets';
import { IdentityObject, PlayerObject } from './players/objects';
import { fail } from './result';
import { MAX_CODE } from './saves/service';

const app = new Hono<{ Bindings: Env }>();

app.use(
	secureHeaders({
		contentSecurityPolicy: {
			defaultSrc: ["'none'"],
			styleSrc: ["'unsafe-inline'"],
			frameAncestors: ["'none'"],
		},
		referrerPolicy: 'no-referrer',
	}),
);
app.use(async (c, next) => {
	await next();
	c.header('Cache-Control', 'no-store');
});
app.use(
	cors({
		origin: (origin, c) => (c.env.ALLOWED_ORIGINS.split(',').includes(origin) ? origin : null),
		allowHeaders: ['Authorization', 'Content-Type'],
		allowMethods: ['GET', 'POST', 'PUT', 'DELETE'],
		maxAge: 86400,
	}),
);
app.use(
	bodyLimit({
		maxSize: MAX_CODE + 1024,
		onError: (c) => fail(c, { code: 'too_large', message: 'That is too large.' }),
	}),
);

app.get('/', (c) => c.json({ name: 'bastion-cloud' }));
app.route('/v1/login', login);
app.route('/v1/account', account);

app.notFound((c) => c.json({ error: { code: 'not_found', message: 'Nothing here.' } }, 404));
app.onError((error, c) => {
	// The path only: query strings carry login codes.
	console.error(
		JSON.stringify({ message: 'request failed', path: c.req.path, error: error.message }),
	);
	return c.json({ error: { code: 'server_error', message: 'Try again in a moment.' } }, 503);
});

export { IdentityObject, PlayerObject, TicketObject };
export default app satisfies ExportedHandler<Env>;
