#include "notes.h"

#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QImage>
#include <QImageReader>
#include <QJsonDocument>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUrl>
#include <QUuid>
#include <algorithm>

#include "account.h"
#include "pictures.h"

namespace {
const char *const kBucket = "note-photos";

QString dataDir()
{
    const QString demo = qEnvironmentVariable("STREAMLINE_NOTES_DIR");          // CI pictures
    const QString d = !demo.isEmpty() ? demo : QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(d);
    return d;
}
qint64 now() { return QDateTime::currentMSecsSinceEpoch(); }

QString whenLabel(qint64 ms)
{
    const QDateTime t = QDateTime::fromMSecsSinceEpoch(ms);
    const qint64 days = t.date().daysTo(QDate::currentDate());
    if (days == 0) return t.time().toString(QStringLiteral("HH:mm"));
    if (days == 1) return QStringLiteral("Yesterday");
    if (days < 7) return t.date().toString(QStringLiteral("dddd"));
    return t.date().toString(t.date().year() == QDate::currentDate().year() ? QStringLiteral("d MMM") : QStringLiteral("d MMM yyyy"));
}

// A note as it was saved or came from the account, keeping only photos with a name the app gives them: each name
// becomes part of a file's path here, and "../" in one would lead out of the photos' folder.
QJsonObject cleaned(QJsonObject n)
{
    const QJsonArray all = n.value(QLatin1String("photos")).toArray();
    QJsonArray good;
    for (const QJsonValue &v : all)
        if (pictures::notePhotoName(v.toString())) good.append(v);
    n.insert(QStringLiteral("photos"), good);
    return n;
}

bool blank(const QJsonObject &n)              // nothing written and no photos
{
    return n.value(QLatin1String("title")).toString().trimmed().isEmpty()
        && n.value(QLatin1String("body")).toString().trimmed().isEmpty()
        && n.value(QLatin1String("photos")).toArray().isEmpty();
}
} // namespace

Notes::Notes(QObject *parent) : QObject(parent)
{
    load();
    m_pushTimer.setSingleShot(true);
    m_pushTimer.setInterval(3000);           // typing is one upload, not one per letter
    connect(&m_pushTimer, &QTimer::timeout, this, &Notes::push);
}

void Notes::setAccount(Account *account)
{
    m_account = account;
    m_uid = owner();
    connect(account, &Account::changed, this, [this]() {
        const QString uid = owner();
        if (uid != m_uid) {                       // the last person's notes hide, this one's show
            m_uid = uid;
            ++m_run;
            m_pulling = false;
            m_syncedUid.clear();
            m_syncNote.clear();
            m_pushTimer.stop();
            ++m_revision;
            emit changed();
        }
        if (!uid.isEmpty() && uid != m_syncedUid) pull();
    });
    if (account->signedIn()) pull();
    const auto say = [](qsizetype n) -> QStringList {
        if (n == 0) return {};
        return {n == 1 ? QStringLiteral("1 note") : QStringLiteral("%1 notes").arg(n)};
    };
    account->addShelf({[this, say]() { return say(waiting()); }, [this]() { join(); }, [this, say]() { return say(unsaved().size()); },
        [this]() {
            m_dirty += unsaved();                  // a note whose photo didn't go up goes again with it
            if (m_syncedUid == owner()) push(); else pull();
        },
        [this](const QString &uid) { forget(uid); }});
}

QString Notes::owner() const
{
    return m_account && m_account->signedIn() ? m_account->uid() : QString();
}

int Notes::count() const
{
    const QString o = owner();
    return int(std::count_if(m_notes.begin(), m_notes.end(), [&o](const QJsonObject &n) {
        return !n.value(QLatin1String("deleted")).toBool() && n.value(QLatin1String("owner")).toString() == o;
    }));
}

QJsonObject *Notes::find(const QString &id)
{
    for (QJsonObject &n : m_notes)
        if (n.value(QLatin1String("id")).toString() == id) return &n;
    return nullptr;
}

const QJsonObject *Notes::mine(const QString &id) const
{
    const QString o = owner();
    for (const QJsonObject &n : m_notes)
        if (n.value(QLatin1String("id")).toString() == id) return n.value(QLatin1String("owner")).toString() == o ? &n : nullptr;
    return nullptr;
}

// ---------- whose notes they are ----------

int Notes::waiting() const
{
    if (owner().isEmpty()) return 0;
    return int(std::count_if(m_notes.begin(), m_notes.end(), [](const QJsonObject &n) {
        return n.value(QLatin1String("owner")).toString().isEmpty() && !n.value(QLatin1String("deleted")).toBool() && !blank(n);
    }));
}

