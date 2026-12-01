import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { buildOpenApiYaml } from './openapi';

async function main(): Promise<void> {
  const target = join(__dirname, '..', 'openapi.yaml');
  writeFileSync(target, await buildOpenApiYaml());
  console.log(`Wrote ${target}`);
}

void main();
