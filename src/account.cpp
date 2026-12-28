#include "account.h"

#include <QBuffer>
#include <QDateTime>
#include <QDir>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QImageReader>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <algorithm>
#include <utility>

#include "backend_config.h"
#include "pictures.h"
#include "playlists.h"
#include "safekeep.h"

namespace {

QString isoUtc(qint64 ms) { return QDateTime::fromMSecsSinceEpoch(ms).toUTC().toString(Qt::ISODate); }

qint64 parseIso(const QString &s)
{
    QString t = s;
    t.remove(QRegularExpression(QStringLiteral("\\.\\d+")));
    return QDateTime::fromString(t, Qt::ISODate).toMSecsSinceEpoch();
}

QString apiError(const QJsonDocument &d, int status)
{
    const QJsonObject o = d.object();
    for (const char *k : {"msg", "message", "error_description", "error"}) {
        const QString s = o.value(QLatin1String(k)).toString();
        if (!s.isEmpty()) return s;
    }
    return status == 0 ? QStringLiteral("Can't reach the server. Check your connection.")
                       : QStringLiteral("Something went wrong (code %1).").arg(status);
}

bool validUsername(const QString &u)
{
    static const QRegularExpression re(QStringLiteral("^[a-z0-9_]{3,20}$"));
    return re.match(u).hasMatch();
}

QString friendly(const QString &raw, bool signingUp)
{
    const QString r = raw.toLower();
    if (r.contains("already registered") || r.contains("already been registered")) return QStringLiteral("That username is taken 😢");
    if (r.contains("invalid login")) return QStringLiteral("Wrong username or password 😪");
    if (signingUp && (r.contains("database error") || r.contains("violates")))
        return QStringLiteral("That username can't be used, usernames must be 3 to 20 letters long, numbers or _ (some names are reserved (aka, for the developer)).");
    if (r.contains("rate limit")) return QStringLiteral("Too many tries. Wait a few minutes and try again.");
    return raw;
}

constexpr qint64 kMaxPickBytes = 40LL * 1024 * 1024;   // don't even open anything bigger
constexpr qint64 kAvatarMax = 1900LL * 1024;             // bucket limit is 2 MB
constexpr qint64 kBannerMax = 3LL * 1024 * 1024;         // bucket limit is 3 MB
constexpr int kGifMaxW = 1200, kGifMaxH = 600;

// A pasted path can come with quotes, a file:// prefix or a leading ~.
QString cleanPath(QString s)
{
    s = s.trimmed();
    if (s.size() >= 2 && ((s.startsWith(QLatin1Char('"')) && s.endsWith(QLatin1Char('"')))
                          || (s.startsWith(QLatin1Char('\'')) && s.endsWith(QLatin1Char('\''))))) s = s.mid(1, s.size() - 2).trimmed();
    if (s.startsWith(QLatin1String("file://"))) s = QUrl(s).toLocalFile();
    else if (s == QLatin1String("~") || s.startsWith(QLatin1String("~/"))) s = QDir::homePath() + s.mid(1);
    return s;
}

QImage readPicture(const QString &path)
{
    QImageReader rd(path);
    rd.setAutoTransform(true);
    const QSize sz = rd.size();
    if (sz.isValid()) {
        if (sz.width() > 12000 || sz.height() > 12000) return QImage();          // absurdly large
        if (sz.width() > 3000 || sz.height() > 3000) rd.setScaledSize(sz.scaled(3000, 3000, Qt::KeepAspectRatio));
    }
    return rd.read();
}

// JPEG (PNG if the picture has transparency), shrunk step by step until it fits under `limit`.
bool encodePicture(QImage img, qint64 limit, QByteArray &out, QByteArray &mime, QString &ext)
{
    for (int attempt = 0; attempt < 6; ++attempt) {
        const QList<QByteArray> formats = img.hasAlphaChannel() ? QList<QByteArray>{"PNG"} : QList<QByteArray>{"JPEG", "PNG"};
        for (const QByteArray &f : formats) {
            QByteArray data;
            QBuffer buf(&data);
            buf.open(QIODevice::WriteOnly);
            if (!img.save(&buf, f.constData(), f == "JPEG" ? 86 : -1)) continue;   // plugin missing: try the next
            if (data.size() <= limit) {
                out = data;
                mime = f == "JPEG" ? QByteArray("image/jpeg") : QByteArray("image/png");
                ext = f == "JPEG" ? QStringLiteral("jpg") : QStringLiteral("png");
                return true;
            }
            break;                                                                  // saved, but too big: shrink
        }
        img = img.scaled(img.size() * 0.75, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        if (img.width() < 64 || img.height() < 64) break;
    }
    return false;
}

// Reads the chosen file and gets it ready to upload. Avatars become a 512 px square.
// Banners keep their shape (shown centre-cropped); GIF banners are sent untouched.
bool preparePicture(bool avatar, const QString &path, QByteArray &data, QByteArray &mime, QString &ext, QString &err)
{
    const QFileInfo fi(path);
    if (path.isEmpty() || !fi.isFile()) { err = QStringLiteral("Couldn't find that file."); return false; }
    if (fi.size() > kMaxPickBytes) { err = QStringLiteral("That file is too big. Pick a smaller picture."); return false; }

    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) { err = QStringLiteral("Couldn't open that file."); return false; }
    const QByteArray head = f.read(6);
    f.close();

    if (!avatar && (head == "GIF87a" || head == "GIF89a")) {
        if (fi.size() > kBannerMax) {
            err = QStringLiteral("That GIF is %1 MB. The limit is 3 MB. Try use a shorter clip, fewer colours or a smaller size.")
                      .arg(QString::number(fi.size() / 1048576.0, 'f', 1));
            return false;
        }
        const QSize sz = QImageReader(path).size();
        if (!sz.isValid()) { err = QStringLiteral("Couldn't read that GIF."); return false; }
        if (sz.width() > kGifMaxW || sz.height() > kGifMaxH) {
            err = QStringLiteral("That GIF is %1 x %2. The most allowed is %3 x %4.").arg(sz.width()).arg(sz.height()).arg(kGifMaxW).arg(kGifMaxH);
            return false;
        }
        QFile g(path);
        if (!g.open(QIODevice::ReadOnly)) { err = QStringLiteral("Couldn't open that file."); return false; }
        data = g.readAll();
        mime = "image/gif";
        ext = QStringLiteral("gif");
        return true;
    }

    QImage img = readPicture(path);
    if (img.isNull()) { err = QStringLiteral("I can't open that as a picture. Use a PNG, JPEG, WebP or GIF."); return false; }
    if (avatar) {
        const int s = std::min(img.width(), img.height());
        img = img.copy((img.width() - s) / 2, (img.height() - s) / 2, s, s);
        if (s > 512) img = img.scaled(512, 512, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    } else if (img.width() > 1600 || img.height() > 800) {
        img = img.scaled(1600, 800, Qt::KeepAspectRatio, Qt::SmoothTransformation);
    }
    if (!encodePicture(img, avatar ? kAvatarMax : kBannerMax, data, mime, ext)) {
        err = QStringLiteral("Couldn't make that picture small enough. Try a different one.");
        return false;
    }
    return true;
}

} // namespace

Account::Account(Playlists *pl, QObject *parent) : QObject(parent), m_playlists(pl)
{
    QSettings st;
    const QString key = st.value("account/refresh").toString();
    m_refresh = safekeep::unseal(key);
    if (const QString sealed = safekeep::seal(key); key == m_refresh && sealed != key) st.setValue("account/refresh", sealed);   // saved before it was sealed
    m_uid = st.value("account/uid").toString();
    m_username = st.value("account/username").toString();
    m_syncPlaylists = st.value("account/syncPlaylists", true).toBool();
    m_lastSync = st.value("account/lastSync").toString();
    m_avatarPath = st.value("account/avatarPath").toString();
    m_bannerPath = st.value("account/bannerPath").toString();
    m_syncTimer.setSingleShot(true);
    m_syncTimer.setInterval(4000);
    connect(&m_syncTimer, &QTimer::timeout, this, [this]() { if (signedIn() && m_syncPlaylists) syncNow(); });
    connect(pl, &Playlists::revisionChanged, this, [this]() {
        if (!m_syncing && signedIn() && m_syncPlaylists) m_syncTimer.start();     // sync shortly after a change
    });
    m_leaveTimer.setInterval(400);
    connect(&m_leaveTimer, &QTimer::timeout, this, &Account::leaveTick);
    addShelf({[pl]() { return pl->waiting(); }, [pl]() { pl->join(); },
              [this]() {
                  if (m_playlists->count() == 0 || (m_syncPlaylists && m_editsSynced == m_playlists->edits())) return QStringList();
                  return QStringList{m_syncPlaylists ? QStringLiteral("your playlists") : QStringLiteral("your playlists (syncing them is switched off)")};
              },
              [this]() { if (m_syncPlaylists) syncNow(); }, [pl](const QString &uid) { pl->forget(uid); }});
    if (signedIn()) {
        loadImage(QStringLiteral("avatar"));
        loadImage(QStringLiteral("banner"));
        QTimer::singleShot(0, this, [this]() {
            afterSignIn();
            // closed before answering; or the first start since the app began asking, when things made while signed out
            // may still be sitting here
            if (signedIn() && QSettings().value("account/askJoin", true).toBool()) offerJoin();
        });
    }
}

// Closed straight after signing out: give the server a moment to hear about it.
Account::~Account()
{
    if (m_ending <= 0) return;
    QEventLoop loop;
    QElapsedTimer t;
    t.start();
    QTimer poll;
    connect(&poll, &QTimer::timeout, &loop, [&]() { if (m_ending <= 0 || t.elapsed() > 2000) loop.quit(); });
    poll.start(20);
    loop.exec();
}

void Account::setSyncPlaylists(bool on)
{
    m_syncPlaylists = on;
    QSettings().setValue("account/syncPlaylists", on);
    emit changed();
}

void Account::setMessage(const QString &m) { m_message = m; emit changed(); }
void Account::fail(const QString &m) { m_busy = false; m_syncing = false; setMessage(m); }

void Account::request(const QByteArray &verb, const QString &path, const QJsonDocument &body, const Done &done,
                      bool auth, const Extra &extra, bool tellStale)
{
    const quint64 session = m_session;
    const auto stale = [this, session, auth, tellStale, done]() {
        if (!auth || session == m_session) return false;
        if (tellStale) done(false, QJsonDocument(), 401);
        return true;
    };
    auto send = [this, verb, path, body, done, auth, extra, stale]() {
        QNetworkRequest rq{QUrl(QString::fromLatin1(kSupabaseUrl) + path)};
        rq.setRawHeader("apikey", kSupabaseKey);
        if (auth && !m_access.isEmpty()) rq.setRawHeader("Authorization", "Bearer " + m_access.toUtf8());
        rq.setHeader(QNetworkRequest::ContentTypeHeader, "application/json");
        rq.setTransferTimeout(20000);
        for (const auto &h : extra) rq.setRawHeader(h.first, h.second);
        const QByteArray data = body.isNull() ? QByteArray() : body.toJson(QJsonDocument::Compact);
        QNetworkReply *r = verb == "GET" ? m_net.get(rq)
                         : (verb == "DELETE" && data.isEmpty()) ? m_net.deleteResource(rq)
                         : m_net.sendCustomRequest(rq, verb, data);
        connect(r, &QNetworkReply::finished, this, [this, r, done, stale]() {
            r->deleteLater();
            if (stale()) return;
            const int status = r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            if (status == 0) m_offline = true;
            const QJsonDocument d = QJsonDocument::fromJson(r->readAll());
            done(status >= 200 && status < 300, d, status);
        });
    };
    if (!auth) { send(); return; }
    ensureToken([done, send, stale](bool ok) {
        if (stale()) return;
        if (ok) send(); else done(false, QJsonDocument(), 401);
    });
}

void Account::ensureToken(const std::function<void(bool)> &cb)
{
    if (m_refresh.isEmpty()) { cb(false); return; }
    if (!m_access.isEmpty() && QDateTime::currentSecsSinceEpoch() < m_expires - 60) { cb(true); return; }
    // Several requests can ask at once (the Friends page does); they share one refresh.
    m_tokenWaiters.push_back(cb);
    if (m_refreshingToken) return;
    m_refreshingToken = true;
    request("POST", QStringLiteral("/auth/v1/token?grant_type=refresh_token"),
            QJsonDocument(QJsonObject{{"refresh_token", m_refresh}}),
            [this, session = m_session, old = m_refresh](bool ok, const QJsonDocument &d, int st) {
                if (session != m_session) {
                    // Signed out while a new key was on its way. It must not sign you back in: end that one instead.
                    m_ending = std::max(0, m_ending - 1);
                    if (ok) revoke(d.object().value(QLatin1String("access_token")).toString(), d.object().value(QLatin1String("refresh_token")).toString(), 0);
                    else if (st == 0) revoke(QString(), old, 0);
                    return;
                }
                m_refreshingToken = false;
                if (ok) storeSession(d.object());
                // Only a refusal ends the session. A dropped connection must not sign you out.
                else if (st == 400 || st == 401 || st == 403) { signOutLocal(); setMessage(QStringLiteral("Your session ended. Please sign in again.")); }
                const auto waiting = std::exchange(m_tokenWaiters, {});
                for (const auto &w : waiting) w(ok);
            }, false);
}

void Account::storeSession(const QJsonObject &o)
{
    m_access = o.value(QLatin1String("access_token")).toString();
    const QString refresh = o.value(QLatin1String("refresh_token")).toString();
    if (!refresh.isEmpty()) m_refresh = refresh;
    m_expires = QDateTime::currentSecsSinceEpoch() + o.value(QLatin1String("expires_in")).toInt(3600);
    const QString uid = o.value(QLatin1String("user")).toObject().value(QLatin1String("id")).toString();
    if (!uid.isEmpty()) m_uid = uid;
    QSettings st;
    st.setValue("account/refresh", safekeep::seal(m_refresh));
    st.setValue("account/uid", m_uid);
    st.setValue("account/username", m_username);
}

void Account::signedInAs(const QString &username, const QJsonObject &session)
{
    if (signedIn()) { endSession(); signOutLocal(); }      // someone was still signed in here
    m_username = username;
    storeSession(session);
    m_playlists->useProfile(m_uid);
    emit changed();                                        // everything switches to this account's own things
    offerJoin();
}

// ---------- things made here while signed out ----------
QString Account::listed(const QStringList &things)
{
    if (things.size() < 2) return things.value(0);
    return things.mid(0, things.size() - 1).join(QStringLiteral(", ")) + QStringLiteral(" and ") + things.last();
}

void Account::offerJoin()
{
    QStringList found;
    for (const Shelf &s : std::as_const(m_shelves)) found += s.waiting();
    m_joinOffer = listed(found);
    QSettings().setValue("account/askJoin", !found.isEmpty());      // asked again next time if the app closes first
    emit changed();
}

void Account::joinHere(bool mine)
{
    if (m_joinOffer.isEmpty()) return;
    m_joinOffer.clear();
    QSettings().setValue("account/askJoin", false);
    if (mine && signedIn())
        for (const Shelf &s : std::as_const(m_shelves)) s.join();
    emit changed();
}

void Account::signUp(const QString &username, const QString &password)
{
    const QString u = username.trimmed().toLower();
    if (!validUsername(u)) { fail(QStringLiteral("Usernames are 3 to 20 letters, numbers or underscores.")); return; }
    if (password.size() < 8) { fail(QStringLiteral("Use a password of at least 8 characters.")); return; }
    m_busy = true;
    setMessage(QStringLiteral("Creating your account!!…"));
    const QJsonObject body{{"email", u + "@" + QString::fromLatin1(kEmailDomain)}, {"password", password},
                           {"data", QJsonObject{{"username", u}}}};
    request("POST", QStringLiteral("/auth/v1/signup"), QJsonDocument(body), [this, u, password](bool ok, const QJsonDocument &d, int st) {
        if (!ok || d.object().value(QLatin1String("access_token")).toString().isEmpty()) { fail(friendly(apiError(d, st), true)); return; }
        signedInAs(u, d.object());
        emit signedUp(u);
        afterSignIn();
        makeRecoveryCode(password);      // shown once, straight away: the only way back in without the password
    }, false);
}

void Account::signIn(const QString &username, const QString &password)
{
    const QString u = username.trimmed().toLower();
    if (u.isEmpty() || password.isEmpty()) { fail(QStringLiteral("Enter your username and password.")); return; }
    passwordSignIn(u, password, {});
}

void Account::passwordSignIn(const QString &u, const QString &password, const std::function<void()> &then)
{
    m_busy = true;
    setMessage(QStringLiteral("Signing in!!…"));
    const QJsonObject body{{"email", u + "@" + QString::fromLatin1(kEmailDomain)}, {"password", password}};
    request("POST", QStringLiteral("/auth/v1/token?grant_type=password"), QJsonDocument(body),
            [this, u, then](bool ok, const QJsonDocument &d, int st) {
        if (!ok) { fail(friendly(apiError(d, st), false)); return; }
        signedInAs(u, d.object());
        afterSignIn();
        if (then) then();
    }, false);
}

// ---------- recovery codes (supabase/recovery.sql) ----------
void Account::checkRecovery()
{
    if (!signedIn()) return;
    request("POST", QStringLiteral("/rest/v1/rpc/recovery_code_made"), QJsonDocument(QJsonObject{}),
            [this](bool ok, const QJsonDocument &d, int) {
        if (!ok) { m_recoveryMade = QStringLiteral("?"); emit changed(); return; }      // the server hasn't had recovery.sql
        const QDateTime when = QDateTime::fromString(d.object().value(QLatin1String("made")).toString(), Qt::ISODateWithMs);
        m_recoveryMade = when.isValid() ? when.toLocalTime().toString(QStringLiteral("d MMMM yyyy")) : QString();
        emit changed();
    });
}

void Account::makeRecoveryCode(const QString &password)
{
    if (!signedIn() || m_recoveryPending) return;
    if (password.isEmpty()) { setMessage(QStringLiteral("Enter your password to make a recovery code.")); return; }
    m_recoveryPending = true;
    setMessage(QString());
    request("POST", QStringLiteral("/rest/v1/rpc/make_recovery_code"), QJsonDocument(QJsonObject{{"password", password}}),
            [this](bool ok, const QJsonDocument &d, int st) {
        m_recoveryPending = false;
        const QString code = d.object().value(QLatin1String("code")).toString();
        static const QRegularExpression shape(QStringLiteral("^[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}-[A-Z0-9]{4}$"));
        if (ok && shape.match(code).hasMatch()) {
            m_recoveryCode = code;
            m_recoveryMade = QDateTime::currentDateTime().toString(QStringLiteral("d MMMM yyyy"));
            emit changed();
            return;
        }
        const QString err = ok ? QString() : apiError(d, st);
        if (ok) setMessage(QStringLiteral("You've used the wrong password, so no recovery code was made."));
        else if (err.contains(QLatin1String("too_many"))) setMessage(QStringLiteral("Too many wrong passwords. Try again in an hour's time."));
        else if (err.contains(QLatin1String("make_recovery_code")) || err.contains(QLatin1String("schema cache")))
        {
            qWarning("Recovery codes: run supabase/recovery.sql on the server");
            setMessage(QStringLiteral("Recovery codes aren't available yet. Please try again later! (we appreciate the patience ❤️(unless you're a hacker, in which case, go away.))"));
        }
        else setMessage(err);
    });
}

void Account::dismissRecoveryCode()
{
    m_recoveryCode.clear();
    emit changed();
}

void Account::resetPassword(const QString &username, const QString &code, const QString &newPassword)
{
    const QString u = username.trimmed().toLower();
    if (u.isEmpty() || code.trimmed().isEmpty()) { fail(QStringLiteral("Enter your username and your recovery code.")); return; }
    if (newPassword.size() < 8) { fail(QStringLiteral("Use a new password of at least 8 characters.")); return; }
    m_busy = true;
    setMessage(QStringLiteral("Checking your recovery code…"));
    request("POST", QStringLiteral("/rest/v1/rpc/reset_password_with_code"),
            QJsonDocument(QJsonObject{{"uname", u}, {"code", code}, {"new_password", newPassword}}),
            [this, u, newPassword](bool ok, const QJsonDocument &d, int st) {
        const QString r = ok ? d.object().value(QLatin1String("result")).toString() : QString();
        if (r == QLatin1String("ok")) {
            // in with the new password, and a new code straight away: the old one is used up
            passwordSignIn(u, newPassword, [this, newPassword]() { makeRecoveryCode(newPassword); });
            return;
        }
        if (r == QLatin1String("wrong")) fail(QStringLiteral("That username and recovery code don't match. Check the code (letters and numbers, no I, O, 0 or 1)."));
        else if (r == QLatin1String("weak")) fail(QStringLiteral("Use a new password of 8 to 72 characters."));
        else if (r == QLatin1String("too_many")) fail(QStringLiteral("Too many wrong codes for this username. Try again in an hour."));
        else if (r == QLatin1String("busy")) fail(QStringLiteral("Too many tries right now. Try again in a minute."));
        else if (!ok && (apiError(d, st).contains(QLatin1String("schema cache")) || st == 404))
            fail(QStringLiteral("Password resets aren't set up on the server yet."));
        else fail(ok ? QStringLiteral("Couldn't reset the password. Try again.") : friendly(apiError(d, st), false));
    }, false);
}

void Account::afterSignIn()
{
    m_playlists->useProfile(m_uid);
    request("GET", QStringLiteral("/rest/v1/profiles?select=*&id=eq.") + m_uid, {}, [this](bool ok, const QJsonDocument &d, int) {
        if (ok && !d.array().isEmpty()) {
            const QJsonObject o = d.array().first().toObject();
            m_username = o.value(QLatin1String("username")).toString(m_username);
            m_displayName = o.value(QLatin1String("display_name")).toString();
            m_bio = o.value(QLatin1String("bio")).toString();
            m_visibility = o.value(QLatin1String("visibility")).toString(QStringLiteral("private"));
            m_discoverable = o.value(QLatin1String("discoverable")).toBool();
            m_showPlaylists = o.value(QLatin1String("show_playlists")).toBool();
            m_listeningPublic = o.value(QLatin1String("listening_public")).toBool();
            m_showCounts = o.value(QLatin1String("show_counts")).toBool(true);
            m_topArtists = o.value(QLatin1String("top_artists")).toString(QStringLiteral("friends"));
            if (m_visibility != QLatin1String("public")) m_visibility = QStringLiteral("private");
            QSettings().setValue("account/username", m_username);
            m_avatarPath = o.value(QLatin1String("avatar_path")).toString();
            m_bannerPath = o.value(QLatin1String("banner_path")).toString();
            QSettings pst;
            pst.setValue("account/avatarPath", m_avatarPath);
            pst.setValue("account/bannerPath", m_bannerPath);
            loadImage(QStringLiteral("avatar"));
            loadImage(QStringLiteral("banner"));
        }
        m_busy = false;
        setMessage(QString());
        if (m_syncPlaylists) syncNow();
        checkRecovery();
    });
}

void Account::signOutLocal()
{
    ++m_session;                                                     // answers still on their way belong to the old one
    m_refreshingToken = false;
    const auto waiting = std::exchange(m_tokenWaiters, {});
    m_syncTimer.stop();
    m_leaveTimer.stop(); m_leaving = false; m_leaveUnsaved.clear();
    m_joinOffer.clear();
    m_editsSynced = -1;
    if (!m_uid.isEmpty()) QDir(cacheDir()).removeRecursively();      // forget the cached pictures
    QDir(QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/picked")).removeRecursively();
    m_avatarPath.clear(); m_bannerPath.clear(); m_avatarUrl.clear(); m_bannerUrl.clear(); m_uploading = false;
    m_access.clear(); m_refresh.clear(); m_uid.clear(); m_username.clear(); m_displayName.clear(); m_bio.clear();
    m_visibility = QStringLiteral("private"); m_discoverable = false; m_showPlaylists = false;
    m_listeningPublic = false; m_showCounts = true; m_topArtists = QStringLiteral("friends");
    m_recoveryCode.clear(); m_recoveryMade = QStringLiteral("?"); m_recoveryPending = false;
    m_busy = false; m_syncing = false; m_jobs.clear(); m_lastSync.clear();
    QSettings st;
    st.remove("account/refresh"); st.remove("account/uid"); st.remove("account/username"); st.remove("account/lastSync");
    st.remove("account/avatarPath"); st.remove("account/bannerPath");
    st.setValue("account/askJoin", false);
    m_playlists->useProfile(QString());
    for (const auto &w : waiting) w(false);
    setMessage(QString());
}

// Tells the server this sign-in is over, so a copy of its key stops working too. The device forgets the key either way.
void Account::endSession()
{
    // a new key is on its way: ensureToken ends that one when it arrives
    if (m_refresh.isEmpty()) return;
    if (m_refreshingToken) { ++m_ending; return; }
    revoke(QDateTime::currentSecsSinceEpoch() < m_expires - 30 ? m_access : QString(), m_refresh, 0);
}

void Account::revoke(const QString &access, const QString &refresh, int tries, bool renewed)
{
    // No connection? Try again a few times while the app is open.
    const auto later = [this, access, refresh, tries, renewed]() {
        static const int waits[] = {5, 30, 120, 600};
        if (tries < 4) QTimer::singleShot(waits[tries] * 1000, this, [this, access, refresh, tries, renewed]() { revoke(access, refresh, tries + 1, renewed); });
    };
    if (access.isEmpty()) {                     // signing out needs a current pass: swap the key for one first
        if (refresh.isEmpty() || renewed) return;
        ++m_ending;
        request("POST", QStringLiteral("/auth/v1/token?grant_type=refresh_token"), QJsonDocument(QJsonObject{{"refresh_token", refresh}}),
                [this, later](bool ok, const QJsonDocument &d, int st) {
            --m_ending;
            if (ok) revoke(d.object().value(QLatin1String("access_token")).toString(), QString(), 0, true);
            else if (st == 0) later();          // any other answer: the session is already over
        }, false);
        return;
    }
    // "local": this sign-in only. Your other devices stay signed in.
    ++m_ending;
    request("POST", QStringLiteral("/auth/v1/logout?scope=local"), {}, [this, refresh, later](bool ok, const QJsonDocument &, int st) {
        --m_ending;
        if (st == 0) later();
        else if (!ok && !refresh.isEmpty()) revoke(QString(), refresh, 0);      // the pass had run out
    }, false, {{"Authorization", "Bearer " + access.toUtf8()}});
}

void Account::signOut(bool forget)
{
    if (!signedIn() || m_leaving) return;
    if (!forget) { endSession(); signOutLocal(); return; }
    m_leaving = true;
    m_offline = false;
    m_leaveUnsaved.clear();
    m_leaveTicks = 0;
    for (const Shelf &s : std::as_const(m_shelves)) if (!s.unsaved().isEmpty()) s.save();
    m_leaveTimer.start();
    emit changed();
}

QStringList Account::unsavedHere() const
{
    QStringList left;
    for (const Shelf &s : m_shelves) left += s.unsaved();
    return left;
}

// Nothing is removed from the device until the account has it.
void Account::leaveTick()
{
    const QStringList left = unsavedHere();
    if (left.isEmpty()) { leaveNow(); return; }
    ++m_leaveTicks;
    if (m_leaveTicks % 10 == 0)
        for (const Shelf &s : std::as_const(m_shelves)) if (!s.unsaved().isEmpty()) s.save();
    if (m_leaveTicks < 50 && !(m_offline && m_leaveTicks > 4)) return;      // 20 seconds, or straight away with no connection
    m_leaveTimer.stop();
    m_leaving = false;
    m_leaveUnsaved = listed(left);
    emit changed();
}

void Account::forgetAnyway()
{
    if (signedIn() && !m_leaveUnsaved.isEmpty()) leaveNow();
}

void Account::stay()
{
    m_leaveTimer.stop();
    m_leaving = false;
    m_leaveUnsaved.clear();
    emit changed();
}

void Account::leaveNow()
{
    const QString uid = m_uid;
    endSession();
    signOutLocal();
    for (const Shelf &s : std::as_const(m_shelves)) s.forget(uid);
    emit forgotten();
    setMessage(QStringLiteral("You're signed out, and your data has been removed from this device."));
}

void Account::saveProfile(const QString &displayName, const QString &bio, const QString &visibility,
                          bool discoverable, bool showPlaylists, bool listeningPublic, bool showCounts, const QString &topArtists)
{
    if (!signedIn()) return;
    const QString tops = (topArtists == QLatin1String("everyone") || topArtists == QLatin1String("nobody")
                          || topArtists == QLatin1String("friends")) ? topArtists : m_topArtists;
    QJsonObject body{{"display_name", displayName.trimmed().left(40)}, {"bio", bio.trimmed().left(160)},
                     {"visibility", visibility}, {"discoverable", discoverable}, {"show_playlists", showPlaylists}};
    QJsonObject social = body;
    social.insert("listening_public", listeningPublic);
    social.insert("show_counts", showCounts);
    QJsonObject full = social;
    full.insert("top_artists", tops);
    setMessage(QStringLiteral("Saving…"));
    patchProfile({full, social, body}, 0);
}

// tries: 0 is everything; 1 is without top_artists (no supabase/top_artists.sql yet); 2 is also without the social
// settings (no supabase/social.sql yet). Each step down only happens when the database says it doesn't know a column.
void Account::patchProfile(const QList<QJsonObject> &tries, int i)
{
    request("PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + m_uid, QJsonDocument(tries.at(i)),
            [this, tries, i](bool ok, const QJsonDocument &d, int st) {
        if (ok) {
            const QJsonObject &o = tries.at(i);
            m_displayName = o.value("display_name").toString(); m_bio = o.value("bio").toString();
            m_visibility = o.value("visibility").toString(); m_discoverable = o.value("discoverable").toBool();
            m_showPlaylists = o.value("show_playlists").toBool();
            if (o.contains("listening_public")) { m_listeningPublic = o.value("listening_public").toBool(); m_showCounts = o.value("show_counts").toBool(); }
            if (o.contains("top_artists")) m_topArtists = o.value("top_artists").toString();
            setMessage(i == 0 ? QStringLiteral("Profile saved.")
                       : i == 1 ? (qWarning("Profile: run supabase/top_artists.sql on the server"), QStringLiteral("Saved, except who can see your top artists, which isn't available yet."))
                                : (qWarning("Profile: run supabase/social.sql on the server"), QStringLiteral("Saved, except “what I'm listening to”, “follower counts” and top artists, which aren't available yet.")));
            return;
        }
        const QString err = apiError(d, st);
        const bool unknownColumn = err.contains(QLatin1String("schema cache"), Qt::CaseInsensitive) || err.contains(QLatin1String("column"), Qt::CaseInsensitive);
        if (!unknownColumn || i + 1 >= tries.size()) { setMessage(err); return; }
        patchProfile(tries, i + 1);
    }, true, {{"Prefer", "return=minimal"}});
}

// ---------- playlist sync ----------
void Account::syncNow()
{
    if (!signedIn() || m_syncing) return;
    m_syncing = true;
    setMessage(QStringLiteral("Syncing…"));
    request("GET", QStringLiteral("/rest/v1/playlists?select=id,name,updated_at,shared,playlist_tracks(position,title,artist,album,duration_ms)&owner=eq.") + m_uid,
            {}, [this](bool ok, const QJsonDocument &d, int st) {
        if (!ok) { finishSync(false, apiError(d, st)); return; }
        reconcile(d.array());
    });
}

void Account::queue(const QByteArray &verb, const QString &path, const QJsonDocument &body, const Extra &extra)
{
    m_jobs.push_back([this, verb, path, body, extra](std::function<void(bool)> next) {
        request(verb, path, body, [next](bool ok, const QJsonDocument &, int) { next(ok); }, true, extra);
    });
}

void Account::queuePush(const QVariantMap &pl)
{
    const QString id = pl.value("id").toString();
    const QJsonObject row{{"id", id}, {"owner", m_uid}, {"name", pl.value("name").toString().left(60)},
                          {"updated_at", isoUtc(pl.value("updated").toLongLong())},
                          {"shared", pl.value("shared").toBool()}};
    queue("POST", QStringLiteral("/rest/v1/playlists?on_conflict=id"), QJsonDocument(QJsonArray{row}),
          {{"Prefer", "resolution=merge-duplicates,return=minimal"}});
    queue("DELETE", QStringLiteral("/rest/v1/playlist_tracks?playlist_id=eq.") + id, QJsonDocument());
    QJsonArray rows;
    int pos = 0;
    for (const QVariant &tv : pl.value("tracks").toList()) {
        const QVariantMap t = tv.toMap();
        rows.push_back(QJsonObject{{"playlist_id", id}, {"position", pos++}, {"title", t.value("title").toString().left(200)},
                                   {"artist", t.value("artist").toString().left(200)}, {"album", t.value("album").toString().left(200)},
                                   {"duration_ms", t.value("duration").toInt()}});
    }
    if (!rows.isEmpty()) queue("POST", QStringLiteral("/rest/v1/playlist_tracks"), QJsonDocument(rows), {{"Prefer", "return=minimal"}});
}

void Account::reconcile(const QJsonArray &remote)
{
    m_jobs.clear();
    m_editsSending = m_playlists->edits();
    QHash<QString, QJsonObject> rem;
    for (const QJsonValue &v : remote) { const QJsonObject o = v.toObject(); rem.insert(o.value(QLatin1String("id")).toString(), o); }

    for (const QString &id : m_playlists->takeDeleted())
        if (rem.contains(id)) { queue("DELETE", QStringLiteral("/rest/v1/playlists?id=eq.") + id, QJsonDocument()); rem.remove(id); }

    const auto pull = [this](const QJsonObject &o) {
        QVector<std::pair<int, QVariantMap>> tr;
        for (const QJsonValue &tv : o.value(QLatin1String("playlist_tracks")).toArray()) {
            const QJsonObject t = tv.toObject();
            tr.push_back({t.value(QLatin1String("position")).toInt(),
                          QVariantMap{{"title", t.value(QLatin1String("title")).toString()}, {"artist", t.value(QLatin1String("artist")).toString()},
                                      {"album", t.value(QLatin1String("album")).toString()}}});
        }
        std::sort(tr.begin(), tr.end(), [](const auto &a, const auto &b) { return a.first < b.first; });
        QVariantList list;
        for (const auto &p : tr) list.push_back(p.second);
        m_playlists->applyRemote(o.value(QLatin1String("id")).toString(), o.value(QLatin1String("name")).toString(),
                                 parseIso(o.value(QLatin1String("updated_at")).toString()), list,
                                 o.value(QLatin1String("shared")).toBool());
    };

    QSet<QString> localIds;
    for (const QVariant &v : m_playlists->snapshot()) {
        const QVariantMap m = v.toMap();
        const QString id = m.value("id").toString();
        localIds.insert(id);
        if (!rem.contains(id)) { queuePush(m); continue; }
        const qint64 remoteMs = parseIso(rem.value(id).value(QLatin1String("updated_at")).toString());
        const qint64 localMs = m.value("updated").toLongLong();
        if (localMs > remoteMs + 1500) queuePush(m);        // newest side wins
        else if (remoteMs > localMs + 1500) pull(rem.value(id));
    }
    for (auto it = rem.cbegin(); it != rem.cend(); ++it)
        if (!localIds.contains(it.key())) pull(it.value());
    runJobs();
}

void Account::runJobs()
{
    if (m_jobs.isEmpty()) { finishSync(true); return; }
    const Job job = m_jobs.takeFirst();
    job([this](bool ok) { if (ok) runJobs(); else finishSync(false, QStringLiteral("Sync stopped. Try again in a moment.")); });
}

void Account::finishSync(bool ok, const QString &err)
{
    m_syncing = false;
    m_jobs.clear();
    if (ok) {
        m_lastSync = QDateTime::currentDateTime().toString(QStringLiteral("d MMM, HH:mm"));
        QSettings().setValue("account/lastSync", m_lastSync);
        m_editsSynced = m_editsSending;
        if (m_playlists->edits() != m_editsSynced && m_syncPlaylists) m_syncTimer.start();      // changed meanwhile: go again
        setMessage(QStringLiteral("Synced."));
    } else {
        setMessage(err.isEmpty() ? QStringLiteral("Sync failed.") : err);
    }
}

void Account::exportData()
{
    if (!signedIn()) return;
    request("POST", QStringLiteral("/rest/v1/rpc/export_my_data"), QJsonDocument(QJsonObject{}),
            [this](bool ok, const QJsonDocument &d, int st) {
        if (!ok) { setMessage(apiError(d, st)); return; }
        // Play counts (supabase/top_artists.sql) are added here, so the export has them whatever export_my_data covers.
        request("GET", QStringLiteral("/rest/v1/play_counts?select=device,day,artist,plays&order=day.asc,artist.asc&user_id=eq.") + m_uid,
                {}, [this, d](bool ok2, const QJsonDocument &counts, int) {
            QJsonDocument out = d;
            if (ok2 && d.isObject()) {
                QJsonObject o = d.object();
                o.insert(QStringLiteral("play_counts"), counts.array());
                out = QJsonDocument(o);
            }
            const QString path = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation) + "/music-data-" + m_username + ".json";
            QFile f(path);
            if (f.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                f.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);       // it's everything in your account: only you may read it
                f.write(out.toJson(QJsonDocument::Indented));
                setMessage("Saved to " + path);
            }
            else setMessage(QStringLiteral("Couldn't save the file."));
        });
    });
}

