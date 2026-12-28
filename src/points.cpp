#include "points.h"

#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QRandomGenerator>
#include <QSaveFile>
#include <QStandardPaths>
#include <algorithm>
#include <cmath>

#include "account.h"
#include "flashcards.h"
#include "todos.h"

namespace {
QString today() { return QDate::currentDate().toString(Qt::ISODate); }
QString yesterday() { return QDate::currentDate().addDays(-1).toString(Qt::ISODate); }

QString filePath(const QString &uid)
{
    const QString demo = qEnvironmentVariable("STREAMLINE_POINTS_FILE");          // CI pictures
    if (!demo.isEmpty() && uid.isEmpty()) return demo;
    const QString d = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(d);
    return d + (uid.isEmpty() ? QStringLiteral("/points.json") : QStringLiteral("/points-%1.json").arg(uid));
}

QJsonObject readFile(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(f.readAll()).object() : QJsonObject();
}

struct Badge { const char *id, *name, *blurb; };
const Badge kBadges[] = {
    {"first", "First tick", "Finish your first to-do"},
    {"early10", "Ahead of time", "Finish 10 to-dos before they're due"},
    {"streak7", "Week streak", "Keep a streak going for 7 days"},
    {"streak30", "Month streak", "Keep a streak going for 30 days"},
    {"cards100", "100 cards", "Review 100 flashcards"},
    {"sessions10", "Study habit", "Finish 10 study sessions"},
    {"level5", "Level 5", "Reach level 5"},
    {"points1000", "1,000 points", "Have 1,000 points at once"},
    {"firstpet", "First pet", "Open your first crate"},
    {"focus60", "Deep focus", "Focus for an hour in one go"},
};
const int kCardCap = 60;                   // flashcard points a day at most
const int kAwardsKept = 600;               // to-do awards remembered, for unticking
const int kFocusCap = 240;                 // focus minutes a day that count
const int kRefund = 50;                    // a copy of a pet already at level 3

struct Tier { const char *name, *color; int bonus, chance; };     // chance in 10,000ths
const Tier kTiers[] = {
    {"Common", "#a7b0ba", 2, 5000}, {"Uncommon", "#4cd07a", 4, 2500}, {"Rare", "#5aa2ff", 6, 1500},
    {"Epic", "#b08cff", 8, 800}, {"Legendary", "#ffc24a", 12, 199}, {"Transcendent", "#ff8fd8", 20, 1},
};
struct Pet { const char *id, *name; int tier; const char *focus, *blurb; };
const Pet kPets[] = {
    {"inky", "Inky", 0, "cards", "A drop of ink that escaped a fountain pen. Leaves tiny dots on your notes."},
    {"pebble", "Pebble", 0, "streak", "Very calm, very round. Sits on your desk and never panics before exams."},
    {"sprout", "Sprout", 0, "streak", "Grows one leaf for every week you keep your streak going."},
    {"crumple", "Crumple", 0, "todos", "A page of notes you nearly threw away. Glad you didn't."},
    {"bookworm", "Bookworm", 1, "cards", "Has read every book on your shelf. Twice. Wears the glasses to prove it."},
    {"pip", "Pip", 1, "todos", "A frog who takes very neat notes. Hops a little when you tick something off."},
    {"tab", "Tab", 1, "cards", "A tabby kitten who naps on your keyboard and wakes up when a card is due."},
    {"hoot", "Hoot", 1, "streak", "Stays up late so you don't have to. Gently hoots when it's bedtime."},
    {"lumen", "Lumen", 2, "cards", "A moth drawn to desk lamps. Glows brighter the longer you study."},
    {"bramble", "Bramble", 2, "todos", "A hedgehog whose spines are pencils. Never runs out of something to write with."},
    {"margin", "Margin", 2, "cards", "A fox who scribbles little notes in the margins. Mostly encouragement."},
    {"ember", "Ember", 3, "todos", "A tiny dragon whose tail flame burns brighter as your to-dos heat up."},
    {"atlas", "Atlas", 3, "streak", "A slow, wise turtle who carries the whole world on its back. Loves geography."},
    {"sage", "Sage", 4, "cards", "An axolotl wizard. Knows a spell for every subject, but only casts them on Fridays."},
    {"quill", "Quill", 4, "streak", "A firebird whose tail feathers are writing quills. Rises again after every bad mock exam."},
    {"halcyon", "Halcyon", 5, "all", "A whale made of night sky that swims between stars."},
    {"bao", "Bao", 5, "all", "A panda who meditates on a cloud under a paper lantern. Even the longest revision feels calm beside Bao."},
};
const Pet *findPet(const QString &id)
{
    for (const Pet &p : kPets)
        if (id == QLatin1String(p.id)) return &p;
    return nullptr;
}
int petLevel(int copies) { return copies >= 5 ? 3 : copies >= 2 ? 2 : copies >= 1 ? 1 : 0; }
int petBonus(const Pet &p, int copies) { return copies > 0 ? kTiers[p.tier].bonus + 2 * (petLevel(copies) - 1) : 0; }
QString focusLabel(const QString &f)
{
    return f == QLatin1String("cards") ? QStringLiteral("cards") : f == QLatin1String("todos") ? QStringLiteral("to-dos")
         : f == QLatin1String("streak") ? QStringLiteral("your streak") : QStringLiteral("everything");
}
} // namespace

