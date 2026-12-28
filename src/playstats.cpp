#include "playstats.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <QTimeZone>
#include <QUrl>
#include <QUuid>
#include <algorithm>

#include "account.h"
#include "library.h"
#include "player.h"

namespace {
QString enc(const QString &s) { return QString::fromLatin1(QUrl::toPercentEncoding(s)); }
QDate utcDay(qint64 secs) { return QDateTime::fromSecsSinceEpoch(secs, QTimeZone::UTC).date(); }
QString dayText(const QDate &d) { return d.toString(Qt::ISODate); }
const QList<QPair<QByteArray, QByteArray>> kUpsert{{"Prefer", "resolution=merge-duplicates,return=minimal"}};
const QList<QPair<QByteArray, QByteArray>> kMinimal{{"Prefer", "return=minimal"}};
}

PlayStats::PlayStats(Player *player, Library *library, Account *account, QObject *parent)
    : QObject(parent), m_player(player), m_lib(library), m_acc(account)
{
    m_uid = account->signedIn() ? account->uid() : QString();
    claimOldFile();
    load();
    loadDevice();
    m_syncOn = QSettings().value(QStringLiteral("stats/sync"), true).toBool();
    connect(m_player, &Player::trackChanged, this, &PlayStats::onTrack);
    connect(m_player, &Player::positionChanged, this, &PlayStats::onPosition);

    m_timer.setSingleShot(true);
    connect(&m_timer, &QTimer::timeout, this, &PlayStats::sync);
    m_every.setInterval(10 * 60 * 1000);
    connect(&m_every, &QTimer::timeout, this, &PlayStats::sync);
    m_every.start();
    connect(m_acc, &Account::changed, this, &PlayStats::onAccount);
    schedule(4000);
    m_acc->addShelf({[this]() { return waiting(); }, [this]() { join(); }, [this]() { return unsaved(); },
                     [this]() { sync(); }, [this](const QString &uid) { forget(uid); }});
}

// ---------------------------------------------------------------- counting on this device

QString PlayStats::dataDir() const
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dir);
    return dir;
}

QString PlayStats::filePath(const QString &uid) const
{
    return dataDir() + (uid.isEmpty() ? QStringLiteral("/plays.log") : QStringLiteral("/plays-%1.log").arg(uid));
}

QString PlayStats::devicePath(const QString &uid) const
{
    return dataDir() + (uid.isEmpty() ? QStringLiteral("/plays.device") : QStringLiteral("/plays-%1.device").arg(uid));
}

// Before each account had its own file there was one, and it went to whichever account was signed in. The first start
// signed in after that change (an account without a device id of its own yet) hands it to that account, id and all, so
// the account goes on counting this device where it left off.
void PlayStats::claimOldFile()
{
    if (m_uid.isEmpty() || QFile::exists(devicePath(m_uid)) || !QFile::exists(devicePath(QString()))) return;
    QFile::rename(filePath(QString()), filePath(m_uid));
    QFile::rename(devicePath(QString()), devicePath(m_uid));
}

void PlayStats::load() { m_plays = read(filePath(m_uid)); }

QVector<PlayStats::Play> PlayStats::read(const QString &file)
{
    QVector<Play> out;
    QFile f(file);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return out;
    while (!f.atEnd()) {
        const QString line = QString::fromUtf8(f.readLine()).trimmed();
        const int tab = int(line.indexOf(QLatin1Char('\t')));
        if (tab <= 0) continue;
        bool ok = false;
        const qint64 t = line.left(tab).toLongLong(&ok);
        const QString artist = line.mid(tab + 1).trimmed();
        if (ok && !artist.isEmpty()) out.push_back({t, artist});
    }
    return out;
}

void PlayStats::rewrite()
{
    QSaveFile f(filePath(m_uid));
    if (!f.open(QIODevice::WriteOnly | QIODevice::Text)) return;
    for (const Play &p : m_plays) f.write(QByteArray::number(p.when) + '\t' + p.artist.toUtf8() + '\n');
    f.commit();
}

