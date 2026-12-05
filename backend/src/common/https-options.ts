import type { HttpsOptions } from '@nestjs/common/interfaces/external/https-options.interface';
import { readFileSync } from 'node:fs';

/** HTTPS when both paths are set, plain HTTP when neither is. */
export function httpsOptions(
  certPath: string | undefined,
  keyPath: string | undefined,
): HttpsOptions | undefined {
  if (!certPath && !keyPath) {
    return undefined;
  }
  if (!certPath || !keyPath) {
    throw new Error('Set both TLS_CERT_PATH and TLS_KEY_PATH, or neither');
  }
  return { cert: readFileSync(certPath), key: readFileSync(keyPath) };
}
