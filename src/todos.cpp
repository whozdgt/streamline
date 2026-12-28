#include "todos.h"

#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QLocale>
#include <QMap>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTimeZone>
#include <QUrl>
#include <QUuid>
#include <algorithm>
#include <iterator>

#include "account.h"

namespace {
struct Colour { const char *key, *name, *hex; };
const Colour kColours[] = {
    {"amber", "Amber", "#E5AE3F"}, {"teal", "Teal", "#3FC4D1"}, {"coral", "Coral", "#F0806A"}, {"violet", "Violet", "#9D8CFF"},
    {"green", "Green", "#5CC98A"}, {"blue", "Blue", "#4C9BFF"}, {"pink", "Pink", "#F27DB5"}, {"grey", "Grey", "#9AA0AE"}};

int colourIndex(const QString &key)
{
    for (int i = 0; i < int(std::size(kColours)); ++i)
        if (key == QLatin1String(kColours[i].key)) return i;
    return int(std::size(kColours)) - 1;         // anything unknown is drawn grey
}

qint64 now() { return QDateTime::currentMSecsSinceEpoch(); }
QString today() { return QDate::currentDate().toString(Qt::ISODate); }
QString str(const QJsonObject &o, const char *k) { return o.value(QLatin1String(k)).toString(); }
qint64 num(const QJsonObject &o, const char *k) { return qint64(o.value(QLatin1String(k)).toDouble()); }
bool isDone(const QJsonObject &o) { return str(o, "status") == QLatin1String("done"); }
// Priority set by hand is kept as "priority" (0 = none on purpose). Without it, the due date decides:
// overdue, today or tomorrow -> high (a flame), within three days -> medium (steam), within a week -> low (gas).
int autoPriorityFor(const QString &due)
{
    const QDate d = QDate::fromString(due, Qt::ISODate);
    if (!d.isValid()) return 0;
    const qint64 days = QDate::currentDate().daysTo(d);
    return days <= 1 ? 3 : days <= 3 ? 2 : days <= 7 ? 1 : 0;
}
bool priorityByHand(const QJsonObject &o) { return o.contains(QLatin1String("priority")); }
int priorityOf(const QJsonObject &o)
{
    if (priorityByHand(o)) return qBound(0, int(o.value(QLatin1String("priority")).toDouble()), 3);
    return isDone(o) ? 0 : autoPriorityFor(o.value(QLatin1String("due")).toString());
}
QString cleanList(const QString &l) { return l.simplified().left(40); }
bool validRepeat(const QString &r)
{
    return r.isEmpty() || r == QLatin1String("daily") || r == QLatin1String("weekdays") || r == QLatin1String("weekly")
        || r == QLatin1String("monthly");
}
// how far along it is: the share of steps ticked when it has steps, otherwise what was set by hand
int progressOf(const QJsonObject &o)
{
    const QJsonArray steps = o.value(QLatin1String("steps")).toArray();
    if (!steps.isEmpty()) {
        int d = 0;
        for (const QJsonValue &v : steps) if (v.toObject().value(QLatin1String("done")).toBool()) ++d;
        return int(qRound(100.0 * d / steps.size()));
    }
    return qBound(0, int(o.value(QLatin1String("progress")).toDouble()), 100);
}

// The server's timestamps look like 2026-11-12T22:08:01.123456+00:00. Milliseconds since 1970, or 0 if unreadable.
qint64 parseStamp(const QString &s)
{
    static const QRegularExpression re(QStringLiteral(
        "^(\\d{4})-(\\d\\d)-(\\d\\d)[T ](\\d\\d):(\\d\\d):(\\d\\d)(?:\\.(\\d+))?\\s*(Z|z|[+-]\\d\\d(?::?\\d\\d)?)?$"));
    const QRegularExpressionMatch m = re.match(s.trimmed());
    if (!m.hasMatch()) return 0;
    const QDate d(m.captured(1).toInt(), m.captured(2).toInt(), m.captured(3).toInt());
    const QTime t(m.captured(4).toInt(), m.captured(5).toInt(), m.captured(6).toInt());
    if (!d.isValid() || !t.isValid()) return 0;
    qint64 ms = QDateTime(d, t, QTimeZone::UTC).toMSecsSinceEpoch();
    const QString frac = (m.captured(7) + QStringLiteral("000")).left(3);
    ms += frac.toInt();
    const QString tz = m.captured(8);
    if (tz.size() >= 3 && (tz[0] == QLatin1Char('+') || tz[0] == QLatin1Char('-'))) {
        const QString digits = QString(tz).remove(QLatin1Char(':'));          // +HH or +HHMM
        const qint64 off = (digits.mid(1, 2).toInt() * 60 + digits.mid(3, 2).toInt()) * 60000LL;
        ms += tz[0] == QLatin1Char('+') ? -off : off;
    }
    return ms;
}
} // namespace

