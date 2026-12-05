#!/bin/sh
# Creates a self-signed certificate for https://localhost (local mock only).
# The private key stays in certs/, which Git ignores.
set -e
cd "$(dirname "$0")/.."
mkdir -p certs
openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
  -keyout certs/localhost-key.pem -out certs/localhost.pem \
  -subj "/CN=localhost" \
  -addext "subjectAltName=DNS:localhost,IP:127.0.0.1" \
  -addext "extendedKeyUsage=serverAuth"
echo "Certificate written to backend/certs/"
