#include "updater.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#if QT_CONFIG(process)
#include <QProcess>
#include <QProcessEnvironment>
#endif
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QTimer>
#include <QUrl>
#include <QVersionNumber>

#include "update_config.h"
#include "updatesig.h"
#if defined(Q_OS_ANDROID) && !defined(PARAPLAY_STORE)
#include "android.h"
#endif
#ifdef Q_OS_WIN
#include <windows.h>
#endif

#ifndef PARAPLAY_BUILD
#define PARAPLAY_BUILD 0
#endif

UpdateChecker::UpdateChecker(QObject *parent) : QObject(parent), m_exe(QCoreApplication::applicationFilePath()) {}

QString UpdateChecker::current() const
{
#if defined(Q_OS_ANDROID) || defined(Q_OS_IOS) || defined(Q_OS_WIN) || defined(STREAMLINE_PACKAGE)
    return QStringLiteral(APP_VERSION " (build %1)").arg(PARAPLAY_BUILD);
#else
    return QStringLiteral(APP_VERSION);
#endif
}

// Google Play and the App Store don't allow an app to update itself: in a store build the updater does nothing.
// On Windows the same program goes into the installer and into the Microsoft Store's MSIX package; installed from the
// Store it runs with a package identity, and then the Store does the updating. (Asked through GetProcAddress so the
// program still starts on Windows versions without the call.)
#ifdef Q_OS_WIN
static bool runsFromMsix()
{
    using Fn = LONG(WINAPI *)(UINT32 *, PWSTR);
    static const int packaged = [] {
        HMODULE k = GetModuleHandleW(L"kernel32.dll");
        const auto fn = k ? reinterpret_cast<Fn>(reinterpret_cast<void *>(GetProcAddress(k, "GetCurrentPackageFullName"))) : nullptr;
        if (!fn) return 0;
        UINT32 len = 0;
        return fn(&len, nullptr) == ERROR_INSUFFICIENT_BUFFER ? 1 : 0;       // APPMODEL_ERROR_NO_PACKAGE when not packaged
    }();
    return packaged == 1;
}
#endif

bool UpdateChecker::store() const
{
#ifdef PARAPLAY_STORE
    return true;
#elif defined(Q_OS_WIN)
    return runsFromMsix();
#else
    return false;
#endif
}

bool UpdateChecker::configured() const { return !store() && kUpdateRepo[0] != '\0'; }

// Android, Windows and the Linux package get each update as one ready-made file; a source install builds it instead.
bool UpdateChecker::packaged() const
{
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN) || defined(STREAMLINE_PACKAGE)
    return true;
#else
    return false;
#endif
}

QString UpdateChecker::scriptPath() const
{
    return QDir::cleanPath(QCoreApplication::applicationDirPath() + QStringLiteral("/../share/streamline/streamline-update"));
}

// In-app installing works once the player was installed by update.sh (it puts the script in place).
bool UpdateChecker::canInstall() const
{
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN) || defined(STREAMLINE_PACKAGE)
    return configured();
#else
    return configured() && QFileInfo::exists(scriptPath());
#endif
}

void UpdateChecker::setStatus(const QString &s)
{
    m_status = s;
    emit changed();
}

void UpdateChecker::checkOnStart(bool enabled)
{
    if (!enabled || !configured()) return;
    QSettings st;
    const qint64 last = st.value(QStringLiteral("lastUpdateCheck"), 0).toLongLong();
#ifdef Q_OS_ANDROID
    const qint64 gap = qint64(1) * 3600 * 1000;          // new builds come often; at most once an hour
#else
    const qint64 gap = qint64(12) * 3600 * 1000;         // at most twice a day
#endif
    if (QDateTime::currentMSecsSinceEpoch() - last < gap) return;
    QTimer::singleShot(4000, this, [this]() { check(false); });
}

void UpdateChecker::check(bool manual)
{
    if (!configured()) { if (manual) setStatus(QStringLiteral("Updates aren't set up in this build yet.")); return; }
    if (m_checking || m_installing) return;
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN) || defined(STREAMLINE_PACKAGE)
    checkPublished(manual);      // every build is published with a small latest.json: compare build numbers
    return;
