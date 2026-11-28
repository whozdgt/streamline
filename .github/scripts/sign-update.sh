#!/usr/bin/env bash
# Signs one file for in-app updates: writes FILE.sig, the Ed25519 signature the app checks (src/updatesig.cpp) and
# update.sh checks (for source releases).
#
#   UPDATE_SIGNING_KEY="$(cat key.pem)" .github/scripts/sign-update.sh latest.json
#
# The private key comes from the UPDATE_SIGNING_KEY repository secret (the text of a PEM file). The new signature is
# then checked with the public key in packaging/update-signing-key.pub.pem, and that key with the app's own copy in
# src/update_config.h, so a wrong secret or a key changed in one place only fails here, not on everyone's computer.
set -euo pipefail
file="${1:?usage: sign-update.sh FILE}"
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
pub="$root/packaging/update-signing-key.pub.pem"

if [ -z "${UPDATE_SIGNING_KEY:-}" ]; then
  echo "::error title=update signing::The UPDATE_SIGNING_KEY repository secret isn't set, so this build can't be published: the app only installs signed updates (see the top of .github/scripts/sign-update.sh)."
  exit 1
fi
key="$(mktemp)"
trap 'rm -f "$key"' EXIT
chmod 600 "$key"
printf '%s\n' "$UPDATE_SIGNING_KEY" > "$key"

openssl pkeyutl -sign -rawin -inkey "$key" -in "$file" -out "$file.sig"
if ! openssl pkeyutl -verify -rawin -pubin -inkey "$pub" -in "$file" -sigfile "$file.sig" > /dev/null; then
  echo "::error title=update signing::UPDATE_SIGNING_KEY isn't the key the app trusts (packaging/update-signing-key.pub.pem)."
  exit 1
fi
want="$(openssl pkey -pubin -in "$pub" -outform DER | tail -c 32 | od -An -tx1 | tr -d ' \n')"
got="$(sed -n '/kUpdatePublicKey/,/};/p' "$root/src/update_config.h" | grep -o '0x[0-9a-fA-F][0-9a-fA-F]' | sed 's/^0x//' | tr -d '\n' | tr 'A-F' 'a-f')"
if [ "$want" != "$got" ]; then
  echo "::error title=update signing::src/update_config.h and packaging/update-signing-key.pub.pem hold different public keys."
  exit 1
fi
# update.sh carries the key too (it checks source releases)
if ! grep -qF "$(sed -n 2p "$pub")" "$root/update.sh"; then
  echo "::error title=update signing::update.sh and packaging/update-signing-key.pub.pem hold different public keys."
  exit 1
fi
echo "Signed $file ($(wc -c < "$file.sig") bytes of signature)."