Todos::Todos(Account *account, QObject *parent) : QObject(parent), m_account(account)
{
    claimOldFile();
    m_uid = account->signedIn() ? account->uid() : QString();
    load();
    m_timer.setSingleShot(true);
    connect(&m_timer, &QTimer::timeout, this, &Todos::sync);
    m_every.setInterval(5 * 60 * 1000);          // picks up what was changed on another device
    connect(&m_every, &QTimer::timeout, this, [this]() { if (!m_uid.isEmpty()) sync(); });
    m_every.start();
    connect(m_account, &Account::changed, this, &Todos::accountChanged);
    scheduleSync(3000);
    m_account->addShelf({[this]() { return waiting(); }, [this]() { join(); },
        [this]() -> QStringList {
            const auto n = m_dirty.size();
            if (n == 0) return {};
            return {n == 1 ? QStringLiteral("1 to-do") : QStringLiteral("%1 to-dos").arg(n)};
        },
        [this]() { sync(); }, [this](const QString &uid) { forget(uid); }});
}

QString Todos::filePath(const QString &uid) const
{
    const QString demo = qEnvironmentVariable("STREAMLINE_TODOS_FILE");      // CI pictures: a made-up list
    if (!demo.isEmpty() && uid.isEmpty()) return demo;
    const QString d = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(d);
    return d + (uid.isEmpty() ? QStringLiteral("/todos.json") : QStringLiteral("/todos-%1.json").arg(uid));
}

// Before each account had its own file there was one, marked with the account it was last synced with.
void Todos::claimOldFile()
{
    QFile f(filePath(QString()));
    if (!f.open(QIODevice::ReadOnly)) return;
    const QString uid = QJsonDocument::fromJson(f.readAll()).object().value(QLatin1String("uid")).toString();
    f.close();
    static const QRegularExpression id(QStringLiteral("^[0-9a-fA-F-]{36}$"));
    if (!id.match(uid).hasMatch()) return;
    QFile::remove(filePath(uid));
    f.rename(filePath(uid));
}

void Todos::load()
{
    m_todos.clear(); m_gone.clear(); m_dirty.clear(); m_cursor.clear();
    m_lastColor = QStringLiteral("amber");
    QFile f(filePath(m_uid));
    if (!f.open(QIODevice::ReadOnly)) return;
    const QJsonObject root = QJsonDocument::fromJson(f.readAll()).object();
    for (const QJsonValue &v : root.value(QLatin1String("todos")).toArray()) {
        const QJsonObject o = v.toObject();
        if (!str(o, "id").isEmpty() && o.value(QLatin1String("title")).isString()) m_todos.push_back(o);
    }
    const QJsonObject gone = root.value(QLatin1String("gone")).toObject();
    for (auto it = gone.begin(); it != gone.end(); ++it) m_gone.insert(it.key(), qint64(it.value().toDouble()));
    for (const QJsonValue &v : root.value(QLatin1String("dirty")).toArray()) m_dirty.insert(v.toString());
    m_cursor = root.value(QLatin1String("cursor")).toString();
    const QString lc = root.value(QLatin1String("lastColor")).toString();
    if (!lc.isEmpty()) m_lastColor = lc;
}

void Todos::save() const
{
    QJsonArray todos;
    for (const QJsonObject &o : m_todos) todos.append(o);
    QJsonObject gone;
    for (auto it = m_gone.begin(); it != m_gone.end(); ++it) gone.insert(it.key(), QJsonValue(it.value()));
    QJsonArray dirty;
    for (const QString &id : m_dirty) dirty.append(id);
    QJsonObject root;
    root.insert(QLatin1String("todos"), todos);
    root.insert(QLatin1String("gone"), gone);
    root.insert(QLatin1String("dirty"), dirty);
    root.insert(QLatin1String("cursor"), m_cursor);
    root.insert(QLatin1String("lastColor"), m_lastColor);
    QSaveFile f(filePath(m_uid));                     // a temporary file first, so a crash can't leave half a file
    if (!f.open(QIODevice::WriteOnly)) return;
    f.write(QJsonDocument(root).toJson(QJsonDocument::Compact));
    f.commit();
}

int Todos::indexOf(const QString &id) const
{
    for (int i = 0; i < m_todos.size(); ++i)
        if (str(m_todos[i], "id") == id) return i;
    return -1;
}

void Todos::stamp(QJsonObject &o)
{
    o.insert(QLatin1String("updated"), QJsonValue(now()));
    if (m_uid.isEmpty()) return;
    const QString id = str(o, "id");
    m_dirty.insert(id);
    m_gone.remove(id);
}

void Todos::changed()
{
    save();
    ++m_rev;
    emit revisionChanged();
    if (!m_uid.isEmpty() && !m_dirty.isEmpty()) scheduleSync(2500);
}