void Notes::join()
{
    const QString uid = owner();
    if (uid.isEmpty()) return;
    bool any = false;
    for (QJsonObject &n : m_notes) {
        if (!n.value(QLatin1String("owner")).toString().isEmpty() || n.value(QLatin1String("deleted")).toBool()) continue;
        n.insert(QStringLiteral("owner"), uid);
        m_dirty.insert(n.value(QLatin1String("id")).toString());
        any = true;
    }
    if (!any) return;
    ++m_revision;
    save();
    emit changed();
    push();                                       // or, if the account's own notes are still on their way, when they've come
}

QSet<QString> Notes::unsaved() const
{
    const QString uid = owner();
    QSet<QString> out;
    if (uid.isEmpty()) return out;
    for (const QJsonObject &n : m_notes) {
        if (n.value(QLatin1String("owner")).toString() != uid) continue;
        const QString id = n.value(QLatin1String("id")).toString();
        const bool gone = n.value(QLatin1String("deleted")).toBool();
        bool left = m_dirty.contains(id) && (gone || !blank(n));
        if (!gone)
            for (const QJsonValue &p : n.value(QLatin1String("photos")).toArray())
                left = left || (!m_uploaded.contains(p.toString()) && QFile::exists(photoFile(p.toString())));
        if (left) out.insert(id);
    }
    return out;
}

void Notes::forget(const QString &uid)
{
    if (uid.isEmpty() || uid == owner()) return;
    QSet<QString> photos;
    m_notes.removeIf([&](const QJsonObject &n) {
        if (n.value(QLatin1String("owner")).toString() != uid) return false;
        m_dirty.remove(n.value(QLatin1String("id")).toString());
        for (const QJsonValue &p : n.value(QLatin1String("photos")).toArray()) photos.insert(p.toString());
        return true;
    });
    for (const QJsonObject &n : std::as_const(m_notes))
        for (const QJsonValue &p : n.value(QLatin1String("photos")).toArray()) photos.remove(p.toString());
    for (const QString &p : std::as_const(photos)) {
        const QString f = photoFile(p);
        if (!f.isEmpty()) QFile::remove(f);
        m_uploaded.remove(p);
    }
    ++m_revision;
    save();
    emit changed();
}

QString Notes::photoDir() const
{
    const QString d = dataDir() + QStringLiteral("/note-photos");
    QDir().mkpath(d);
    return d;
}

QString Notes::photoFile(const QString &name) const
{
    return pictures::notePhotoName(name) ? photoDir() + QLatin1Char('/') + name : QString();
}

QString Notes::photoUrl(const QString &name) const
{
    const QString f = photoFile(name);
    return !f.isEmpty() && QFile::exists(f) ? QUrl::fromLocalFile(f).toString() : QString();
}

QVariantList Notes::list(const QString &query) const
{
    const QString o = owner(), q = query.trimmed();
    QList<const QJsonObject *> shown;
    for (const QJsonObject &n : m_notes) {
        if (n.value(QLatin1String("deleted")).toBool() || n.value(QLatin1String("owner")).toString() != o) continue;
        if (!q.isEmpty() && !n.value(QLatin1String("title")).toString().contains(q, Qt::CaseInsensitive)
            && !n.value(QLatin1String("body")).toString().contains(q, Qt::CaseInsensitive)
            && !n.value(QLatin1String("subject")).toString().contains(q, Qt::CaseInsensitive)) continue;
        shown.append(&n);
    }
    std::sort(shown.begin(), shown.end(), [](const QJsonObject *a, const QJsonObject *b) {
        return a->value(QLatin1String("updated")).toDouble() > b->value(QLatin1String("updated")).toDouble();
    });
    QVariantList out;
    for (const QJsonObject *n : shown) {
        const QString body = n->value(QLatin1String("body")).toString();
        QString title = n->value(QLatin1String("title")).toString().trimmed();
        const QJsonArray photos = n->value(QLatin1String("photos")).toArray();
        if (title.isEmpty()) title = body.section(QLatin1Char('\n'), 0, 0).trimmed().left(60);
        if (title.isEmpty()) title = photos.isEmpty() ? QStringLiteral("New note") : QStringLiteral("Photo note");
        QString preview = body.simplified();
        if (preview.startsWith(title)) preview = preview.mid(title.size()).trimmed();
        out.append(QVariantMap{
            {QStringLiteral("id"), n->value(QLatin1String("id")).toString()}, {QStringLiteral("title"), title},
            {QStringLiteral("preview"), preview.left(120)}, {QStringLiteral("subject"), n->value(QLatin1String("subject")).toString()},
            {QStringLiteral("when"), whenLabel(qint64(n->value(QLatin1String("updated")).toDouble()))},
            {QStringLiteral("photos"), photos.size()},
            {QStringLiteral("firstPhoto"), photos.isEmpty() ? QString() : photoUrl(photos.first().toString())}});
    }
    return out;
}