Points::Points(Todos *todos, Flashcards *cards, QObject *parent) : QObject(parent), m_todos(todos)
{
    claimOldFile();
    load();
    m_pushTimer.setSingleShot(true);
    m_pushTimer.setInterval(4000);          // a burst of reviews is one upload
    connect(&m_pushTimer, &QTimer::timeout, this, &Points::push);
    connect(todos, &Todos::completedChanged, this, &Points::onTodo);
    connect(cards, &Flashcards::reviewed, this, &Points::onReview);
    connect(todos, &Todos::revisionChanged, this, &Points::changed);       // the pet's mood follows what's due
}

void Points::setAccount(Account *account)
{
    m_account = account;
    const auto follow = [this]() {
        const QString uid = m_account->signedIn() ? m_account->uid() : QString();
        if (uid != m_owner) switchTo(uid);
        if (!uid.isEmpty() && uid != m_syncedUid) pull();
    };
    connect(account, &Account::changed, this, follow);
    // the first start signed in since each account got its own file: points not marked with an account yet are its own
    if (account->signedIn() && !QFile::exists(filePath(account->uid())) && QFile::rename(filePath(QString()), filePath(account->uid()))) {
        m_owner = account->uid();
        load();
        m_new = true;                           // never compared with the account's: added to it, not instead of it
    }
    follow();
    account->addShelf({[this]() { return waiting(); }, [this]() { join(); }, [this]() { return unsaved(); },
                       [this]() { if (m_syncedUid == m_owner) push(); else pull(); }, [this](const QString &uid) { forget(uid); }});
}

// ---------- whose they are ----------

// Before each account had its own file there was one, marked with the account it belonged to.
void Points::claimOldFile()
{
    const QString uid = readFile(filePath(QString())).value(QLatin1String("owner")).toString();
    if (uid.isEmpty() || uid.contains(QLatin1Char('/')) || uid.contains(QLatin1Char('\\'))) return;
    QFile::remove(filePath(uid));
    QFile::rename(filePath(QString()), filePath(uid));
}

void Points::switchTo(const QString &uid)
{
    if (m_updated > 0) write();
    ++m_run;                                    // answers for the last account are no longer wanted
    m_pulling = m_joining = false;
    m_pushTimer.stop();
    m_syncedUid.clear();
    m_syncNote.clear();
    m_sent = -1;
    m_owner = uid;
    load();
    emit changed();
}

QJsonObject Points::guest() const
{
    if (m_owner.isEmpty()) return {};
    const QJsonObject o = readFile(filePath(QString()));
    const int life = std::max(o.value(QLatin1String("lifetime")).toInt(), o.value(QLatin1String("total")).toInt());
    return life > 0 || !o.value(QLatin1String("pets")).toObject().isEmpty() ? o : QJsonObject();
}

QStringList Points::waiting() const
{
    const QJsonObject g = guest();
    QStringList out;
    const int p = g.value(QLatin1String("total")).toInt(), n = int(g.value(QLatin1String("pets")).toObject().size());
    if (p > 0) out << (p == 1 ? QStringLiteral("1 point") : QStringLiteral("%1 points").arg(p));
    if (n > 0) out << (n == 1 ? QStringLiteral("1 pet") : QStringLiteral("%1 pets").arg(n));
    if (out.isEmpty() && !g.isEmpty()) out << QStringLiteral("a study streak");        // spent or lost, but there was something
    return out;
}

void Points::join()
{
    if (m_owner.isEmpty()) return;
    if (m_syncedUid != m_owner) { m_joining = true; return; }        // the account's own first: pull() comes back here
    m_joining = false;
    const QJsonObject g = guest();
    if (g.isEmpty()) return;
    QFile::remove(filePath(QString()));
    absorb(g);
    checkLevel();
    checkBadges();
    save();
    emit changed();
}