// ---------------------------------------------------------------- reading

QString Todos::dayFromToday(int days) const { return QDate::currentDate().addDays(days).toString(Qt::ISODate); }

bool Todos::validDate(const QString &ymd) const
{
    static const QRegularExpression re(QStringLiteral("^\\d{4}-\\d\\d-\\d\\d$"));
    return re.match(ymd).hasMatch() && QDate::fromString(ymd, Qt::ISODate).isValid();
}

QString Todos::dueLabel(const QString &ymd) const
{
    const QDate d = QDate::fromString(ymd, Qt::ISODate);
    if (!d.isValid()) return {};
    const QDate t = QDate::currentDate();
    if (d == t) return QStringLiteral("Today");
    if (d == t.addDays(1)) return QStringLiteral("Tomorrow");
    if (d == t.addDays(-1)) return QStringLiteral("Yesterday");
    return QLocale().toString(d, d.year() == t.year() ? QStringLiteral("ddd d MMM") : QStringLiteral("d MMM yyyy"));
}

QVariantMap Todos::view(const QJsonObject &o) const
{
    const QString due = str(o, "due"), status = str(o, "status"), notes = str(o, "notes"), repeat = str(o, "repeat");
    const bool done = status == QLatin1String("done");
    const QString flat = notes.simplified();
    QVariantMap m;
    m.insert(QStringLiteral("id"), str(o, "id"));
    m.insert(QStringLiteral("title"), str(o, "title"));
    m.insert(QStringLiteral("notes"), notes);
    m.insert(QStringLiteral("snippet"), flat.size() > 80 ? flat.left(80) + QChar(0x2026) : flat);
    m.insert(QStringLiteral("due"), due);
    m.insert(QStringLiteral("dueLabel"), dueLabel(due));
    m.insert(QStringLiteral("overdue"), !done && !due.isEmpty() && due < today());
    m.insert(QStringLiteral("color"), QString::fromLatin1(kColours[colourIndex(str(o, "color"))].key));
    m.insert(QStringLiteral("hex"), QString::fromLatin1(kColours[colourIndex(str(o, "color"))].hex));
    m.insert(QStringLiteral("flag"), o.value(QLatin1String("flag")).toBool());
    m.insert(QStringLiteral("doing"), status == QLatin1String("doing"));
    m.insert(QStringLiteral("done"), done);
    m.insert(QStringLiteral("list"), str(o, "list"));
    m.insert(QStringLiteral("priority"), priorityOf(o));
    m.insert(QStringLiteral("priorityAuto"), !priorityByHand(o));
    m.insert(QStringLiteral("progress"), progressOf(o));
    m.insert(QStringLiteral("ownProgress"), qBound(0, int(o.value(QLatin1String("progress")).toDouble()), 100));
    QVariantList steps;
    int stepsDone = 0;
    for (const QJsonValue &v : o.value(QLatin1String("steps")).toArray()) {
        const QJsonObject st = v.toObject();
        QVariantMap x;
        x.insert(QStringLiteral("id"), str(st, "id"));
        x.insert(QStringLiteral("title"), str(st, "title"));
        x.insert(QStringLiteral("done"), st.value(QLatin1String("done")).toBool());
        if (st.value(QLatin1String("done")).toBool()) ++stepsDone;
        steps.append(x);
    }
    m.insert(QStringLiteral("steps"), steps);
    m.insert(QStringLiteral("stepsDone"), stepsDone);
    m.insert(QStringLiteral("repeat"), validRepeat(repeat) ? repeat : QString());
    static const QHash<QString, QString> names = {
        {QStringLiteral("daily"), QStringLiteral("Every day")}, {QStringLiteral("weekdays"), QStringLiteral("Every weekday")},
        {QStringLiteral("weekly"), QStringLiteral("Every week")}, {QStringLiteral("monthly"), QStringLiteral("Every month")}};
    m.insert(QStringLiteral("repeatLabel"), names.value(repeat));
    return m;
}

bool Todos::matches(const QJsonObject &o, const QString &filter, const QString &query, const QString &color, const QString &list) const
{
    if (!color.isEmpty() && QString::fromLatin1(kColours[colourIndex(str(o, "color"))].key) != color) return false;
    if (!list.isEmpty() && QString::compare(str(o, "list"), list, Qt::CaseInsensitive) != 0) return false;
    const QString q = query.trimmed().toLower();
    if (!q.isEmpty()) {
        QString hay = str(o, "title") + QLatin1Char(' ') + str(o, "notes") + QLatin1Char(' ') + str(o, "list");
        for (const QJsonValue &v : o.value(QLatin1String("steps")).toArray()) hay += QLatin1Char(' ') + str(v.toObject(), "title");
        if (!hay.toLower().contains(q)) return false;
    }
    const QString due = str(o, "due");
    if (filter == QLatin1String("today")) return due == today();
    if (filter == QLatin1String("doing")) return str(o, "status") == QLatin1String("doing");
    if (filter == QLatin1String("overdue")) return !due.isEmpty() && due < today();
    if (filter == QLatin1String("flagged")) return o.value(QLatin1String("flag")).toBool();
    return true;
}