// The device's id lives next to the plays it goes with, so the two always travel together: a backup restored on a new
// phone brings both, and that phone carries on as the same device instead of counting the old plays a second time.
void PlayStats::loadDevice()
{
    const QString path = devicePath(m_uid);
    QFile f(path);
    if (f.open(QIODevice::ReadOnly)) {
        const QString id = QString::fromLatin1(f.readAll()).trimmed();
        static const QRegularExpression hex(QStringLiteral("^[0-9a-f]{32}$"));
        if (hex.match(id).hasMatch()) { m_device = id; return; }
    }
    m_device = QUuid::createUuid().toString(QUuid::Id128);
    QSaveFile out(path);
    if (out.open(QIODevice::WriteOnly)) { out.write(m_device.toLatin1()); out.commit(); }
}

void PlayStats::reset(const QString &path)
{
    m_path = path;
    m_lastPos = -1;
    m_listened = 0;
    m_counted = false;
}

void PlayStats::onTrack()
{
    // The player also announces a change when a streamed song's cover arrives: only a different song starts a new count.
    if (m_player->path() != m_path) reset(m_player->path());
}

void PlayStats::onPosition()
{
    if (!m_player->hasTrack()) return;
    if (m_player->path() != m_path) reset(m_player->path());
    const double pos = m_player->position();
    if (m_lastPos > 5 && pos < 1.0) reset(m_path);      // the same song started again from the top
    if (m_counted) { m_lastPos = pos; return; }
    // Only normal progress adds to the time listened. A seek (forwards or back) or a pause adds nothing.
    if (m_lastPos >= 0 && pos > m_lastPos && pos - m_lastPos < 2.5 && m_player->playing())
        m_listened += pos - m_lastPos;
    m_lastPos = pos;
    const double dur = m_player->duration();
    const double need = dur > 0 ? std::min(30.0, std::max(4.0, dur * 0.5)) : 30.0;
    if (m_listened >= need) record();
}

void PlayStats::record()
{
    m_counted = true;
    QStringList artists;
    Track t;
    if (m_lib->find(m_path, t)) artists = m_lib->artistsOf(t);
    if (artists.isEmpty() && !m_player->artist().trimmed().isEmpty()) artists << m_player->artist().trimmed();
    if (artists.isEmpty()) return;

    const qint64 now = QDateTime::currentSecsSinceEpoch();
    QFile f(filePath(m_uid));
    const bool open = f.open(QIODevice::Append | QIODevice::Text);
    for (QString a : artists) {
        a.replace(QLatin1Char('\t'), QLatin1Char(' ')).replace(QLatin1Char('\n'), QLatin1Char(' '));
        a = a.trimmed().left(200);
        if (a.isEmpty()) continue;
        m_plays.push_back({now, a});
        if (open) f.write(QByteArray::number(now) + '\t' + a.toUtf8() + '\n');
    }
    ++m_rev;
    emit changed();
    schedule(30 * 1000);      // a few songs' worth of plays go up together
}

int PlayStats::total() const
{
    int n = int(m_plays.size());
    for (const Remote &r : m_remote) n += r.plays;
    return n;
}

QVariantList PlayStats::topArtists(int days, int limit) const
{
    struct Row { QString name; int n = 0; };
    QHash<QString, Row> by;
    const qint64 since = days > 0 ? QDateTime::currentSecsSinceEpoch() - qint64(days) * 86400 : 0;
    for (const Play &p : m_plays) {
        if (p.when < since) continue;
        Row &r = by[p.artist.toLower()];
        if (r.n++ == 0) r.name = p.artist;
    }
    // the other devices' plays, counted by day
    const QDate first = days > 0 ? QDateTime::currentDateTimeUtc().date().addDays(-(days - 1)) : QDate();
    for (const Remote &rm : m_remote) {
        if (days > 0 && (rm.day == rollupDay() || rm.day < first)) continue;
        Row &r = by[rm.artist.toLower()];
        if (r.n == 0) r.name = rm.artist;
        r.n += rm.plays;
    }
    QList<Row> rows = by.values();
    std::sort(rows.begin(), rows.end(), [](const Row &a, const Row &b) {
        return a.n != b.n ? a.n > b.n : a.name.compare(b.name, Qt::CaseInsensitive) < 0;
    });
    QVariantList out;
    for (const Row &r : rows) {
        if (out.size() >= limit) break;
        out.push_back(QVariantMap{{"name", r.name}, {"plays", r.n}});
    }
    return out;
}