QVariantMap Notes::get(const QString &id) const
{
    const QJsonObject *n = mine(id);
    if (!n || n->value(QLatin1String("deleted")).toBool()) return {};
    QVariantList photos;
    for (const QJsonValue &v : n->value(QLatin1String("photos")).toArray())
        photos.append(QVariantMap{{QStringLiteral("name"), v.toString()}, {QStringLiteral("url"), photoUrl(v.toString())}});
    return QVariantMap{{QStringLiteral("id"), id}, {QStringLiteral("title"), n->value(QLatin1String("title")).toString()},
                       {QStringLiteral("body"), n->value(QLatin1String("body")).toString()},
                       {QStringLiteral("subject"), n->value(QLatin1String("subject")).toString()},
                       {QStringLiteral("when"), whenLabel(qint64(n->value(QLatin1String("updated")).toDouble()))},
                       {QStringLiteral("photos"), photos}};
}

QString Notes::create(const QString &subject)
{
    const QString id = QUuid::createUuid().toString(QUuid::WithoutBraces);
    QJsonObject n{{QStringLiteral("id"), id}, {QStringLiteral("owner"), owner()}, {QStringLiteral("title"), QString()},
                  {QStringLiteral("body"), QString()}, {QStringLiteral("subject"), subject}, {QStringLiteral("photos"), QJsonArray()},
                  {QStringLiteral("created"), double(now())}, {QStringLiteral("updated"), double(now())},
                  {QStringLiteral("deleted"), false}};
    m_notes.append(n);
    // not saved to the account until something's written in it
    ++m_revision;
    save();
    emit changed();
    return id;
}

bool Notes::isEmpty(const QString &id) const
{
    const QJsonObject *n = mine(id);
    return !n || blank(*n);
}

void Notes::touch(QJsonObject &n)
{
    n.insert(QStringLiteral("updated"), double(now()));
    m_dirty.insert(n.value(QLatin1String("id")).toString());
    ++m_revision;
    save();
    emit changed();
    if (!m_syncedUid.isEmpty()) m_pushTimer.start();
}

void Notes::update(const QString &id, const QString &title, const QString &body)
{
    QJsonObject *n = mine(id);
    if (!n || (n->value(QLatin1String("title")).toString() == title && n->value(QLatin1String("body")).toString() == body)) return;
    n->insert(QStringLiteral("title"), title);
    n->insert(QStringLiteral("body"), body);
    touch(*n);
}

void Notes::setSubject(const QString &id, const QString &subject)
{
    QJsonObject *n = mine(id);
    if (!n || n->value(QLatin1String("subject")).toString() == subject) return;
    n->insert(QStringLiteral("subject"), subject);
    touch(*n);
}

void Notes::remove(const QString &id)
{
    QJsonObject *n = mine(id);
    if (!n) return;
    for (const QJsonValue &v : n->value(QLatin1String("photos")).toArray()) {
        const QString f = photoFile(v.toString());
        if (f.isEmpty()) continue;
        QFile::remove(f);
        if (m_account && !m_syncedUid.isEmpty()) m_account->storeRemove(QString::fromLatin1(kBucket), v.toString());
    }
    // kept as a marker (no words, no photos) so other devices learn it's gone
    n->insert(QStringLiteral("deleted"), true);
    n->insert(QStringLiteral("title"), QString());
    n->insert(QStringLiteral("body"), QString());
    n->insert(QStringLiteral("photos"), QJsonArray());
    touch(*n);
}

QString Notes::cameraFile() const
{
    return photoDir() + QStringLiteral("/camera.jpg");
}