QVariantList Todos::open(const QString &filter, const QString &sort, const QString &query, const QString &color, const QString &listName) const
{
    QVector<QJsonObject> list;
    for (const QJsonObject &o : m_todos)
        if (!isDone(o) && matches(o, filter, query, color, listName)) list.push_back(o);
    const auto byDue = [](const QJsonObject &a, const QJsonObject &b) {
        const QString x = str(a, "due"), y = str(b, "due");
        return (x.isEmpty() ? QStringLiteral("9") : x) < (y.isEmpty() ? QStringLiteral("9") : y);      // no date goes last
    };
    if (sort == QLatin1String("due")) {
        std::stable_sort(list.begin(), list.end(), byDue);
    } else if (sort == QLatin1String("priority")) {
        std::stable_sort(list.begin(), list.end(), byDue);                                              // then soonest first
        std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) { return priorityOf(a) > priorityOf(b); });
    } else if (sort == QLatin1String("flag")) {
        std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) {
            return a.value(QLatin1String("flag")).toBool() && !b.value(QLatin1String("flag")).toBool();
        });
    } else if (sort == QLatin1String("color")) {
        std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) {
            return colourIndex(str(a, "color")) < colourIndex(str(b, "color"));
        });
    } else if (sort == QLatin1String("az")) {
        std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) {
            return QString::compare(str(a, "title"), str(b, "title"), Qt::CaseInsensitive) < 0;
        });
    } else {
        std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) {
            return num(a, "created") > num(b, "created");                                                   // newest first
        });
    }
    QVariantList out;
    for (const QJsonObject &o : list) out.append(view(o));
    return out;
}

QVariantList Todos::done(const QString &filter, const QString &query, const QString &color, const QString &listName) const
{
    // "In progress" and "Overdue" can't hold finished to-dos, so there the Done list shows them all
    const QString f = filter == QLatin1String("doing") || filter == QLatin1String("overdue") ? QStringLiteral("all") : filter;
    QVector<QJsonObject> list;
    for (const QJsonObject &o : m_todos)
        if (isDone(o) && matches(o, f, query, color, listName)) list.push_back(o);
    std::stable_sort(list.begin(), list.end(), [](const QJsonObject &a, const QJsonObject &b) { return num(a, "doneAt") > num(b, "doneAt"); });
    QVariantList out;
    for (const QJsonObject &o : list) out.append(view(o));
    return out;
}

QVariantMap Todos::item(const QString &id) const
{
    const int i = indexOf(id);
    return i < 0 ? QVariantMap() : view(m_todos[i]);
}

int Todos::attention() const
{
    const QString t = today();
    int n = 0;
    for (const QJsonObject &o : m_todos) {
        const QString due = str(o, "due");
        if (!isDone(o) && !due.isEmpty() && due <= t) ++n;
    }
    return n;
}

QVariantList Todos::colors() const
{
    QVariantList out;
    for (const Colour &c : kColours) {
        QVariantMap m;
        m.insert(QStringLiteral("key"), QString::fromLatin1(c.key));
        m.insert(QStringLiteral("name"), QString::fromLatin1(c.name));
        m.insert(QStringLiteral("hex"), QString::fromLatin1(c.hex));
        out.append(m);
    }
    return out;
}

QVariantList Todos::lists() const
{
    QMap<QString, QPair<QString, int>> seen;          // lower-case name -> (name as written, open count)
    for (const QJsonObject &o : m_todos) {
        const QString l = str(o, "list");
        if (l.isEmpty()) continue;
        auto &e = seen[l.toLower()];
        if (e.first.isEmpty()) e.first = l;
        if (!isDone(o)) ++e.second;
    }
    QVariantList out;
    for (const auto &e : seen) {
        QVariantMap m;
        m.insert(QStringLiteral("name"), e.first);
        m.insert(QStringLiteral("open"), e.second);
        out.append(m);
    }
    return out;
}

QVector<QJsonObject> Todos::upcoming(int undated) const
{
    QVector<QJsonObject> dated, rest;
    for (const QJsonObject &o : m_todos) {
        if (isDone(o)) continue;
        (str(o, "due").isEmpty() ? rest : dated).push_back(o);
    }
    std::stable_sort(dated.begin(), dated.end(), [](const QJsonObject &a, const QJsonObject &b) { return str(a, "due") < str(b, "due"); });
    std::stable_sort(rest.begin(), rest.end(), [](const QJsonObject &a, const QJsonObject &b) { return num(a, "created") > num(b, "created"); });
    if (dated.size() > 300) dated.resize(300);
    for (int i = 0; i < rest.size() && i < undated; ++i) dated.push_back(rest[i]);
    return dated;
}