// ---------------------------------------------------------------- the account's copy

QDate PlayStats::windowStart() { return QDateTime::currentDateTimeUtc().date().addDays(-27); }

QHash<QString, PlayStats::Count> PlayStats::wanted() const
{
    QHash<QString, Count> rows;
    const QDate start = windowStart();
    for (const Play &p : m_plays) {
        QDate d = utcDay(p.when);
        if (d < start) d = rollupDay();
        Count &c = rows[dayText(d) + QLatin1Char('\t') + p.artist.toLower()];
        if (c.plays++ == 0) c.artist = p.artist;
    }
    return rows;
}

void PlayStats::onAccount()
{
    const QString uid = m_acc->signedIn() ? m_acc->uid() : QString();
    if (uid == m_uid) return;
    m_timer.stop();
    m_uid = uid;
    load();                  // this account's own plays (each play was written down as it was counted)
    loadDevice();
    m_sent.clear();
    m_remote.clear();
    m_fresh = true;
    m_missing = false;
    m_busy = m_again = false;          // replies for the old account are ignored (they check m_uid)
    ++m_rev;
    emit changed();
    if (!m_uid.isEmpty()) schedule(4000);
}

// ---------------------------------------------------------------- whose plays they are

QStringList PlayStats::waiting() const
{
    const auto n = m_uid.isEmpty() ? 0 : read(filePath(QString())).size();
    if (n == 0) return {};
    return {n == 1 ? QStringLiteral("1 song play") : QStringLiteral("%1 song plays").arg(n)};
}

void PlayStats::join()
{
    if (m_uid.isEmpty()) return;
    const QVector<Play> theirs = read(filePath(QString()));
    if (!theirs.isEmpty()) {
        m_plays += theirs;
        std::stable_sort(m_plays.begin(), m_plays.end(), [](const Play &a, const Play &b) { return a.when < b.when; });
        rewrite();
    }
    QFile::remove(filePath(QString()));
    QFile::remove(devicePath(QString()));
    if (theirs.isEmpty()) return;
    ++m_rev;
    emit changed();
    schedule(1000);
}

QStringList PlayStats::unsaved() const
{
    if (m_uid.isEmpty() || m_plays.isEmpty()) return {};
    if (!m_syncOn) return {QStringLiteral("your play history (syncing it is switched off)")};
    if (!m_fresh) {
        const QHash<QString, Count> now = wanted();
        const bool same = now.size() == m_sent.size() && std::all_of(now.keyBegin(), now.keyEnd(), [&](const QString &k) {
            return m_sent.contains(k) && m_sent.value(k).plays == now.value(k).plays;
        });
        if (same) return {};
    }
    return {QStringLiteral("your play history")};
}

void PlayStats::forget(const QString &uid)
{
    if (uid.isEmpty() || uid == m_uid) return;
    QFile::remove(filePath(uid));
    QFile::remove(devicePath(uid));
    QSettings().remove(QStringLiteral("stats/clearSeen/") + uid);
}

void PlayStats::schedule(int ms)
{
    if (m_uid.isEmpty() || !m_syncOn || m_missing) return;
    if (!m_timer.isActive() || m_timer.remainingTime() > ms) m_timer.start(ms);
}

void PlayStats::setSyncOn(bool on)
{
    if (on == m_syncOn) return;
    m_syncOn = on;
    QSettings().setValue(QStringLiteral("stats/sync"), on);
    m_sent.clear();
    m_remote.clear();
    m_fresh = true;
    ++m_rev;
    emit changed();
    if (on) { schedule(500); return; }
    // Off: this device's plays come off the account (the other devices keep theirs) and only this device's count.
    if (!m_uid.isEmpty() && !m_missing)
        m_acc->call("DELETE", QStringLiteral("/rest/v1/play_counts?user_id=eq.%1&device=eq.%2").arg(enc(m_uid), m_device),
                    QJsonDocument(), [](bool, const QJsonDocument &, int) {}, kMinimal);
}