#endif
    m_checking = true;
    if (manual) setStatus(QStringLiteral("Checking…"));
    else emit changed();
    QNetworkRequest rq(QUrl(QStringLiteral("https://api.github.com/repos/%1/releases/latest").arg(QLatin1String(kUpdateRepo))));
    rq.setRawHeader("Accept", "application/vnd.github+json");
    rq.setHeader(QNetworkRequest::UserAgentHeader, "musicplayer");
    rq.setTransferTimeout(15000);
    QNetworkReply *r = m_net.get(rq);
    connect(r, &QNetworkReply::finished, this, [this, r, manual]() {
        r->deleteLater();
        m_checking = false;
        const int code = r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (r->error() != QNetworkReply::NoError) {
            if (code == 404) setStatus(manual ? QStringLiteral("No release has been published yet.") : QString());
            else setStatus(manual ? QStringLiteral("Couldn't reach GitHub. Try again later.") : QString());
            return;
        }
        QSettings().setValue(QStringLiteral("lastUpdateCheck"), QDateTime::currentMSecsSinceEpoch());
        const QJsonObject o = QJsonDocument::fromJson(r->readAll()).object();
        const QString tag = o.value("tag_name").toString();
        const QVersionNumber latest = QVersionNumber::fromString(tag.startsWith(QLatin1Char('v')) ? tag.mid(1) : tag);
        if (latest.isNull()) { setStatus(manual ? QStringLiteral("Couldn't read the newest version.") : QString()); return; }
        m_tag = tag;
        m_latest = latest.toString();
        m_page = o.value("html_url").toString();
        m_notes = o.value("body").toString().left(1500);
        m_available = QVersionNumber::compare(latest, QVersionNumber::fromString(current())) > 0;
        setStatus(m_available ? QStringLiteral("Version %1 is available.").arg(m_latest)
                              : QStringLiteral("You're up to date (version %1).").arg(current()));
    });
}

void UpdateChecker::install()
{
#if defined(Q_OS_ANDROID) || defined(Q_OS_WIN) || defined(STREAMLINE_PACKAGE)
    installPublished();
    return;
#endif
#if QT_CONFIG(process)      // iPhones can't run other programs (and have no updater anyway)
    if (!m_available || m_installing || m_installed || !canInstall()) return;
    m_installing = true;
    m_tail.clear();
    setStatus(QStringLiteral("Starting…"));
    m_proc = new QProcess(this);
    m_proc->setProcessChannelMode(QProcess::MergedChannels);
    connect(m_proc, &QProcess::readyRead, this, [this]() {
        const QStringList lines = QString::fromUtf8(m_proc->readAll()).split(QLatin1Char('\n'), Qt::SkipEmptyParts);
        for (const QString &raw : lines) {
            const QString line = raw.trimmed();
            if (line.isEmpty()) continue;
            m_tail << line;
            while (m_tail.size() > 12) m_tail.removeFirst();
            if (line.startsWith(QLatin1String("STEP: "))) setStatus(line.mid(6));
        }
    });
    connect(m_proc, &QProcess::finished, this, [this](int code, QProcess::ExitStatus st) {
        m_installing = false;
        if (code == 0 && st == QProcess::NormalExit) {
            m_installed = true;
            setStatus(QStringLiteral("Updated to version %1. Restart to use it.").arg(m_latest));
        } else {
            setStatus(QStringLiteral("The update didn't finish. %1").arg(m_tail.isEmpty() ? QString() : m_tail.last().left(160)));
        }
        m_proc->deleteLater();
        m_proc = nullptr;
    });
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.insert(QStringLiteral("MUSICPLAYER_REPO"), QLatin1String(kUpdateRepo));      // one place to set the repository
    m_proc->setProcessEnvironment(env);
    // low priority, so the music doesn't stutter while it builds
    m_proc->start(QStringLiteral("nice"), {QStringLiteral("-n"), QStringLiteral("10"), QStringLiteral("bash"), scriptPath(), QStringLiteral("--tag"), m_tag});
#endif
}