void Account::deleteAccount()
{
    if (!signedIn() || m_uploading) return;
    m_uploading = true;                       // blocks other picture actions meanwhile
    setMessage(QStringLiteral("Deleting your account…"));
    // The database can't delete stored files itself, so the app removes the pictures first.
    purgeStorage({QStringLiteral("avatars"), QStringLiteral("banners"), QStringLiteral("artist-photos"), QStringLiteral("note-photos")}, [this](bool cleared) {
        if (!cleared) {
            m_uploading = false;
            setMessage(QStringLiteral("Couldn't remove your pictures, so nothing was deleted. Try again."));
            return;
        }
        request("POST", QStringLiteral("/rest/v1/rpc/delete_my_account"), QJsonDocument(QJsonObject{}),
                [this](bool ok, const QJsonDocument &d, int st) {
            m_uploading = false;
            if (!ok) { setMessage(apiError(d, st)); return; }
            const QString uid = m_uid;
            signOutLocal();                       // its sessions went with it
            for (const Shelf &s : std::as_const(m_shelves)) s.forget(uid);
            emit forgotten();
            setMessage(QStringLiteral("Your account was deleted."));
        });
    });
}

// ---------- profile picture and banner ----------
QString Account::cacheDir() const
{
    return QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/profile/") + m_uid;
}