void Points::absorb(const QJsonObject &o)
{
    const auto n = [](const QJsonObject &from, const char *k) { return std::max(0, from.value(QLatin1String(k)).toInt()); };
    if (n(o, "lifetime") == 0 && n(o, "total") == 0 && o.value(QLatin1String("pets")).toObject().isEmpty()) return;
    if (m_lifetime == 0 && m_pets.isEmpty() && m_opened == 0) {      // nothing here yet: simply take them over, crates and all
        const int welcome = m_free;
        fromJson(o);
        if (m_opened == 0) m_free = std::max(m_free, welcome);
        return;
    }
    m_total += n(o, "total");
    m_lifetime += o.contains(QLatin1String("lifetime")) ? n(o, "lifetime") : n(o, "total");
    // the days in a row: the longer run of the two, if it's still going
    const QString day = o.value(QLatin1String("lastDay")).toString();
    const bool alive = day == today() || day == yesterday();
    if (alive && n(o, "streak") > streak()) m_streak = n(o, "streak");
    m_lastDay = std::max(m_lastDay, day);                               // "yyyy-MM-dd": the later one sorts last
    m_best = std::max({m_best, n(o, "best"), m_streak});
    QList<QJsonObject> all;
    for (const QJsonValue &v : std::as_const(m_events)) all << v.toObject();
    for (const QJsonValue &v : o.value(QLatin1String("events")).toArray()) all << v.toObject();
    std::stable_sort(all.begin(), all.end(), [](const QJsonObject &a, const QJsonObject &b) {
        return a.value(QLatin1String("t")).toDouble() > b.value(QLatin1String("t")).toDouble();        // newest first
    });
    m_events = QJsonArray();
    for (const QJsonObject &e : std::as_const(all)) if (m_events.size() < 60) m_events.append(e);
    const QJsonObject aw = o.value(QLatin1String("awards")).toObject();
    for (auto it = aw.begin(); it != aw.end(); ++it) if (!m_awards.contains(it.key())) m_awards.insert(it.key(), it.value().toInt());
    if (o.value(QLatin1String("cardDay")).toString() == m_cardDay) m_cardPoints = std::min(kCardCap, m_cardPoints + n(o, "cardPoints"));
    if (o.value(QLatin1String("focusDay")).toString() == m_focusDay) m_focusToday = std::min(kFocusCap, m_focusToday + n(o, "focusToday"));
    const QJsonObject c = o.value(QLatin1String("counts")).toObject();
    m_done += n(c, "done"); m_early += n(c, "early"); m_cards += n(c, "cards"); m_sessions += n(c, "sessions");
    m_opened += n(c, "opened"); m_focusMinutes += n(c, "focusMinutes"); m_focusSessions += n(c, "focusSessions");
    for (const QJsonValue &v : o.value(QLatin1String("badges")).toArray()) m_badges.insert(v.toString());
    const QJsonObject pets = o.value(QLatin1String("pets")).toObject();
    for (auto it = pets.begin(); it != pets.end(); ++it)
        if (findPet(it.key()) && it.value().toInt() > 0) m_pets[it.key()] += it.value().toInt();
    if (m_active.isEmpty()) m_active = o.value(QLatin1String("active")).toString();
}

QStringList Points::unsaved() const
{
    if (m_owner.isEmpty() || (m_lifetime == 0 && m_pets.isEmpty()) || m_sent == m_updated) return {};
    return {QStringLiteral("your points and pets")};
}

void Points::forget(const QString &uid)
{
    if (!uid.isEmpty() && uid != m_owner) QFile::remove(filePath(uid));
}

int Points::level() const
{
    int n = 1;
    while (threshold(n + 1) <= m_lifetime && n < 999) ++n;
    return n;
}

int Points::streak() const
{
    return (m_lastDay == today() || m_lastDay == yesterday()) ? m_streak : 0;
}

bool Points::activeToday() const { return m_lastDay == today(); }
int Points::petCount() const { return int(sizeof(kPets) / sizeof(kPets[0])); }
int Points::focusToday() const { return m_focusDay == today() ? m_focusToday : 0; }

int Points::forDue(const QString &due) const
{
    const QDate d = QDate::fromString(due.trimmed(), Qt::ISODate);
    if (!d.isValid()) return 5;
    const qint64 days = QDate::currentDate().daysTo(d);
    if (days > 0) return 10 + 5 * int(std::min<qint64>(days, 7));
    if (days == 0) return 10;
    return -5 * int(std::min<qint64>(-days, 4));
}

int Points::bonusFor(const QString &kind) const
{
    const Pet *p = findPet(m_active);
    if (!p) return 0;
    const QString f = QString::fromLatin1(p->focus);
    if (kind != QLatin1String("focus") && f != kind && f != QLatin1String("all")) return 0;
    return petBonus(*p, m_pets.value(m_active));
}

int Points::focusBonus() const { return bonusFor(QStringLiteral("focus")); }

int Points::boosted(int points, const QString &kind) const
{
    if (points <= 0) return points;                    // a pet never makes a late to-do cost more
    return int(std::lround(points * (100.0 + bonusFor(kind)) / 100.0));
}