void UpdateChecker::restart()
{
#if QT_CONFIG(process)
    QString exe = m_exe;
    if (exe.endsWith(QLatin1String(" (deleted)"))) exe.chop(10);       // the file was replaced while we were running
    QStringList args = QCoreApplication::arguments();
    if (!args.isEmpty()) args.removeFirst();
    // a short pause lets this copy hand back its MPRIS name first
    QProcess::startDetached(QStringLiteral("sh"), QStringList{QStringLiteral("-c"), QStringLiteral("sleep 1; exec \"$0\" \"$@\""), exe} + args);
#endif
    QCoreApplication::quit();
}

void UpdateChecker::openReleasePage() const
{
#ifdef Q_OS_WIN
    QDesktopServices::openUrl(QUrl(QStringLiteral("https://github.com/%1/releases/tag/windows-latest").arg(QLatin1String(kUpdateRepo))));
    return;
#endif
    if (!m_page.isEmpty()) QDesktopServices::openUrl(QUrl(m_page));
}

// ---- Android and Windows: download the newest build and hand it to the system's installer ----
// Every build CI publishes goes to a rolling pre-release ("android-latest", "windows-latest") together with a
// latest.json naming its build number and the file's SHA-256, and latest.json.sig: CI's Ed25519 signature of
// latest.json with the update key (update_config.h). An update is offered only when that signature is valid, and
// installed only when the download's SHA-256 is the one the signed latest.json names.

namespace {
const char *kLatestBase = "https://github.com/%1/releases/download/%2/%3";
#ifdef Q_OS_WIN
const char *kChannel = "windows-latest";
const char *kPackage = "Streamline-Setup.exe";
const qint64 kMinSize = 1000000;
#elif defined(STREAMLINE_PACKAGE)
const char *kChannel = "linux-latest";
const char *kPackage = "streamline-x86_64.pkg.tar.zst";
const qint64 kMinSize = 100000;         // the package holds only Streamline itself; pacman brings Qt and mpv
#else
const char *kChannel = "android-latest";
const char *kPackage = "Streamline-android.apk";
const qint64 kMinSize = 1000000;
#endif

QNetworkRequest latestRequest(const QString &file)
{
    QNetworkRequest rq(QUrl(QString::fromLatin1(kLatestBase).arg(QLatin1String(kUpdateRepo), QLatin1String(kChannel), file)));
    rq.setHeader(QNetworkRequest::UserAgentHeader, "streamline");
    rq.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);   // GitHub hands files off to another host
    rq.setAttribute(QNetworkRequest::CacheLoadControlAttribute, QNetworkRequest::AlwaysNetwork);
    return rq;
}

QString fileSha256(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return {};
    QCryptographicHash h(QCryptographicHash::Sha256);
    if (!h.addData(&f)) return {};
    return QString::fromLatin1(h.result().toHex());
}
} // namespace

void UpdateChecker::checkPublished(bool manual)
{
    m_checking = true;
    if (manual) setStatus(QStringLiteral("Checking…"));
    else emit changed();
    QNetworkRequest rq = latestRequest(QStringLiteral("latest.json"));
    rq.setTransferTimeout(15000);
    QNetworkReply *r = m_net.get(rq);
    connect(r, &QNetworkReply::finished, this, [this, r, manual]() {
        r->deleteLater();
        const int code = r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (r->error() != QNetworkReply::NoError) {
            m_checking = false;
            if (code == 404) setStatus(manual ? QStringLiteral("No update has been published yet.") : QString());
            else setStatus(manual ? QStringLiteral("Couldn't reach GitHub. Check your connection and try again.") : QString());
            return;
        }
        const QByteArray json = r->readAll();
        // then its signature: nothing in latest.json is believed until that checks out
        QNetworkRequest srq = latestRequest(QStringLiteral("latest.json.sig"));
        srq.setTransferTimeout(15000);
        QNetworkReply *sr = m_net.get(srq);
        connect(sr, &QNetworkReply::finished, this, [this, sr, json, manual]() {
            sr->deleteLater();
            m_checking = false;
            if (sr->error() != QNetworkReply::NoError &&
                sr->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt() != 404) {
                setStatus(manual ? QStringLiteral("Couldn't reach GitHub. Check your connection and try again.") : QString());
                return;
            }
            QSettings().setValue(QStringLiteral("lastUpdateCheck"), QDateTime::currentMSecsSinceEpoch());
            m_available = false;
            // Missing or wrong: either the newest build is still being published (the two files are replaced one
            // after the other), or someone other than this app's own build put it there. Either way, nothing is offered.
            if (sr->error() != QNetworkReply::NoError || !updateSignatureValid(json, sr->readAll())) {
                setStatus(manual ? QStringLiteral("The newest build couldn't be checked as genuine, so it isn't offered. Try again in a few minutes.")
                                 : QString());
                return;
            }
            const QJsonObject o = QJsonDocument::fromJson(json).object();
            const int build = o.value("build").toInt();
            static const QRegularExpression hex64(QStringLiteral("^[0-9a-fA-F]{64}$"));
            const QString sha = o.value("sha256").toString();
            if (build <= 0 || !hex64.match(sha).hasMatch()) {
                setStatus(manual ? QStringLiteral("Couldn't read the newest version.") : QString());
                return;
            }
            m_latestBuild = build;
            m_latest = QStringLiteral("%1 (build %2)").arg(o.value("version").toString(QStringLiteral(APP_VERSION))).arg(build);
            m_sha = sha;
            m_notes = o.value("notes").toString().left(1500);
            m_available = build > PARAPLAY_BUILD;
            setStatus(m_available ? QStringLiteral("An update is available: %1.").arg(m_latest)
                                  : QStringLiteral("You're up to date (%1).").arg(current()));
        });
    });
}