// ---------------------------------------------------------------- changing

QString Todos::add(const QString &title, const QString &filter, const QString &color, const QString &list)
{
    const QString t = title.simplified().left(300);
    if (t.isEmpty()) return {};
    QJsonObject o;
    o.insert(QLatin1String("id"), QUuid::createUuid().toString(QUuid::WithoutBraces));
    o.insert(QLatin1String("title"), t);
    o.insert(QLatin1String("notes"), QString());
    o.insert(QLatin1String("due"), filter == QLatin1String("today") ? today() : QString());
    o.insert(QLatin1String("color"), color.isEmpty() ? m_lastColor : color);
    o.insert(QLatin1String("flag"), filter == QLatin1String("flagged"));
    o.insert(QLatin1String("status"), filter == QLatin1String("doing") ? QStringLiteral("doing") : QStringLiteral("todo"));
    o.insert(QLatin1String("created"), QJsonValue(now()));
    if (!cleanList(list).isEmpty()) o.insert(QLatin1String("list"), cleanList(list));
    stamp(o);
    m_todos.push_front(o);
    changed();
    return str(o, "id");
}

QString Todos::nextDue(const QString &due, const QString &repeat) const
{
    QDate d = QDate::fromString(due, Qt::ISODate);
    const QDate t = QDate::currentDate();
    if (!d.isValid()) d = t;
    const auto step = [&](QDate x) {
        if (repeat == QLatin1String("daily")) return x.addDays(1);
        if (repeat == QLatin1String("weekly")) return x.addDays(7);
        if (repeat == QLatin1String("monthly")) return x.addMonths(1);
        if (repeat == QLatin1String("weekdays")) { x = x.addDays(1); while (x.dayOfWeek() > 5) x = x.addDays(1); return x; }
        return x;
    };
    if (!validRepeat(repeat) || repeat.isEmpty()) return due;
    // the first date after today: one that fell behind moves on to its next date still to come
    for (int i = 0; i < 4000; ++i) { d = step(d); if (d > t) break; }
    return d.toString(Qt::ISODate);
}

void Todos::complete(QJsonObject &o)
{
    const QString repeat = str(o, "repeat");
    if (validRepeat(repeat) && !repeat.isEmpty()) {
        o.insert(QLatin1String("due"), nextDue(str(o, "due"), repeat));
        o.insert(QLatin1String("status"), QStringLiteral("todo"));
        o.insert(QLatin1String("lastDone"), QJsonValue(now()));
        o.remove(QLatin1String("doneAt"));
        o.insert(QLatin1String("progress"), 0);
        QJsonArray steps = o.value(QLatin1String("steps")).toArray();      // a fresh start: every step unticked
        for (int k = 0; k < steps.size(); ++k) { QJsonObject st = steps[k].toObject(); st.insert(QLatin1String("done"), false); steps[k] = st; }
        if (!steps.isEmpty()) o.insert(QLatin1String("steps"), steps);
        return;
    }
    o.insert(QLatin1String("status"), QStringLiteral("done"));
    o.insert(QLatin1String("doneAt"), QJsonValue(now()));
}

void Todos::toggle(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) return;
    QJsonObject &o = m_todos[i];
    const QString due = str(o, "due");
    const bool wasDone = isDone(o);
    if (wasDone) {
        o.insert(QLatin1String("status"), QStringLiteral("todo"));
        o.remove(QLatin1String("doneAt"));
    } else {
        complete(o);
    }
    stamp(o);
    changed();
    emit completedChanged(id, due, !wasDone);
}

bool Todos::tickById(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0 || isDone(m_todos[i])) return false;
    const QString due = str(m_todos[i], "due");
    complete(m_todos[i]);
    stamp(m_todos[i]);
    changed();
    emit completedChanged(id, due, true);
    return true;
}

void Todos::toggleStep(const QString &id, const QString &stepId)
{
    const int i = indexOf(id);
    if (i < 0) return;
    QJsonArray steps = m_todos[i].value(QLatin1String("steps")).toArray();
    for (int k = 0; k < steps.size(); ++k) {
        QJsonObject st = steps[k].toObject();
        if (str(st, "id") != stepId) continue;
        st.insert(QLatin1String("done"), !st.value(QLatin1String("done")).toBool());
        steps[k] = st;
        m_todos[i].insert(QLatin1String("steps"), steps);
        stamp(m_todos[i]);
        changed();
        return;
    }
}

int Todos::autoPriority(const QString &due) const { return autoPriorityFor(due.trimmed()); }
int Todos::effectivePriority(const QJsonObject &o) { return priorityOf(o); }