void Points::onTodo(const QString &id, const QString &due, bool done)
{
    const QString key = id + QLatin1Char('|') + due;
    if (!done) {                                       // unticked: take back exactly what it gave
        const auto it = m_awards.find(key);
        if (it == m_awards.end()) return;
        const int p = it.value();
        m_awards.erase(it);
        if (p > 0) m_done = std::max(0, m_done - 1);
        add(-p, QStringLiteral("To-do unticked"));
        save();
        return;
    }
    if (m_awards.contains(key)) return;                // already counted (ticked on the widget and here, say)
    const int p = boosted(forDue(due), QStringLiteral("todos"));
    const QDate d = QDate::fromString(due, Qt::ISODate);
    const qint64 days = d.isValid() ? QDate::currentDate().daysTo(d) : 0;
    QString why;
    if (!d.isValid()) why = QStringLiteral("Finished a to-do");
    else if (days > 0) why = days == 1 ? QStringLiteral("Finished a day early") : QStringLiteral("Finished %1 days early").arg(days);
    else if (days == 0) why = QStringLiteral("Finished on the day it was due");
    else why = days == -1 ? QStringLiteral("Finished a day late") : QStringLiteral("Finished %1 days late").arg(-days);
    if (m_awards.size() >= kAwardsKept) m_awards.erase(m_awards.begin());    // one old one forgotten: unticking it later changes nothing
    m_awards.insert(key, p);
    ++m_done;
    if (d.isValid() && days > 0) ++m_early;
    add(p, why);
    touchDay();
    checkBadges();
    save();
}

void Points::onReview(const QString &rating)
{
    if (m_cardDay != today()) { m_cardDay = today(); m_cardPoints = 0; }
    ++m_cards;
    if (rating != QLatin1String("again") && m_cardPoints < kCardCap) {
        ++m_cardPoints;
        m_total += 1;                      // quietly: a note for every card would be too much
        m_lifetime += 1;
        checkLevel();
        emit changed();
    }
    touchDay();
    checkBadges();
    save();
}

void Points::finishedSession(int cards)
{
    if (cards < 5) return;
    ++m_sessions;
    add(boosted(10, QStringLiteral("cards")), QStringLiteral("Finished a study session (%1 cards)").arg(cards));
    checkBadges();
    save();
}

int Points::focusDone(int minutes, bool finished)
{
    if (minutes <= 0) return 0;
    if (m_focusDay != today()) { m_focusDay = today(); m_focusToday = 0; }
    const int counted = std::min(minutes, std::max(0, kFocusCap - m_focusToday));
    m_focusToday += counted;
    m_focusMinutes += minutes;
    int p = counted > 0 ? boosted(counted, QStringLiteral("focus")) : 0;
    if (finished && minutes >= 15) { p += 10; ++m_focusSessions; }
    if (p > 0) add(p, finished ? QStringLiteral("Focused for %1 minutes").arg(minutes)
                               : QStringLiteral("Focused for %1 minutes (left early)").arg(minutes));
    touchDay();
    if (finished && minutes >= 60 && !m_badges.contains(QStringLiteral("focus60"))) {
        m_badges.insert(QStringLiteral("focus60"));
        emit earned(0, QStringLiteral("Badge: Deep focus"));
    }
    checkBadges();
    save();
    return p;
}

void Points::add(int points, const QString &why)
{
    if (points == 0) return;
    m_total = std::max(0, m_total + points);
    m_lifetime = std::max(0, m_lifetime + points);
    m_events.prepend(QJsonObject{{QStringLiteral("t"), double(QDateTime::currentMSecsSinceEpoch())},
                                 {QStringLiteral("p"), points}, {QStringLiteral("w"), why}});
    while (m_events.size() > 60) m_events.removeLast();
    emit changed();
    emit earned(points, why);
    checkLevel();
}

// Each new level gives a free crate (once: dropping back and climbing again doesn't give it twice).
void Points::checkLevel()
{
    const int l = level();
    if (l <= m_levelSeen) return;
    m_free += l - m_levelSeen;
    m_levelSeen = l;
    emit changed();
    emit earned(0, QStringLiteral("Level %1: a free crate").arg(l));
}

// The first thing that counts each day keeps the streak going, and gives its bonus.
void Points::touchDay()
{
    const QString t = today();
    if (m_lastDay == t) return;
    m_streak = m_lastDay == yesterday() ? m_streak + 1 : 1;
    m_best = std::max(m_best, m_streak);
    m_lastDay = t;
    add(boosted(5 * std::min(m_streak, 10), QStringLiteral("streak")),
        m_streak == 1 ? QStringLiteral("Started a streak") : QStringLiteral("Day %1 of your streak").arg(m_streak));
}

