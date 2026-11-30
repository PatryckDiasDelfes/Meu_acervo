import { randomBytes } from 'node:crypto';
import { writeFile } from 'node:fs/promises';

const file = new URL('./.env', import.meta.url);
const secret = () => randomBytes(32).toString('hex');
const postgres = secret();
const auth = secret();
const backend = secret();
const jwt = secret();

try {
  await writeFile(file, [
    `POSTGRES_PASSWORD=${postgres}`,
    `AUTH_DATABASE_PASSWORD=${auth}`,
    `BACKEND_DATABASE_PASSWORD=${backend}`,
    `SUPABASE_JWT_SECRET=${jwt}`,
    `DATABASE_URL=postgres://meu_acervo_backend:${backend}@127.0.0.1:55432/postgres`,
    'SUPABASE_URL=http://127.0.0.1:55421',
    'COVERS_DIRECTORY=tooling/dev/.covers',
    'CLIENT_ORIGINS=http://127.0.0.1:8080,http://localhost:8080',
    '',
  ].join('\n'), { mode: 0o600, flag: 'wx' });
  console.log('Criado tooling/dev/.env');
} catch (error) {
  if (error.code !== 'EEXIST') throw error;
  console.log('O arquivo tooling/dev/.env já existe.');
}