void Todos::setProgress(const QString &id, int percent)
{
    const int i = indexOf(id);
    if (i < 0) return;
    const int pg = qBound(0, percent, 100);
    if (int(m_todos[i].value(QLatin1String("progress")).toDouble()) == pg) return;
    if (pg > 0) m_todos[i].insert(QLatin1String("progress"), pg); else m_todos[i].remove(QLatin1String("progress"));
    stamp(m_todos[i]);
    changed();
}

int Todos::setListColor(const QString &list, const QString &color)
{
    if (list.trimmed().isEmpty() || color.isEmpty() || QLatin1String(kColours[colourIndex(color)].key) != color) return 0;
    int n = 0;
    for (QJsonObject &o : m_todos) {
        if (QString::compare(str(o, "list"), list.trimmed(), Qt::CaseInsensitive) != 0 || str(o, "color") == color) continue;
        o.insert(QLatin1String("color"), color);
        stamp(o);
        ++n;
    }
    if (n > 0) changed();
    return n;
}

QString Todos::newStepId() const { return QUuid::createUuid().toString(QUuid::WithoutBraces).left(8); }

bool Todos::update(const QString &id, const QVariantMap &f)
{
    const int i = indexOf(id);
    const QString t = f.value(QStringLiteral("title")).toString().simplified().left(300);
    const QString due = f.value(QStringLiteral("due")).toString().trimmed();
    const QString repeat = f.value(QStringLiteral("repeat")).toString();
    if (i < 0 || t.isEmpty() || (!due.isEmpty() && !validDate(due)) || !validRepeat(repeat)) return false;
    const QString color = f.value(QStringLiteral("color")).toString();
    const bool doing = f.value(QStringLiteral("doing")).toBool();
    QJsonObject o = m_todos[i];
    o.insert(QLatin1String("title"), t);
    o.insert(QLatin1String("notes"), f.value(QStringLiteral("notes")).toString().trimmed().left(2000));
    // a repeating to-do needs a date to move on from: today, if none was given
    o.insert(QLatin1String("due"), due.isEmpty() && !repeat.isEmpty() ? today() : due);
    o.insert(QLatin1String("color"), color.isEmpty() ? QStringLiteral("amber") : color);
    o.insert(QLatin1String("flag"), f.value(QStringLiteral("flag")).toBool());
    o.insert(QLatin1String("status"), doing ? QStringLiteral("doing") : isDone(o) ? QStringLiteral("done") : QStringLiteral("todo"));
    if (doing) o.remove(QLatin1String("doneAt"));
    // the newer parts are left out of the record while unset, so a to-do that doesn't use them looks as it always did
    const auto setOrDrop = [&o](const char *k, const QJsonValue &v, bool keep) {
        if (keep) o.insert(QLatin1String(k), v); else o.remove(QLatin1String(k));
    };
    const QString list = cleanList(f.value(QStringLiteral("list")).toString());
    setOrDrop("list", list, !list.isEmpty());
    const int pr = f.value(QStringLiteral("priority")).toInt();       // -1: worked out from the due date
    setOrDrop("priority", qBound(0, pr, 3), pr >= 0);
    const int pg = qBound(0, f.value(QStringLiteral("progress")).toInt(), 100);
    setOrDrop("progress", pg, pg > 0);
    setOrDrop("repeat", repeat, !repeat.isEmpty());
    QJsonArray steps;
    for (const QVariant &v : f.value(QStringLiteral("steps")).toList()) {
        const QVariantMap st = v.toMap();
        const QString title = st.value(QStringLiteral("title")).toString().simplified().left(200);
        if (title.isEmpty() || steps.size() >= 50) continue;
        QString sid = st.value(QStringLiteral("id")).toString().left(40);
        if (sid.isEmpty()) sid = newStepId();
        steps.append(QJsonObject{{QStringLiteral("id"), sid}, {QStringLiteral("title"), title},
                                 {QStringLiteral("done"), st.value(QStringLiteral("done")).toBool()}});
    }
    setOrDrop("steps", steps, !steps.isEmpty());
    if (!color.isEmpty()) m_lastColor = color;
    if (o == m_todos[i]) { save(); return true; }           // nothing changed: don't send it anywhere
    stamp(o);
    m_todos[i] = o;
    changed();
    return true;
}

void Todos::remove(const QString &id)
{
    const int i = indexOf(id);
    if (i < 0) return;
    m_todos.remove(i);
    if (!m_uid.isEmpty()) { m_gone.insert(id, now()); m_dirty.insert(id); }
    changed();
}

int Todos::clearDone()
{
    int n = 0;
    const qint64 t = now();
    for (int i = m_todos.size() - 1; i >= 0; --i) {
        if (!isDone(m_todos[i])) continue;
        const QString id = str(m_todos[i], "id");
        m_todos.remove(i);
        if (!m_uid.isEmpty()) { m_gone.insert(id, t); m_dirty.insert(id); }
        ++n;
    }
    if (n > 0) changed();
    return n;
}

