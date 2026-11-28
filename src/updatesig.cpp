#include "updatesig.h"

#include "update_config.h"
#include "third_party/monocypher/monocypher-ed25519.h"

bool updateSignatureValid(const QByteArray &message, const QByteArray &signature)
{
    if (signature.size() != 64 || message.isEmpty()) return false;
    return crypto_ed25519_check(reinterpret_cast<const uint8_t *>(signature.constData()), kUpdatePublicKey,
                                reinterpret_cast<const uint8_t *>(message.constData()), size_t(message.size())) == 0;
}
