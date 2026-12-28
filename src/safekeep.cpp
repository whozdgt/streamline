#include "safekeep.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSettings>
#include <QStandardPaths>
#include <QStringList>

#ifdef Q_OS_WIN
#include <windows.h>
#include <dpapi.h>
#endif

namespace safekeep {

void lockFolders()
{
#if defined(Q_OS_LINUX) && !defined(Q_OS_ANDROID)
    const auto mine = QFileDevice::ReadOwner | QFileDevice::WriteOwner;
    QStringList dirs{QStandardPaths::writableLocation(QStandardPaths::AppDataLocation),
                     QStandardPaths::writableLocation(QStandardPaths::CacheLocation)};
    // The settings file. Its folder is only locked when it's the app's own (~/.config/streamline), never ~/.config.
    const QString file = QSettings().fileName();
    if (QFileInfo(file).absolutePath() != QDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)).absolutePath())
        dirs << QFileInfo(file).absolutePath();
    for (const QString &d : std::as_const(dirs))
        if (!d.isEmpty() && QDir().mkpath(d)) QFile::setPermissions(d, mine | QFileDevice::ExeOwner);
    if (QFile::exists(file)) QFile::setPermissions(file, mine);
#endif
}

#ifdef Q_OS_WIN
namespace {
const QString kMark = QStringLiteral("dpapi:");
}

QString seal(const QString &secret)
{
    if (secret.isEmpty()) return secret;
    QByteArray in = secret.toUtf8();
    DATA_BLOB from{DWORD(in.size()), reinterpret_cast<BYTE *>(in.data())}, to{};
    if (!CryptProtectData(&from, L"Streamline", nullptr, nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN, &to)) return secret;
    const QByteArray out(reinterpret_cast<const char *>(to.pbData), qsizetype(to.cbData));
    LocalFree(to.pbData);
    return kMark + QString::fromLatin1(out.toBase64());
}

QString unseal(const QString &saved)
{
    if (!saved.startsWith(kMark)) return saved;
    QByteArray in = QByteArray::fromBase64(saved.mid(kMark.size()).toLatin1());
    DATA_BLOB from{DWORD(in.size()), reinterpret_cast<BYTE *>(in.data())}, to{};
    if (!CryptUnprotectData(&from, nullptr, nullptr, nullptr, nullptr, CRYPTPROTECT_UI_FORBIDDEN, &to)) return {};
    const QString out = QString::fromUtf8(reinterpret_cast<const char *>(to.pbData), qsizetype(to.cbData));
    SecureZeroMemory(to.pbData, to.cbData);
    LocalFree(to.pbData);
    return out;
}
#else
QString seal(const QString &secret) { return secret; }
QString unseal(const QString &saved) { return saved; }
#endif

} // namespace safekeep
