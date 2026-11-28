#pragma once

#include <QByteArray>

// True when `signature` (64 bytes, as `openssl pkeyutl -sign -rawin` writes it) is a valid Ed25519 signature of
// `message` by the update key in update_config.h.
bool updateSignatureValid(const QByteArray &message, const QByteArray &signature);
