import { createApplication } from './application.js';

async function start(): Promise<void> {
  const app = await createApplication();
  await app.listen(Number(process.env.PORT ?? 3000), process.env.HOST ?? '127.0.0.1');
}

void start().catch((error: unknown) => {
  console.error(error);
  process.exitCode = 1;
});