void PlayStats::sync()
{
    if (m_uid.isEmpty() || !m_syncOn || m_missing) return;
    if (m_busy) { m_again = true; return; }
    m_busy = true;
    checkCleared();
}

// Did another device clear the history since this one last looked? Then forget the plays from before that.
void PlayStats::checkCleared()
{
    const QString uid = m_uid;
    m_acc->call("GET", QStringLiteral("/rest/v1/profiles?select=plays_cleared_at&id=eq.") + enc(uid), QJsonDocument(),
                [this, uid](bool ok, const QJsonDocument &d, int status) {
        if (uid != m_uid) return;
        if (!ok) { done(false, status, d.toJson()); return; }
        const QJsonArray rows = d.array();
        const QString at = rows.isEmpty() ? QString() : rows.first().toObject().value(QLatin1String("plays_cleared_at")).toString();
        const QDateTime when = QDateTime::fromString(at, Qt::ISODateWithMs);
        if (when.isValid()) {
            const QString seenKey = QStringLiteral("stats/clearSeen/") + uid;
            const qint64 cleared = when.toSecsSinceEpoch();
            if (cleared > QSettings().value(seenKey, 0).toLongLong()) {
                QSettings().setValue(seenKey, cleared);
                const auto before = m_plays.size();
                m_plays.erase(std::remove_if(m_plays.begin(), m_plays.end(), [cleared](const Play &p) { return p.when < cleared; }),
                              m_plays.end());
                if (m_plays.size() != before) { rewrite(); ++m_rev; emit changed(); }
                m_sent.clear();
                m_fresh = true;
            }
        }
        push();
    });
}

void PlayStats::push()
{
    const QString uid = m_uid;
    m_sending = wanted();
    QList<QString> keys;
    for (auto it = m_sending.cbegin(); it != m_sending.cend(); ++it) {
        const auto was = m_sent.constFind(it.key());
        if (m_fresh || was == m_sent.cend() || was->plays != it->plays || was->artist != it->artist) keys << it.key();
    }
    // Rows to take away: days that are now older than four weeks (their plays moved to the all-time row), and the odd
    // row whose artist is now spelled differently.
    QStringList deletes;
    const QString mine = QStringLiteral("/rest/v1/play_counts?user_id=eq.%1&device=eq.%2").arg(enc(uid), m_device);
    bool aged = false;
    for (auto it = m_sent.cbegin(); it != m_sent.cend(); ++it) {
        const auto now = m_sending.constFind(it.key());
        if (now != m_sending.cend() && now->artist == it->artist) continue;
        const QString day = it.key().section(QLatin1Char('\t'), 0, 0);
        if (now == m_sending.cend() && day != dayText(rollupDay()) && QDate::fromString(day, Qt::ISODate) < windowStart()) aged = true;
        else deletes << mine + QStringLiteral("&day=eq.%1&artist=eq.%2").arg(day, enc(it->artist));
    }
    if (m_fresh) deletes = QStringList{mine};      // not sure what the account holds for this device: start it again
    else if (aged) deletes.prepend(mine + QStringLiteral("&day=lt.%1&day=gt.%2").arg(dayText(windowStart()), dayText(rollupDay())));

    runDeletes(deletes, keys, 0);
}

void PlayStats::runDeletes(const QStringList &deletes, const QList<QString> &keys, int i)
{
    const QString uid = m_uid;
    if (i >= deletes.size()) { pushRows(keys, 0); return; }
    m_acc->call("DELETE", deletes.at(i), QJsonDocument(), [this, uid, deletes, keys, i](bool ok, const QJsonDocument &d, int status) {
        if (uid != m_uid) return;
        if (!ok) { done(false, status, d.toJson()); return; }
        runDeletes(deletes, keys, i + 1);
    }, kMinimal);
}