bool Notes::addPhoto(const QString &id, const QString &file)
{
    QJsonObject *n = mine(id);
    if (!n) return false;
    QString path = file;
    if (path.startsWith(QLatin1String("file:"))) path = QUrl(path).toLocalFile();
    QImageReader reader(path);
    reader.setAutoTransform(true);                    // photos taken sideways come out the right way up
    const QSize size = reader.size();
    if (size.isValid() && std::max(size.width(), size.height()) > 1600)
        reader.setScaledSize(size.scaled(1600, 1600, Qt::KeepAspectRatio));
    const QImage img = reader.read();
    if (img.isNull()) return false;
    const QString name = n->value(QLatin1String("id")).toString().left(8) + QLatin1Char('-')
                         + QString::number(now(), 36) + QStringLiteral(".jpg");
    const QString out = photoFile(name);
    if (out.isEmpty() || !img.save(out, "JPEG", 82)) return false;
    if (path == cameraFile()) QFile::remove(path);
    QJsonArray photos = n->value(QLatin1String("photos")).toArray();
    photos.append(name);
    n->insert(QStringLiteral("photos"), photos);
    touch(*n);
    if (m_account && !m_syncedUid.isEmpty()) {
        QFile f(out);
        if (f.open(QIODevice::ReadOnly))
            m_account->storePut(QString::fromLatin1(kBucket), name, f.readAll(), "image/jpeg",
                                [this, name](bool ok, const QJsonDocument &, int) { if (ok) m_uploaded.insert(name); });
    }
    return true;
}

void Notes::removePhoto(const QString &id, const QString &name)
{
    QJsonObject *n = mine(id);
    if (!n) return;
    QJsonArray photos = n->value(QLatin1String("photos")).toArray(), kept;
    for (const QJsonValue &v : photos)
        if (v.toString() != name) kept.append(v);
    if (kept.size() == photos.size()) return;
    n->insert(QStringLiteral("photos"), kept);
    const QString f = photoFile(name);
    if (!f.isEmpty()) {
        QFile::remove(f);
        if (m_account && !m_syncedUid.isEmpty()) m_account->storeRemove(QString::fromLatin1(kBucket), name);
    }
    touch(*n);
}

// ---------- on this device ----------

void Notes::load()
{
    QFile f(dataDir() + QStringLiteral("/notes.json"));
    if (!f.open(QIODevice::ReadOnly)) return;
    const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    for (const QJsonValue &v : o.value(QLatin1String("notes")).toArray()) m_notes.append(cleaned(v.toObject()));
    for (const QJsonValue &v : o.value(QLatin1String("dirty")).toArray()) m_dirty.insert(v.toString());
    for (const QJsonValue &v : o.value(QLatin1String("uploaded")).toArray()) m_uploaded.insert(v.toString());
}

void Notes::save()
{
    QJsonArray notes, dirty, uploaded;
    for (const QJsonObject &n : m_notes) {
        if (n.value(QLatin1String("deleted")).toBool() && !m_dirty.contains(n.value(QLatin1String("id")).toString())
            && n.value(QLatin1String("owner")).toString().isEmpty()) continue;          // a guest's deleted note: nothing to tell
        notes.append(n);
    }
    for (const QString &d : m_dirty) dirty.append(d);
    for (const QString &u : m_uploaded) uploaded.append(u);
    QSaveFile f(dataDir() + QStringLiteral("/notes.json"));
    if (f.open(QIODevice::WriteOnly)) {
        f.write(QJsonDocument(QJsonObject{{QStringLiteral("notes"), notes}, {QStringLiteral("dirty"), dirty},
                                          {QStringLiteral("uploaded"), uploaded}}).toJson(QJsonDocument::Compact));
        f.commit();
    }
}

// ---------- your account (supabase/notes.sql) ----------

void Notes::syncNow()
{
    if (m_account && m_account->signedIn()) pull();
}

void Notes::pull()
{
    if (!m_account || m_pulling) return;
    m_pulling = true;
    const QString uid = m_account->uid();
    m_account->call("GET", QStringLiteral("/rest/v1/notes?select=id,title,body,subject,photos,created,updated,deleted&user_id=eq.") + uid,
                    QJsonDocument(), [this, uid, run = m_run](bool ok, const QJsonDocument &d, int status) {
        if (run != m_run) return;                 // signed out or switched meanwhile
        m_pulling = false;
        if (!ok) {
            if (status == 404 || status == 400) qWarning("Notes: run supabase/notes.sql on the server");
            m_syncNote = status == 404 || status == 400 ? QStringLiteral("Your notes can't be saved to your account yet. They're safe on this device.")
                                                        : QStringLiteral("Couldn't reach your account. Your notes are safe on this device.");
            emit changed();
            return;
        }
        for (const QJsonValue &v : d.array()) {
            QJsonObject r = cleaned(v.toObject());
            const QString id = r.value(QLatin1String("id")).toString();
            r.insert(QStringLiteral("owner"), uid);
            QJsonObject *here = find(id);
            if (!here) { m_notes.append(r); fetchPhotos(r); continue; }
            if (r.value(QLatin1String("updated")).toDouble() > here->value(QLatin1String("updated")).toDouble()) {
                *here = r;                              // the newer copy wins
                m_dirty.remove(id);
                fetchPhotos(r);
            }
            for (const QJsonValue &p : r.value(QLatin1String("photos")).toArray()) m_uploaded.insert(p.toString());
        }
        m_syncedUid = uid;
        m_syncNote.clear();
        ++m_revision;
        save();
        emit changed();
        push();
    });
}