QString Account::localFileUrl(const QString &source) const
{
    // Android's picture picker hands over a content:// address, and the iPhone's an assets-library:// one, not a file
    // path. Copy it into the cache first.
    if (source.trimmed().startsWith(QLatin1String("content:")) || source.trimmed().startsWith(QLatin1String("assets-library:"))) {
        QFile in(source.trimmed());
        if (!in.open(QIODevice::ReadOnly)) return {};
        if (in.size() > kMaxPickBytes) return {};
        const QByteArray bytes = in.readAll();
        const QByteArray head = bytes.left(8);
        const QString ext = head.startsWith("GIF8") ? QStringLiteral("gif")
                          : head.startsWith("\x89PNG") ? QStringLiteral("png")
                          : head.startsWith("RIFF") ? QStringLiteral("webp")
                          : QStringLiteral("jpg");
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/picked");
        QDir().mkpath(dir);
        for (const QString &old : QDir(dir).entryList(QDir::Files)) QFile::remove(dir + QLatin1Char('/') + old);   // keep only the newest
        const QString file = dir + QStringLiteral("/picked-") + QString::number(QDateTime::currentMSecsSinceEpoch()) + QLatin1Char('.') + ext;
        QFile out(file);
        if (!out.open(QIODevice::WriteOnly)) return {};
        out.write(bytes);
        out.close();
        return QUrl::fromLocalFile(file).toString();
    }
    const QString p = cleanPath(source);
    return (!p.isEmpty() && QFileInfo(p).isFile()) ? QUrl::fromLocalFile(p).toString() : QString();
}