void Points::checkBadges()
{
    const auto give = [this](const char *id, bool met) {
        const QString k = QString::fromLatin1(id);
        if (!met || m_badges.contains(k)) return;
        m_badges.insert(k);
        for (const Badge &b : kBadges)
            if (k == QLatin1String(b.id)) emit earned(0, QStringLiteral("Badge: ") + QString::fromUtf8(b.name));
        emit changed();
    };
    give("first", m_done >= 1);
    give("early10", m_early >= 10);
    give("streak7", m_best >= 7);
    give("streak30", m_best >= 30);
    give("cards100", m_cards >= 100);
    give("sessions10", m_sessions >= 10);
    give("level5", level() >= 5);
    give("points1000", m_total >= 1000);
    give("firstpet", m_opened >= 1);
}

QVariantList Points::recent(int count) const
{
    QVariantList out;
    for (int i = 0; i < m_events.size() && i < count; ++i) {
        const QJsonObject e = m_events[i].toObject();
        QVariantMap m;
        m.insert(QStringLiteral("points"), e.value(QLatin1String("p")).toInt());
        m.insert(QStringLiteral("why"), e.value(QLatin1String("w")).toString());
        const QDateTime when = QDateTime::fromMSecsSinceEpoch(qint64(e.value(QLatin1String("t")).toDouble()));
        const qint64 days = when.date().daysTo(QDate::currentDate());
        m.insert(QStringLiteral("when"), days == 0 ? QStringLiteral("Today") : days == 1 ? QStringLiteral("Yesterday")
                                                    : when.date().toString(QStringLiteral("ddd d MMM")));
        out.append(m);
    }
    return out;
}

QVariantList Points::badges() const
{
    QVariantList out;
    for (const Badge &b : kBadges) {
        QVariantMap m;
        m.insert(QStringLiteral("id"), QString::fromLatin1(b.id));
        m.insert(QStringLiteral("name"), QString::fromUtf8(b.name));
        m.insert(QStringLiteral("blurb"), QString::fromUtf8(b.blurb));
        m.insert(QStringLiteral("got"), m_badges.contains(QString::fromLatin1(b.id)));
        out.append(m);
    }
    return out;
}

// ---------- pets ----------

QVariantMap Points::pet(const QString &id) const
{
    const Pet *p = findPet(id);
    if (!p) return {};
    const int copies = m_pets.value(id);
    const QString f = QString::fromLatin1(p->focus);
    return QVariantMap{
        {QStringLiteral("id"), id}, {QStringLiteral("name"), QString::fromUtf8(p->name)},
        {QStringLiteral("tier"), p->tier}, {QStringLiteral("tierName"), QString::fromLatin1(kTiers[p->tier].name)},
        {QStringLiteral("color"), QString::fromLatin1(kTiers[p->tier].color)},
        {QStringLiteral("focus"), f}, {QStringLiteral("focusLabel"), focusLabel(f)},
        {QStringLiteral("blurb"), QString::fromUtf8(p->blurb)}, {QStringLiteral("copies"), copies},
        {QStringLiteral("level"), petLevel(copies)},
        {QStringLiteral("bonus"), copies > 0 ? petBonus(*p, copies) : kTiers[p->tier].bonus},
        {QStringLiteral("got"), copies > 0}, {QStringLiteral("active"), id == m_active},
        // copies still needed for the next level (0 at level 3)
        {QStringLiteral("toNext"), copies >= 5 ? 0 : copies >= 2 ? 5 - copies : 2 - copies},
    };
}

QVariantList Points::pets() const
{
    QVariantList out;
    for (const Pet &p : kPets) out.append(pet(QString::fromLatin1(p.id)));
    return out;
}

QVariantList Points::odds() const
{
    QVariantList out;
    for (int t = 0; t < 6; ++t) {
        int of = 0, got = 0;
        for (const Pet &p : kPets)
            if (p.tier == t) { ++of; if (m_pets.value(QString::fromLatin1(p.id)) > 0) ++got; }
        const int c = kTiers[t].chance;
        const QString pct = c % 100 == 0 ? QString::number(c / 100) : QString::number(c / 100.0, 'f', 2);
        out.append(QVariantMap{{QStringLiteral("tier"), t}, {QStringLiteral("name"), QString::fromLatin1(kTiers[t].name)},
                               {QStringLiteral("color"), QString::fromLatin1(kTiers[t].color)},
                               {QStringLiteral("percent"), pct + QLatin1Char('%')},
                               {QStringLiteral("found"), got}, {QStringLiteral("of"), of}});
    }
    return out;
}