void Notes::fetchPhotos(const QJsonObject &n)
{
    for (const QJsonValue &v : n.value(QLatin1String("photos")).toArray()) {
        const QString name = v.toString();
        const QString file = photoFile(name);
        if (file.isEmpty() || QFile::exists(file) || m_fetching.contains(name)) continue;
        m_fetching.insert(name);
        m_account->storeGet(QString::fromLatin1(kBucket), name, [this, name, file](bool ok, const QByteArray &data) {
            m_fetching.remove(name);
            if (!ok || pictures::kind(data) != "jpeg" || !pictures::safe(data)) return;      // only ever a photo
            QFile out(file);
            if (out.open(QIODevice::WriteOnly)) { out.write(data); out.close(); }
            m_uploaded.insert(name);
            ++m_revision;
            emit changed();
        });
    }
}

void Notes::push()
{
    if (!m_account || !m_account->signedIn() || m_syncedUid != m_account->uid() || m_dirty.isEmpty()) return;
    QJsonArray rows;
    QHash<QString, double> ids;                   // what's being sent, and when each was last changed
    for (const QString &id : std::as_const(m_dirty)) {
        const QJsonObject *n = mine(id);
        if (!n || n->value(QLatin1String("owner")).toString() != m_syncedUid) continue;
        if (!n->value(QLatin1String("deleted")).toBool() && isEmpty(id)) continue;     // an empty new note stays here
        rows.append(QJsonObject{{QStringLiteral("id"), id}, {QStringLiteral("user_id"), m_syncedUid},
                                {QStringLiteral("title"), n->value(QLatin1String("title"))}, {QStringLiteral("body"), n->value(QLatin1String("body"))},
                                {QStringLiteral("subject"), n->value(QLatin1String("subject"))}, {QStringLiteral("photos"), n->value(QLatin1String("photos"))},
                                {QStringLiteral("created"), n->value(QLatin1String("created"))}, {QStringLiteral("updated"), n->value(QLatin1String("updated"))},
                                {QStringLiteral("deleted"), n->value(QLatin1String("deleted"))}});
        ids.insert(id, n->value(QLatin1String("updated")).toDouble());
        // photos taken while signed out, or whose upload failed
        for (const QJsonValue &p : n->value(QLatin1String("photos")).toArray()) {
            const QString name = p.toString();
            const QString file = photoFile(name);
            if (file.isEmpty() || m_uploaded.contains(name)) continue;
            QFile f(file);
            if (!f.open(QIODevice::ReadOnly)) continue;
            m_account->storePut(QString::fromLatin1(kBucket), name, f.readAll(), "image/jpeg",
                                [this, name](bool ok, const QJsonDocument &, int st) { if (ok || st == 409) m_uploaded.insert(name); });
        }
    }
    if (rows.isEmpty()) return;
    m_account->call("POST", QStringLiteral("/rest/v1/notes?on_conflict=id"), QJsonDocument(rows),
                    [this, ids, run = m_run](bool ok, const QJsonDocument &, int status) {
        if (run != m_run) return;
        if (ok) {
            for (auto it = ids.begin(); it != ids.end(); ++it) {
                const QJsonObject *n = find(it.key());                      // changed again while it was on its way? it goes once more
                if (!n || n->value(QLatin1String("updated")).toDouble() == it.value()) m_dirty.remove(it.key());
            }
            if (!m_dirty.isEmpty()) m_pushTimer.start();
            if (!m_syncNote.isEmpty()) { m_syncNote.clear(); emit changed(); }
            save();
            return;
        }
        if (status == 404 || status == 400) qWarning("Notes: run supabase/notes.sql on the server");
        m_syncNote = status == 404 || status == 400 ? QStringLiteral("Your notes can't be saved to your account yet. They're safe on this device.")
                                                    : QStringLiteral("Couldn't save your notes to your account just now. They'll try again.");
        emit changed();
    }, {{"Prefer", "resolution=merge-duplicates,return=minimal"}});
}