void Account::putObject(const QString &bucket, const QString &path, const QByteArray &data, const QByteArray &mime, const Done &done, bool tellStale)
{
    const auto stale = [this, session = m_session, tellStale, done]() {
        if (session == m_session) return false;
        if (tellStale) done(false, QJsonDocument(), 401);
        return true;
    };
    ensureToken([this, bucket, path, data, mime, done, stale](bool ok) {
        if (stale()) return;
        if (!ok) { done(false, QJsonDocument(), 401); return; }
        QNetworkRequest rq{QUrl(QString::fromLatin1(kSupabaseUrl) + QStringLiteral("/storage/v1/object/") + bucket + QLatin1Char('/') + path)};
        rq.setRawHeader("apikey", kSupabaseKey);
        rq.setRawHeader("Authorization", "Bearer " + m_access.toUtf8());
        rq.setHeader(QNetworkRequest::ContentTypeHeader, mime);
        rq.setTransferTimeout(90000);
        QNetworkReply *r = m_net.post(rq, data);
        connect(r, &QNetworkReply::finished, this, [this, r, done, stale]() {
            r->deleteLater();
            if (stale()) return;
            const int status = r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            const QJsonDocument d = QJsonDocument::fromJson(r->readAll());
            done(status >= 200 && status < 300, d, status);
        });
    });
}

