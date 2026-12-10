#include "points.h"

#include <QDate>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>
#include <algorithm>

#include "flashcards.h"
#include "todos.h"

namespace {
QString today() { return QDate::currentDate().toString(Qt::ISODate); }
QString yesterday() { return QDate::currentDate().addDays(-1).toString(Qt::ISODate); }

QString filePath()
{
    const QString demo = qEnvironmentVariable("STREAMLINE_POINTS_FILE");          // CI pictures
    if (!demo.isEmpty()) return demo;
    const QString d = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(d);
    return d + QStringLiteral("/points.json");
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
};
const int kCardCap = 60;                   // flashcard points a day at most
const int kAwardsKept = 600;               // to-do awards remembered, for unticking
} // namespace

Points::Points(Todos *todos, Flashcards *cards, QObject *parent) : QObject(parent)
{
    load();
    connect(todos, &Todos::completedChanged, this, &Points::onTodo);
    connect(cards, &Flashcards::reviewed, this, &Points::onReview);
}

int Points::level() const
{
    int n = 1;
    while (threshold(n + 1) <= m_total && n < 999) ++n;
    return n;
}

int Points::streak() const
{
    return (m_lastDay == today() || m_lastDay == yesterday()) ? m_streak : 0;
}

bool Points::activeToday() const { return m_lastDay == today(); }

int Points::forDue(const QString &due) const
{
    const QDate d = QDate::fromString(due.trimmed(), Qt::ISODate);
    if (!d.isValid()) return 5;
    const qint64 days = QDate::currentDate().daysTo(d);
    if (days > 0) return 10 + 5 * int(std::min<qint64>(days, 7));
    if (days == 0) return 10;
    return -5 * int(std::min<qint64>(-days, 4));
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
    const int p = forDue(due);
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
    add(10, QStringLiteral("Finished a study session (%1 cards)").arg(cards));
    checkBadges();
    save();
}

void Points::add(int points, const QString &why)
{
    if (points == 0) return;
    m_total = std::max(0, m_total + points);
    m_events.prepend(QJsonObject{{QStringLiteral("t"), double(QDateTime::currentMSecsSinceEpoch())},
                                 {QStringLiteral("p"), points}, {QStringLiteral("w"), why}});
    while (m_events.size() > 60) m_events.removeLast();
    emit changed();
    emit earned(points, why);
}

// The first thing that counts each day keeps the streak going, and gives its bonus.
void Points::touchDay()
{
    const QString t = today();
    if (m_lastDay == t) return;
    m_streak = m_lastDay == yesterday() ? m_streak + 1 : 1;
    m_best = std::max(m_best, m_streak);
    m_lastDay = t;
    add(5 * std::min(m_streak, 10), m_streak == 1 ? QStringLiteral("Started a streak") : QStringLiteral("Day %1 of your streak").arg(m_streak));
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

void Points::load()
{
    QFile f(filePath());
    if (!f.open(QIODevice::ReadOnly)) return;
    const QJsonObject o = QJsonDocument::fromJson(f.readAll()).object();
    m_total = std::max(0, o.value(QLatin1String("total")).toInt());
    m_events = o.value(QLatin1String("events")).toArray();
    m_lastDay = o.value(QLatin1String("lastDay")).toString();
    m_streak = o.value(QLatin1String("streak")).toInt();
    m_best = o.value(QLatin1String("best")).toInt();
    const QJsonObject aw = o.value(QLatin1String("awards")).toObject();
    for (auto it = aw.begin(); it != aw.end(); ++it) m_awards.insert(it.key(), it.value().toInt());
    m_cardDay = o.value(QLatin1String("cardDay")).toString();
    m_cardPoints = o.value(QLatin1String("cardPoints")).toInt();
    const QJsonObject c = o.value(QLatin1String("counts")).toObject();
    m_done = c.value(QLatin1String("done")).toInt();
    m_early = c.value(QLatin1String("early")).toInt();
    m_cards = c.value(QLatin1String("cards")).toInt();
    m_sessions = c.value(QLatin1String("sessions")).toInt();
    for (const QJsonValue &v : o.value(QLatin1String("badges")).toArray()) m_badges.insert(v.toString());
}

void Points::save() const
{
    QJsonObject aw;
    for (auto it = m_awards.begin(); it != m_awards.end(); ++it) aw.insert(it.key(), it.value());
    QJsonArray b;
    for (const QString &k : m_badges) b.append(k);
    QJsonObject o{
        {QStringLiteral("total"), m_total}, {QStringLiteral("events"), m_events},
        {QStringLiteral("lastDay"), m_lastDay}, {QStringLiteral("streak"), m_streak}, {QStringLiteral("best"), m_best},
        {QStringLiteral("awards"), aw}, {QStringLiteral("cardDay"), m_cardDay}, {QStringLiteral("cardPoints"), m_cardPoints},
        {QStringLiteral("counts"), QJsonObject{{QStringLiteral("done"), m_done}, {QStringLiteral("early"), m_early},
                                               {QStringLiteral("cards"), m_cards}, {QStringLiteral("sessions"), m_sessions}}},
        {QStringLiteral("badges"), b}};
    QSaveFile f(filePath());
    if (!f.open(QIODevice::WriteOnly)) return;
    f.write(QJsonDocument(o).toJson(QJsonDocument::Compact));
    f.commit();
}