// ---------------------------------------------------------------- account and sync

// Each account's to-dos stay its own: this only changes which list is showing.
void Todos::accountChanged()
{
    const QString uid = m_account->signedIn() ? m_account->uid() : QString();
    if (uid == m_uid) return;
    save();
    ++m_run;                                      // answers for the last account are no longer wanted
    m_syncing = m_again = m_pullChanged = false;
    m_pushRows = QJsonArray();
    m_sent.clear();
    m_error.clear();
    m_lastSync = 0;
    m_timer.stop();
    m_uid = uid;
    load();
    m_cursor.clear();                             // the first sync looks at everything again
    scheduleSync(1500);
    ++m_rev;
    emit revisionChanged();
    emit syncChanged();
}

QVector<QJsonObject> Todos::guests() const
{
    QVector<QJsonObject> out;
    if (m_uid.isEmpty()) return out;
    QFile f(filePath(QString()));
    if (!f.open(QIODevice::ReadOnly)) return out;
    for (const QJsonValue &v : QJsonDocument::fromJson(f.readAll()).object().value(QLatin1String("todos")).toArray()) {
        const QJsonObject o = v.toObject();
        if (!str(o, "id").isEmpty() && o.value(QLatin1String("title")).isString() && indexOf(str(o, "id")) < 0) out.push_back(o);
    }
    return out;
}

QStringList Todos::waiting() const
{
    const auto n = guests().size();
    if (n == 0) return {};
    return {n == 1 ? QStringLiteral("1 to-do") : QStringLiteral("%1 to-dos").arg(n)};
}

void Todos::join()
{
    const QVector<QJsonObject> theirs = guests();
    if (m_uid.isEmpty()) return;
    for (const QJsonObject &o : theirs) { m_todos.push_back(o); m_dirty.insert(str(o, "id")); }
    save();
    QFile::remove(filePath(QString()));
    if (theirs.isEmpty()) return;
    changed();
}

void Todos::forget(const QString &uid)
{
    if (!uid.isEmpty() && uid != m_uid) QFile::remove(filePath(uid));
}

QString Todos::syncLine() const
{
    if (m_uid.isEmpty()) return {};
    if (m_syncing) return QStringLiteral("Syncing…");
    if (!m_error.isEmpty()) return m_error;
    if (m_lastSync > 0) return QStringLiteral("Synced at %1").arg(QLocale().toString(QDateTime::fromMSecsSinceEpoch(m_lastSync).time(), QLocale::ShortFormat));
    return QStringLiteral("Not synced yet");
}

void Todos::scheduleSync(int ms)
{
    if (!m_uid.isEmpty()) m_timer.start(ms);
}

void Todos::syncNow() { sync(); }

void Todos::refresh()
{
    if (!m_uid.isEmpty() && !m_syncing && now() - m_lastSync > 60000) sync();
}

void Todos::sync()
{
    m_timer.stop();
    if (m_uid.isEmpty()) return;
    if (m_syncing) { m_again = true; return; }
    m_syncing = true;
    m_pullChanged = false;
    m_newCursor = m_cursor;
    m_newCursorMs = parseStamp(m_cursor);
    // everything changed since last time, with a few seconds of overlap in case two devices wrote at once
    m_since = m_newCursorMs > 0
        ? QDateTime::fromMSecsSinceEpoch(m_newCursorMs - 10000, QTimeZone::UTC).toString(QStringLiteral("yyyy-MM-dd'T'HH:mm:ss.zzz'Z'"))
        : QString();
    emit syncChanged();
    pull(0, m_uid);
}

void Todos::pull(int offset, const QString &uid)
{
    // Only this account's rows. The database's row-level security already limits it to these; asking for them by
    // name as well means a mistake in those rules can never pull someone else's to-dos onto this device.
    QString path = QStringLiteral("/rest/v1/dayline_items?select=id,kind,data,deleted,updated_at&user_id=eq.%1&order=updated_at.asc,id.asc&limit=500&offset=%2")
                       .arg(QString::fromLatin1(QUrl::toPercentEncoding(uid)), QString::number(offset));
    if (!m_since.isEmpty()) path += QStringLiteral("&updated_at=gt.") + QString::fromLatin1(QUrl::toPercentEncoding(m_since));
    m_account->call("GET", path, QJsonDocument(), [this, offset, uid, run = m_run](bool ok, const QJsonDocument &d, int status) {
        if (run != m_run) return;                 // signed out or switched meanwhile
        if (!ok || !d.isArray()) { finish(false, ok ? -1 : status, d); return; }
        const QJsonArray rows = d.array();
        for (const QJsonValue &v : rows) {
            const QJsonObject row = v.toObject();
            if (mergeRow(row)) m_pullChanged = true;
            const QString at = row.value(QLatin1String("updated_at")).toString();
            const qint64 ms = parseStamp(at);
            if (ms > m_newCursorMs) { m_newCursorMs = ms; m_newCursor = at; }
        }
        if (rows.size() >= 500) pull(offset + 500, uid);
        else push(uid);
    });
}