void Account::storeGet(const QString &bucket, const QString &name, const std::function<void(bool, const QByteArray &)> &done)
{
    const QString path = m_uid + QLatin1Char('/') + name;
    ensureToken([this, bucket, path, done, session = m_session](bool ok) {
        if (!ok || session != m_session) { done(false, {}); return; }
        QNetworkRequest rq{QUrl(QString::fromLatin1(kSupabaseUrl) + QStringLiteral("/storage/v1/object/authenticated/") + bucket + QLatin1Char('/') + path)};
        rq.setRawHeader("apikey", kSupabaseKey);
        rq.setRawHeader("Authorization", "Bearer " + m_access.toUtf8());
        rq.setTransferTimeout(60000);
        QNetworkReply *r = m_net.get(rq);
        connect(r, &QNetworkReply::finished, this, [this, r, done, session]() {
            r->deleteLater();
            const int status = r->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
            const bool mine = session == m_session;          // signed out meanwhile: it isn't kept here
            done(mine && status >= 200 && status < 300, mine ? r->readAll() : QByteArray());
        });
    });
}

void Account::removeObject(const QString &bucket, const QString &path)
{
    request("DELETE", QStringLiteral("/storage/v1/object/") + bucket + QLatin1Char('/') + path, QJsonDocument(),
            [](bool, const QJsonDocument &, int) {});         // best effort: a leftover file is harmless
}