QVariantMap Points::openCrate(bool free)
{
    if (free ? m_free <= 0 : m_total < crateCost())
        return {{QStringLiteral("ok"), false},
                {QStringLiteral("why"), free ? QStringLiteral("No free crates left.")
                                             : QStringLiteral("You need %1 more points.").arg(crateCost() - m_total)}};
    if (free) --m_free;
    else m_total -= crateCost();                       // spending: lifetime (and so your level) stays

    // CI pictures and tests can fix what comes out
    const QString forced = qEnvironmentVariable("STREAMLINE_CRATE");
    const Pet *got = findPet(forced);
    if (!got) {
        int roll = int(QRandomGenerator::global()->bounded(10000)), tier = 0;
        while (tier < 5 && roll >= kTiers[tier].chance) { roll -= kTiers[tier].chance; ++tier; }
        QVector<const Pet *> pool;
        for (const Pet &p : kPets)
            if (p.tier == tier) pool.append(&p);
        got = pool.at(int(QRandomGenerator::global()->bounded(pool.size())));
    }
    const QString id = QString::fromLatin1(got->id);
    const int before = m_pets.value(id);
    const int bonusBefore = petBonus(*got, before);
    int refund = 0;
    if (petLevel(before) >= 3) { refund = kRefund; m_total += refund; }
    m_pets.insert(id, before + 1);
    ++m_opened;
    if (m_active.isEmpty()) m_active = id;            // your first pet comes straight home
    checkBadges();
    emit changed();
    save();

    QVariantMap r = pet(id);
    r.insert(QStringLiteral("ok"), true);
    r.insert(QStringLiteral("isNew"), before == 0);
    r.insert(QStringLiteral("levelUp"), petLevel(before + 1) > petLevel(before) && before > 0);
    r.insert(QStringLiteral("bonusBefore"), bonusBefore);
    r.insert(QStringLiteral("refund"), refund);
    return r;
}

void Points::setActive(const QString &id)
{
    if (!m_pets.contains(id) || id == m_active) return;
    m_active = id;
    emit changed();
    save();
}

QString Points::petMood() const
{
    const QString forced = qEnvironmentVariable("STREAMLINE_PET_MOOD");      // CI pictures
    if (!forced.isEmpty()) return forced;
    const QDate tomorrow = QDate::currentDate().addDays(1);
    for (const QJsonObject &o : m_todos->upcoming(0)) {
        const QDate d = QDate::fromString(o.value(QLatin1String("due")).toString(), Qt::ISODate);
        if (d.isValid() && d <= tomorrow) return QStringLiteral("worried");
    }
    if (!m_events.isEmpty()) {
        const QJsonObject e = m_events.first().toObject();
        const qint64 ago = QDateTime::currentMSecsSinceEpoch() - qint64(e.value(QLatin1String("t")).toDouble());
        if (e.value(QLatin1String("p")).toInt() > 0 && ago < 2 * 3600 * 1000) return QStringLiteral("happy");
    }
    if (!activeToday()) return QStringLiteral("sleepy");
    return QStringLiteral("normal");
}

QString Points::petLine() const
{
    const QString mood = petMood();
    if (mood == QLatin1String("worried")) {
        for (const QJsonObject &o : m_todos->upcoming(0)) {
            const QDate d = QDate::fromString(o.value(QLatin1String("due")).toString(), Qt::ISODate);
            if (!d.isValid() || d > QDate::currentDate().addDays(1)) continue;
            const QString t = o.value(QLatin1String("title")).toString();
            const qint64 days = QDate::currentDate().daysTo(d);
            return days < 0 ? QStringLiteral("“%1” is overdue. Shall we get it done?").arg(t)
                 : days == 0 ? QStringLiteral("“%1” is due today. Shall we start it?").arg(t)
                             : QStringLiteral("“%1” is due tomorrow. Shall we start it?").arg(t);
        }
    }
    if (mood == QLatin1String("happy")) return QStringLiteral("Nice work! That's %1 points today.").arg([this]() {
        int sum = 0;
        for (const QJsonValue &v : m_events) {
            const QJsonObject e = v.toObject();
            if (QDateTime::fromMSecsSinceEpoch(qint64(e.value(QLatin1String("t")).toDouble())).date() != QDate::currentDate()) break;
            sum += e.value(QLatin1String("p")).toInt();
        }
        return sum;
    }());
    if (mood == QLatin1String("sleepy"))
        return streak() > 0 ? QStringLiteral("Zzz… do something today to keep your %1-day streak.").arg(streak())
                            : QStringLiteral("Zzz… review a card or tick something off to wake me up.");
    return QStringLiteral("All caught up. Fancy a focus session?");
}

// ---------- saving ----------

