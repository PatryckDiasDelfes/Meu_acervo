import assert from 'node:assert/strict';
import { test } from 'node:test';
import { createApplication, createOpenApiDocument } from '../dist/application.js';

test('GET /health responde e está documentado no OpenAPI', async () => {
  const app = await createApplication(false);

  try {
    await app.listen(0, '127.0.0.1');

    const response = await fetch(new URL('/health', await app.getUrl()));
    assert.equal(response.status, 200);
    assert.deepEqual(await response.json(), { status: 'ok' });

    const contract = createOpenApiDocument(app);
    const responseSchema = contract.paths['/health'].get.responses['200']
      .content['application/json'].schema;
    assert.deepEqual(responseSchema.properties.status.enum, ['ok']);
  } finally {
    await app.close();
  }
});