// True when the row changed what is on this device.
bool Todos::mergeRow(const QJsonObject &row)
{
    if (row.value(QLatin1String("kind")).toString() != QLatin1String("todo")) return false;      // calendar events: not ours to touch
    const QString id = row.value(QLatin1String("id")).toString();
    const QJsonObject data = row.value(QLatin1String("data")).toObject();
    const qint64 ru = num(data, "updated");
    const int i = indexOf(id);
    const bool gone = m_gone.contains(id);
    if (row.value(QLatin1String("deleted")).toBool()) {
        if (i >= 0 && ru >= num(m_todos[i], "updated")) { m_todos.remove(i); m_dirty.remove(id); return true; }
        if (gone && ru >= m_gone.value(id)) { m_gone.remove(id); m_dirty.remove(id); }
        return false;
    }
    if (str(data, "id") != id || !data.value(QLatin1String("title")).isString()) return false;
    if (i >= 0 ? ru <= num(m_todos[i], "updated") : (gone && ru <= m_gone.value(id))) return false;     // ours is newer
    if (i >= 0) m_todos[i] = data; else m_todos.push_back(data);
    m_gone.remove(id);
    m_dirty.remove(id);
    return true;
}

void Todos::push(const QString &uid)
{
    m_pushRows = QJsonArray();
    m_sent.clear();
    const QSet<QString> dirty = m_dirty;
    for (const QString &id : dirty) {
        const int i = indexOf(id);
        QJsonObject row;
        row.insert(QLatin1String("user_id"), uid);
        row.insert(QLatin1String("id"), id);
        row.insert(QLatin1String("kind"), QStringLiteral("todo"));
        if (i >= 0) {
            row.insert(QLatin1String("data"), m_todos[i]);
            row.insert(QLatin1String("deleted"), false);
            m_sent.insert(id, num(m_todos[i], "updated"));
        } else if (m_gone.contains(id)) {
            row.insert(QLatin1String("data"), QJsonObject{{QStringLiteral("updated"), QJsonValue(m_gone.value(id))}});
            row.insert(QLatin1String("deleted"), true);
            m_sent.insert(id, m_gone.value(id));
        } else {
            m_dirty.remove(id);
            continue;
        }
        m_pushRows.append(row);
    }
    pushChunk(0, uid);
}

void Todos::pushChunk(int from, const QString &uid)
{
    if (from >= m_pushRows.size()) {
        // anything edited again while the request was on its way stays queued
        for (auto it = m_sent.begin(); it != m_sent.end(); ++it) {
            const int i = indexOf(it.key());
            const qint64 cur = i >= 0 ? num(m_todos[i], "updated") : m_gone.value(it.key(), it.value());
            if (cur != it.value()) continue;
            m_dirty.remove(it.key());
            if (i < 0) m_gone.remove(it.key());
        }
        m_cursor = m_newCursor;
        finish(true, 200, QJsonDocument());
        return;
    }
    QJsonArray chunk;
    for (int i = from; i < m_pushRows.size() && i < from + 200; ++i) chunk.append(m_pushRows.at(i));
    m_account->call("POST", QStringLiteral("/rest/v1/dayline_items?on_conflict=user_id,id"), QJsonDocument(chunk),
        [this, from, uid, run = m_run](bool ok, const QJsonDocument &d, int status) {
            if (run != m_run) return;
            if (!ok) { finish(false, status, d); return; }
            pushChunk(from + 200, uid);
        }, {{"Prefer", "resolution=merge-duplicates,return=minimal"}});
}

void Todos::finish(bool ok, int status, const QJsonDocument &doc)
{
    m_syncing = false;
    m_pushRows = QJsonArray();
    m_sent.clear();
    if (ok) {
        m_error.clear();
        m_lastSync = now();
    } else {
        const QString code = doc.object().value(QLatin1String("code")).toString();
        m_error = status == 0 ? QStringLiteral("Offline. Your changes will sync when you're back online.")
                : status == 404 || code == QLatin1String("PGRST205") || code == QLatin1String("42P01")
                    ? QStringLiteral("Sync isn't switched on for this account's server yet.")
                : status == 401 ? QString()
                : QStringLiteral("Sync didn't finish (error %1). It will try again.").arg(status);
    }
    save();
    if (m_pullChanged) { m_pullChanged = false; ++m_rev; emit revisionChanged(); }
    emit syncChanged();
    if (m_again) { m_again = false; scheduleSync(500); }
}