void PlayStats::pushRows(const QList<QString> &keys, int from)
{
    const QString uid = m_uid;
    if (from >= keys.size()) {
        m_sent = m_sending;
        m_fresh = false;
        m_pulling.clear();
        pull(0);
        return;
    }
    QJsonArray chunk;
    for (int i = from; i < keys.size() && i < from + 500; ++i) {
        const Count &c = m_sending.value(keys.at(i));
        chunk.append(QJsonObject{{"user_id", uid}, {"device", m_device}, {"day", keys.at(i).section(QLatin1Char('\t'), 0, 0)},
                                 {"artist", c.artist}, {"plays", c.plays}});
    }
    m_acc->call("POST", QStringLiteral("/rest/v1/play_counts?on_conflict=user_id,device,day,artist"), QJsonDocument(chunk),
                [this, uid, keys, from](bool ok, const QJsonDocument &d, int status) {
        if (uid != m_uid) return;
        if (!ok) { done(false, status, d.toJson()); return; }
        pushRows(keys, from + 500);
    }, kUpsert);
}

void PlayStats::pull(int offset)
{
    const QString uid = m_uid;
    const QString path = QStringLiteral("/rest/v1/play_counts?select=day,artist,plays&user_id=eq.%1&device=neq.%2"
                                        "&order=day.asc,artist.asc&limit=1000&offset=%3").arg(enc(uid), m_device).arg(offset);
    m_acc->call("GET", path, QJsonDocument(), [this, uid, offset](bool ok, const QJsonDocument &d, int status) {
        if (uid != m_uid) return;
        if (!ok) { done(false, status, d.toJson()); return; }
        const QJsonArray rows = d.array();
        for (const QJsonValue &v : rows) {
            const QJsonObject o = v.toObject();
            const QDate day = QDate::fromString(o.value(QLatin1String("day")).toString(), Qt::ISODate);
            const QString artist = o.value(QLatin1String("artist")).toString();
            const int plays = o.value(QLatin1String("plays")).toInt();
            if (day.isValid() && !artist.isEmpty() && plays > 0) m_pulling.push_back({day, artist, plays});
        }
        if (rows.size() == 1000 && offset < 100000) { pull(offset + 1000); return; }
        m_remote = m_pulling;
        m_pulling.clear();
        ++m_rev;
        emit changed();
        done(true, 200);
    });
}

void PlayStats::done(bool ok, int status, const QByteArray &body)
{
    Q_UNUSED(status)
    m_busy = false;
    if (!ok) {
        // 42P01 / PGRST205: no play_counts table; 42703 / PGRST204: no plays_cleared_at column. Both mean
        // supabase/top_artists.sql hasn't been run, so stay on this device until the app starts again.
        const QString code = QJsonDocument::fromJson(body).object().value(QLatin1String("code")).toString();
        if (code == QLatin1String("42P01") || code == QLatin1String("PGRST205") || code == QLatin1String("42703")
            || code == QLatin1String("PGRST204")) {
            m_missing = true;
            m_again = false;
            ++m_rev;
            emit changed();
            return;
        }
        m_fresh = true;      // something may have gone up and something not: send everything next time
    }
    if (m_again) { m_again = false; schedule(1000); }
}

void PlayStats::clear()
{
    m_plays.clear();
    QFile::remove(filePath(m_uid));
    m_remote.clear();
    m_sent.clear();
    m_fresh = true;
    ++m_rev;
    emit changed();
    if (m_uid.isEmpty() || !m_syncOn || m_missing) return;
    // Every device's rows go, and the account notes when, so the other devices forget their older plays too.
    const QString uid = m_uid;
    const QDateTime now = QDateTime::currentDateTimeUtc();
    QSettings().setValue(QStringLiteral("stats/clearSeen/") + uid, now.toSecsSinceEpoch());
    m_acc->call("DELETE", QStringLiteral("/rest/v1/play_counts?user_id=eq.") + enc(uid), QJsonDocument(),
                [this, uid, now](bool, const QJsonDocument &, int) {
        m_acc->call("PATCH", QStringLiteral("/rest/v1/profiles?id=eq.") + enc(uid),
                    QJsonDocument(QJsonObject{{"plays_cleared_at", now.toString(Qt::ISODateWithMs)}}),
                    [](bool, const QJsonDocument &, int) {}, kMinimal);
    }, kMinimal);
}
