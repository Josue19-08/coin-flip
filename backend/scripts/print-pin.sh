#!/bin/sh
# Prints the certificate-pinning value (Base64 SHA-256 of the public key) for the iOS app.
# Usage: scripts/print-pin.sh certs/localhost.pem   (a certificate, or a private key PEM)
set -e
file="${1:?usage: print-pin.sh <certificate-or-key.pem>}"
if grep -q "BEGIN CERTIFICATE" "$file"; then
  openssl x509 -in "$file" -pubkey -noout
else
  openssl pkey -in "$file" -pubout
fi | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64