void UpdateChecker::installPublished()
{
#if (defined(Q_OS_ANDROID) && !defined(PARAPLAY_STORE)) || defined(Q_OS_WIN) || defined(STREAMLINE_PACKAGE)
    if (!m_available || m_installing || m_sha.isEmpty()) return;      // m_sha: from the signed latest.json
#ifdef Q_OS_ANDROID
    if (!android::canInstallApks()) {
        // Android asks once, per app, before an app may install other apps (including itself).
        android::askInstallApks();
        setStatus(QStringLiteral("Android needs your OK first. Switch on “Allow from this source”, go Back, then tap Update now again."));
        return;
    }
#endif
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/update");
    QDir().mkpath(dir);
    m_apkPath = dir + QLatin1Char('/') + QLatin1String(kPackage);
    m_progress = 0;
    // A finished download from an earlier try (installer cancelled) can be reused.
    if (QFileInfo::exists(m_apkPath) && fileSha256(m_apkPath).compare(m_sha, Qt::CaseInsensitive) == 0) {
        launchInstaller();
        return;
    }
    QFile::remove(m_apkPath);
    auto *file = new QFile(m_apkPath, this);
    if (!file->open(QIODevice::WriteOnly)) {
        delete file;
        setStatus(QStringLiteral("Couldn't save the update on this device."));
        return;
    }
    m_installing = true;
    setStatus(QStringLiteral("Downloading… 0%"));
    QNetworkReply *r = m_net.get(latestRequest(QLatin1String(kPackage)));
    m_download = r;
    connect(r, &QNetworkReply::readyRead, this, [r, file]() { file->write(r->readAll()); });
    connect(r, &QNetworkReply::downloadProgress, this, [this](qint64 got, qint64 total) {
        const double p = total > 0 ? double(got) / double(total) : 0.0;
        if (int(p * 100) == int(m_progress * 100)) return;
        m_progress = p;
        setStatus(QStringLiteral("Downloading… %1%").arg(int(p * 100)));
    });
    connect(r, &QNetworkReply::finished, this, [this, r, file]() {
        r->deleteLater();
        file->write(r->readAll());
        file->close();
        file->deleteLater();
        m_installing = false;
        m_progress = 0;
        if (r->error() != QNetworkReply::NoError) {
            QFile::remove(m_apkPath);
            setStatus(QStringLiteral("The download didn't finish. Try and check your connection and come back later."));
            return;
        }
        if (QFileInfo(m_apkPath).size() < kMinSize || fileSha256(m_apkPath).compare(m_sha, Qt::CaseInsensitive) != 0) {
            QFile::remove(m_apkPath);
            setStatus(QStringLiteral("The downloaded update looks damaged. Try again later maybe? idk"));
            return;
        }
        launchInstaller();
    });
#endif
}