// Deletes every file in <bucket>/<my id>/ for each bucket in turn.
void Account::purgeStorage(QStringList buckets, const std::function<void(bool)> &done)
{
    if (buckets.isEmpty()) { done(true); return; }
    const QString b = buckets.first();
    request("POST", QStringLiteral("/storage/v1/object/list/") + b,
            QJsonDocument(QJsonObject{{"prefix", m_uid}, {"limit", 100}, {"offset", 0}}),
            [this, b, buckets, done](bool ok, const QJsonDocument &d, int st) mutable {
        if (!ok && st != 404) { done(false); return; }       // a missing bucket just means nothing to remove
        QJsonArray names;
        if (ok) for (const QJsonValue &v : d.array()) {
            const QString n = v.toObject().value(QLatin1String("name")).toString();
            if (!n.isEmpty()) names.push_back(m_uid + QLatin1Char('/') + n);
        }
        if (names.isEmpty()) { buckets.removeFirst(); purgeStorage(buckets, done); return; }
        const bool more = names.size() >= 100;
        request("DELETE", QStringLiteral("/storage/v1/object/") + b, QJsonDocument(QJsonObject{{"prefixes", names}}),
                [this, buckets, more, done](bool delOk, const QJsonDocument &, int) mutable {
            if (!delOk) { done(false); return; }
            if (!more) buckets.removeFirst();
            purgeStorage(buckets, done);
        });
    });
}

