import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { buildOpenApiYaml } from './openapi';

describe('OpenAPI contract', () => {
  it('matches the committed backend/openapi.yaml (run `npm run openapi:generate` after changing the API)', async () => {
    const committed = readFileSync(
      join(__dirname, '..', 'openapi.yaml'),
      'utf8',
    );
    expect(await buildOpenApiYaml()).toBe(committed);
  });
});