QJsonObject Points::toJson() const
{
    QJsonObject aw;
    for (auto it = m_awards.begin(); it != m_awards.end(); ++it) aw.insert(it.key(), it.value());
    QJsonArray b;
    for (const QString &k : m_badges) b.append(k);
    QJsonObject pets;
    for (auto it = m_pets.begin(); it != m_pets.end(); ++it) pets.insert(it.key(), it.value());
    return QJsonObject{
        {QStringLiteral("total"), m_total}, {QStringLiteral("lifetime"), m_lifetime}, {QStringLiteral("events"), m_events},
        {QStringLiteral("lastDay"), m_lastDay}, {QStringLiteral("streak"), m_streak}, {QStringLiteral("best"), m_best},
        {QStringLiteral("awards"), aw}, {QStringLiteral("cardDay"), m_cardDay}, {QStringLiteral("cardPoints"), m_cardPoints},
        {QStringLiteral("counts"), QJsonObject{{QStringLiteral("done"), m_done}, {QStringLiteral("early"), m_early},
                                               {QStringLiteral("cards"), m_cards}, {QStringLiteral("sessions"), m_sessions},
                                               {QStringLiteral("opened"), m_opened}, {QStringLiteral("focusMinutes"), m_focusMinutes},
                                               {QStringLiteral("focusSessions"), m_focusSessions}}},
        {QStringLiteral("badges"), b}, {QStringLiteral("pets"), pets}, {QStringLiteral("active"), m_active},
        {QStringLiteral("free"), m_free}, {QStringLiteral("levelSeen"), m_levelSeen},
        {QStringLiteral("focusDay"), m_focusDay}, {QStringLiteral("focusToday"), m_focusToday},
        {QStringLiteral("updated"), double(m_updated)}};
}

void Points::fromJson(const QJsonObject &o)
{
    m_total = std::max(0, o.value(QLatin1String("total")).toInt());
    // points.json from before crates: everything earned was still there to spend
    m_lifetime = o.contains(QLatin1String("lifetime")) ? std::max(0, o.value(QLatin1String("lifetime")).toInt()) : m_total;
    m_events = o.value(QLatin1String("events")).toArray();
    m_lastDay = o.value(QLatin1String("lastDay")).toString();
    m_streak = o.value(QLatin1String("streak")).toInt();
    m_best = o.value(QLatin1String("best")).toInt();
    m_awards.clear();
    const QJsonObject aw = o.value(QLatin1String("awards")).toObject();
    for (auto it = aw.begin(); it != aw.end(); ++it) m_awards.insert(it.key(), it.value().toInt());
    m_cardDay = o.value(QLatin1String("cardDay")).toString();
    m_cardPoints = o.value(QLatin1String("cardPoints")).toInt();
    const QJsonObject c = o.value(QLatin1String("counts")).toObject();
    m_done = c.value(QLatin1String("done")).toInt();
    m_early = c.value(QLatin1String("early")).toInt();
    m_cards = c.value(QLatin1String("cards")).toInt();
    m_sessions = c.value(QLatin1String("sessions")).toInt();
    m_opened = c.value(QLatin1String("opened")).toInt();
    m_focusMinutes = c.value(QLatin1String("focusMinutes")).toInt();
    m_focusSessions = c.value(QLatin1String("focusSessions")).toInt();
    m_badges.clear();
    for (const QJsonValue &v : o.value(QLatin1String("badges")).toArray()) m_badges.insert(v.toString());
    m_pets.clear();
    const QJsonObject pets = o.value(QLatin1String("pets")).toObject();
    for (auto it = pets.begin(); it != pets.end(); ++it)
        if (findPet(it.key()) && it.value().toInt() > 0) m_pets.insert(it.key(), it.value().toInt());
    m_active = o.value(QLatin1String("active")).toString();
    if (!m_pets.contains(m_active)) m_active = m_pets.isEmpty() ? QString() : m_pets.begin().key();
    if (o.contains(QLatin1String("levelSeen"))) {
        m_free = std::max(0, o.value(QLatin1String("free")).toInt());
        m_levelSeen = std::max(1, o.value(QLatin1String("levelSeen")).toInt());
    } else {                                        // the first time with crates: one to welcome you
        m_free = 1;
        m_levelSeen = level();
    }
    m_focusDay = o.value(QLatin1String("focusDay")).toString();
    m_focusToday = o.value(QLatin1String("focusToday")).toInt();
    m_updated = qint64(o.value(QLatin1String("updated")).toDouble());
}

void Points::load()
{
    const QJsonObject o = readFile(filePath(m_owner));
    m_new = !m_owner.isEmpty() && (o.isEmpty() || o.value(QLatin1String("new")).toBool());
    if (!o.isEmpty()) { fromJson(o); return; }
    fromJson(QJsonObject{{QStringLiteral("levelSeen"), 1}});        // a clean start
    // New here: a crate to start with. Not after signing out, or every sign-out would give another (an account's own
    // welcome crate comes with its first sync, see pull()).
    if (m_owner.isEmpty() && QDir(QFileInfo(filePath(QString())).path()).entryList({QStringLiteral("points-*.json")}).isEmpty()) m_free = 1;
}

void Points::write()
{
    QJsonObject o = toJson();
    if (m_new) o.insert(QStringLiteral("new"), true);
    QSaveFile f(filePath(m_owner));
    if (!f.open(QIODevice::WriteOnly)) return;
    f.write(QJsonDocument(o).toJson(QJsonDocument::Compact));
    f.commit();
}