void Account::finishImage(const QString &kind, bool ok, const QString &text)
{
    m_uploading = false;
    setMessage(text);
    emit imageDone(kind, ok, text);
}

// Shows the cached copy of the picture, downloading it once if needed.
void Account::loadImage(const QString &kind)
{
    const bool avatar = kind == QLatin1String("avatar");
    QString &url = avatar ? m_avatarUrl : m_bannerUrl;
    const QString path = avatar ? m_avatarPath : m_bannerPath;
    url.clear();
    if (path.isEmpty() || m_uid.isEmpty()) { emit changed(); return; }

    const QString name = QFileInfo(path).fileName();
    const QString file = cacheDir() + QLatin1Char('/') + name;
    if (QFile::exists(file)) {
        for (const QString &old : QDir(cacheDir()).entryList({kind + QStringLiteral("-*")}, QDir::Files))
            if (old != name) QFile::remove(cacheDir() + QLatin1Char('/') + old);       // forget older pictures
        url = QUrl::fromLocalFile(file).toString();
        emit changed();
        return;
    }
    emit changed();
    if (m_fetching.contains(file)) return;
    m_fetching.insert(file);
    QNetworkRequest rq{QUrl(QString::fromLatin1(kSupabaseUrl) + QStringLiteral("/storage/v1/object/public/")
                            + (avatar ? QStringLiteral("avatars/") : QStringLiteral("banners/")) + path)};
    rq.setTransferTimeout(30000);
    QNetworkReply *r = m_net.get(rq);
    connect(r, &QNetworkReply::finished, this, [this, r, kind, file, path]() {
        r->deleteLater();
        m_fetching.remove(file);
        const QString &current = kind == QLatin1String("avatar") ? m_avatarPath : m_bannerPath;
        if (r->error() != QNetworkReply::NoError || current != path || m_uid.isEmpty()) return;
        const QByteArray bytes = r->readAll();
        if (!pictures::safe(bytes)) return;
        QDir().mkpath(cacheDir());
        QFile out(file);
        if (out.open(QIODevice::WriteOnly | QIODevice::Truncate)) { out.write(bytes); out.close(); }
        if (QFile::exists(file)) loadImage(kind);
    });
}