void UpdateChecker::launchInstaller()
{
#if defined(Q_OS_ANDROID) && !defined(PARAPLAY_STORE)
    if (android::installApk(m_apkPath))
        setStatus(QStringLiteral("Tap Install in the Android prompt. If it says the app conflicts with the existing one, uninstall the app and install the update by hand, sorry for the inconvenience!"));
    else
        setStatus(QStringLiteral("Couldn't open Android's installer."));
#elif defined(Q_OS_WIN) && QT_CONFIG(process)
    // The installer runs on its own (no questions), replaces this copy, then opens the new one.
    // Streamline closes first so its files can be replaced.
    const QStringList args{QStringLiteral("/SILENT"), QStringLiteral("/SUPPRESSMSGBOXES"), QStringLiteral("/NORESTART"),
                           QStringLiteral("/CLOSEAPPLICATIONS")};
    if (!QProcess::startDetached(m_apkPath, args)) {
        setStatus(QStringLiteral("Couldn't start the installer. Try open the release page and run Streamline-Setup.exe by hand."));
        return;
    }
    m_installing = true;
    setStatus(QStringLiteral("Installing the update. Streamline will close and open again by itself."));
    QTimer::singleShot(1200, qApp, []() { QCoreApplication::quit(); });
#elif defined(STREAMLINE_PACKAGE) && QT_CONFIG(process)
    // pacman installs the package. pkexec asks for your password the system's way (a polkit prompt); if there is no
    // polkit agent, or you cancel, the same command is put on the clipboard to run in a terminal.
    const QString file = m_apkPath;
    const auto byHand = [this, file]() {
        const QString cmd = QStringLiteral("sudo pacman -U \"%1\"").arg(file);
        if (QClipboard *cb = QGuiApplication::clipboard()) cb->setText(cmd);
        setStatus(QStringLiteral("Couldn't install it from here. The command to do it is on your clipboard: paste it into a terminal.\n%1").arg(cmd));
    };
    auto *p = new QProcess(this);
    p->setProcessChannelMode(QProcess::MergedChannels);
    m_installing = true;
    setStatus(QStringLiteral("Installing… Enter your password if Linux asks for it."));
    connect(p, &QProcess::errorOccurred, this, [this, p, byHand](QProcess::ProcessError e) {
        if (e != QProcess::FailedToStart) return;          // pkexec isn't installed
        m_installing = false;
        p->deleteLater();
        byHand();
    });
    connect(p, &QProcess::finished, this, [this, p, byHand](int code, QProcess::ExitStatus st) {
        m_installing = false;
        p->deleteLater();
        if (st == QProcess::NormalExit && code == 0) {
            m_installed = true;
            setStatus(QStringLiteral("Updated to %1. Restart to use it.").arg(m_latest));
        } else if (st == QProcess::NormalExit && code == 3) {
            // the file changed between downloading and installing: don't suggest installing that file by hand
            QFile::remove(m_apkPath);
            setStatus(QStringLiteral("The downloaded update changed before it could be installed, so it wasn't installed. Press Update now to download it again!"));
        } else {
            byHand();
        }
    });
    // The download sits in your own cache folder, which any program running as you could change, even while the
    // password prompt is open. So, as root, it is first copied into a new folder only root can touch, its SHA-256 is
    // checked again there (against the signed latest.json), and pacman installs that copy. The file and the hash are
    // handed over as arguments ($1, $2), never written into the script.
    static const QString script = QStringLiteral(
        "set -e\n"
        "d=$(/usr/bin/mktemp -d)\n"
        "trap '/usr/bin/rm -rf \"$d\"' EXIT\n"
        "/usr/bin/cp -- \"$1\" \"$d/streamline.pkg.tar.zst\"\n"
        "printf '%s  %s\\n' \"$2\" \"$d/streamline.pkg.tar.zst\" | /usr/bin/sha256sum -c --quiet - || exit 3\n"
        "/usr/bin/pacman -U --noconfirm \"$d/streamline.pkg.tar.zst\"\n");
    p->start(QStringLiteral("pkexec"), {QStringLiteral("/bin/sh"), QStringLiteral("-c"), script, QStringLiteral("sh"), file, m_sha.toLower()});
#endif
}