void Points::save()
{
    m_updated = QDateTime::currentMSecsSinceEpoch();
    write();
    if (m_account && m_account->signedIn() && !m_syncedUid.isEmpty()) m_pushTimer.start();
}

// ---------- your account (supabase/pets.sql) ----------

void Points::syncNow()
{
    if (m_account && m_account->signedIn()) pull();
}

void Points::pull()
{
    if (!m_account || m_pulling) return;
    m_pulling = true;
    const QString uid = m_account->uid();
    m_account->call("GET", QStringLiteral("/rest/v1/study_progress?select=data&user_id=eq.") + uid, QJsonDocument(),
                    [this, uid, run = m_run](bool ok, const QJsonDocument &d, int status) {
        if (run != m_run) return;                 // signed out or switched meanwhile
        m_pulling = false;
        if (!ok) {
            m_syncNote = status == 404 || status == 400
                ? (qWarning("Points: run supabase/pets.sql on the server"), QStringLiteral("Your pets can't be saved to your account yet. They're safe on this device."))
                : QStringLiteral("Couldn't reach your account. Your points are safe on this device.");
            emit changed();
            return;
        }
        const QJsonArray rows = d.array();
        if (!rows.isEmpty()) {
            const QJsonObject remote = rows.first().toObject().value(QLatin1String("data")).toObject();
            if (m_new) {                          // the account's own, plus anything earned here in the meantime
                const QJsonObject here = toJson();
                fromJson(remote);
                absorb(here);
            } else merge(remote);
        } else if (m_new && m_lifetime == 0 && m_opened == 0) {
            m_free = std::max(m_free, 1);         // a new account: a crate to start with
        }
        m_new = false;
        m_syncedUid = uid;
        m_syncNote.clear();
        save();
        if (m_joining) join();
        push();
        emit changed();
    });
}

// Two devices: the newer one's balance, streak and history win; pets, lifetime points and badges are never lost.
void Points::merge(const QJsonObject &remote)
{
    const QHash<QString, int> pets = m_pets;
    const QSet<QString> badges = m_badges;
    const int lifetime = m_lifetime, best = m_best, levelSeen = m_levelSeen, opened = m_opened;
    const QString active = m_active;
    const bool remoteNewer = qint64(remote.value(QLatin1String("updated")).toDouble()) > m_updated;
    if (remoteNewer) fromJson(remote);
    else {
        const QJsonObject rp = remote.value(QLatin1String("pets")).toObject();
        for (auto it = rp.begin(); it != rp.end(); ++it)
            if (findPet(it.key())) m_pets[it.key()] = std::max(m_pets.value(it.key()), it.value().toInt());
        for (const QJsonValue &v : remote.value(QLatin1String("badges")).toArray()) m_badges.insert(v.toString());
        m_lifetime = std::max(m_lifetime, remote.value(QLatin1String("lifetime")).toInt());
        m_best = std::max(m_best, remote.value(QLatin1String("best")).toInt());
        m_levelSeen = std::max(m_levelSeen, remote.value(QLatin1String("levelSeen")).toInt());
        return;
    }
    for (auto it = pets.begin(); it != pets.end(); ++it) m_pets[it.key()] = std::max(m_pets.value(it.key()), it.value());
    m_badges.unite(badges);
    m_lifetime = std::max(m_lifetime, lifetime);
    m_best = std::max(m_best, best);
    m_levelSeen = std::max(m_levelSeen, levelSeen);
    m_opened = std::max(m_opened, opened);
    if (m_active.isEmpty()) m_active = active;
}

void Points::push()
{
    if (!m_account || !m_account->signedIn() || m_syncedUid != m_account->uid()) return;
    const QJsonObject row{{QStringLiteral("user_id"), m_syncedUid}, {QStringLiteral("data"), toJson()},
                          {QStringLiteral("updated_at"), QDateTime::currentDateTimeUtc().toString(Qt::ISODateWithMs)}};
    m_account->call("POST", QStringLiteral("/rest/v1/study_progress?on_conflict=user_id"), QJsonDocument(QJsonArray{row}),
                    [this, run = m_run, sent = m_updated](bool ok, const QJsonDocument &, int status) {
        if (run != m_run) return;
        if (ok) m_sent = sent;
        const QString note = ok ? QString()
            : status == 404 || status == 400 ? (qWarning("Points: run supabase/pets.sql on the server"), QStringLiteral("Your pets can't be saved to your account yet. They're safe on this device."))
                                             : QStringLiteral("Couldn't save to your account just now. It'll try again.");
        if (note != m_syncNote) { m_syncNote = note; emit changed(); }
    }, {{"Prefer", "resolution=merge-duplicates,return=minimal"}});
}