void Account::uploadImage(const QString &kind, const QString &source)
{
    const bool avatar = kind == QLatin1String("avatar");
    if (!signedIn() || m_uploading || (!avatar && kind != QLatin1String("banner"))) return;

    QByteArray data, mime;
    QString ext, err;
    if (!preparePicture(avatar, cleanPath(source), data, mime, ext, err)) { emit imageDone(kind, false, err); return; }

    const QString bucket = avatar ? QStringLiteral("avatars") : QStringLiteral("banners");
    const QString column = avatar ? QStringLiteral("avatar_path") : QStringLiteral("banner_path");
    const QString oldPath = avatar ? m_avatarPath : m_bannerPath;
    // A new name every time, so nothing old is ever served from a cache.
    const QString path = m_uid + QLatin1Char('/') + kind + QLatin1Char('-') + QString::number(QDateTime::currentMSecsSinceEpoch())
                         + QLatin1Char('.') + ext;

    m_uploading = true;
    setMessage(QStringLiteral("Uploading…"));
    putObject(bucket, path, data, mime, [this, kind, avatar, bucket, column, oldPath, path, data](bool ok, const QJsonDocument &d, int st) {
        if (!ok) { finishImage(kind, false, apiError(d, st)); return; }
        if (!signedIn()) { m_uploading = false; return; }
        request("PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + m_uid, QJsonDocument(QJsonObject{{column, path}}),
                [this, kind, avatar, bucket, oldPath, path, data](bool ok2, const QJsonDocument &d2, int st2) {
            if (!ok2) { removeObject(bucket, path); finishImage(kind, false, apiError(d2, st2)); return; }
            if (!signedIn()) { m_uploading = false; return; }
            (avatar ? m_avatarPath : m_bannerPath) = path;
            QSettings().setValue(avatar ? "account/avatarPath" : "account/bannerPath", path);
            // Keep the copy we just made, so it never has to be downloaded again.
            QDir().mkpath(cacheDir());
            QFile out(cacheDir() + QLatin1Char('/') + QFileInfo(path).fileName());
            if (out.open(QIODevice::WriteOnly | QIODevice::Truncate)) { out.write(data); out.close(); }
            loadImage(kind);
            if (!oldPath.isEmpty()) removeObject(bucket, oldPath);
            finishImage(kind, true, avatar ? QStringLiteral("Profile picture updated.") : QStringLiteral("Banner updated."));
        }, true, {{"Prefer", "return=minimal"}});
    });
}

void Account::removeImage(const QString &kind)
{
    const bool avatar = kind == QLatin1String("avatar");
    if (!signedIn() || m_uploading || (!avatar && kind != QLatin1String("banner"))) return;
    const QString oldPath = avatar ? m_avatarPath : m_bannerPath;
    if (oldPath.isEmpty()) { emit imageDone(kind, true, QString()); return; }

    const QString bucket = avatar ? QStringLiteral("avatars") : QStringLiteral("banners");
    const QString column = avatar ? QStringLiteral("avatar_path") : QStringLiteral("banner_path");
    m_uploading = true;
    setMessage(QStringLiteral("Removing…"));
    request("PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + m_uid, QJsonDocument(QJsonObject{{column, QJsonValue(QJsonValue::Null)}}),
            [this, kind, avatar, bucket, oldPath](bool ok, const QJsonDocument &d, int st) {
        if (!ok) { finishImage(kind, false, apiError(d, st)); return; }
        if (!signedIn()) { m_uploading = false; return; }
        (avatar ? m_avatarPath : m_bannerPath).clear();
        QSettings().remove(avatar ? "account/avatarPath" : "account/bannerPath");
        QFile::remove(cacheDir() + QLatin1Char('/') + QFileInfo(oldPath).fileName());
        loadImage(kind);
        removeObject(bucket, oldPath);
        finishImage(kind, true, avatar ? QStringLiteral("Profile picture removed.") : QStringLiteral("Banner removed."));
    }, true, {{"Prefer", "return=minimal"}});
}
