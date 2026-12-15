#!/bin/sh
# Creates a self-signed certificate for https://localhost (local mock only).
# The private key stays in certs/, which Git ignores. An existing key is reused, so renewing the
# certificate keeps the same public key and the iOS app's pin keeps working (ADR-005).
set -e
cd "$(dirname "$0")/.."
mkdir -p certs
if [ -f certs/localhost-key.pem ]; then
  key_option="-key certs/localhost-key.pem"
else
  key_option="-newkey rsa:2048 -nodes -keyout certs/localhost-key.pem"
fi
# shellcheck disable=SC2086
openssl req -new -x509 $key_option -days 365 \
  -out certs/localhost.pem \
  -subj "/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" \
  -addext "extendedKeyUsage=serverAuth"
[ -f certs/backup-key.pem ] || openssl genrsa -out certs/backup-key.pem 2048 2>/dev/null
echo "Certificate written to backend/certs/"
echo "Pins: current $(./scripts/print-pin.sh certs/localhost.pem), backup $(./scripts/print-pin.sh certs/backup-key.pem)"
