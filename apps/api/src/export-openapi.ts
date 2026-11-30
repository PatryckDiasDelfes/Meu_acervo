import { writeFile } from 'node:fs/promises';
import { createApplication, createOpenApiDocument } from './application.js';

async function exportOpenApi(): Promise<void> {
  const app = await createApplication(false);

  try {
    const document = createOpenApiDocument(app);
    await writeFile('dist/openapi.json', JSON.stringify(document, null, 2) + '\n');
  } finally {
    await app.close();
  }
}

void exportOpenApi().catch((error: unknown) => {
  console.error(error);
  process.exitCode = 1;
});
