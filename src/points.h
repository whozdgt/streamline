#pragma once
#include <QHash>
#include <QJsonArray>
#include <QObject>
#include <QSet>
#include <QString>
#include <QVariantList>

class Todos;
class Flashcards;

// Points for getting things done (stage 1: a score, levels, a streak and badges; kept on this device, points.json).
//  - a to-do finished early: 10, plus 5 for each day early (up to a week: 45); on the day: 10; no date: 5;
//    late: minus 5 for each day late (down to minus 20). Unticking it takes back what it gave.
//  - a flashcard reviewed (not "Again"): 1, up to 60 a day; a study session of 5 cards or more: 10 more.
//  - the first of these each day keeps the streak going: 5 points for each day in a row, up to 50.
// Levels: level n starts at 50 * n * (n - 1) points (0, 100, 300, 600, 1000, ...). The total never goes below 0.
class Points : public QObject {
    Q_OBJECT
    Q_PROPERTY(int total READ total NOTIFY changed)
    Q_PROPERTY(int level READ level NOTIFY changed)
    Q_PROPERTY(int levelStart READ levelStart NOTIFY changed)     // points where this level began
    Q_PROPERTY(int levelEnd READ levelEnd NOTIFY changed)         // and where the next one begins
    Q_PROPERTY(int streak READ streak NOTIFY changed)             // days in a row, still alive if yesterday counted
    Q_PROPERTY(int bestStreak READ bestStreak NOTIFY changed)
    Q_PROPERTY(bool activeToday READ activeToday NOTIFY changed)
public:
    Points(Todos *todos, Flashcards *cards, QObject *parent = nullptr);

    int total() const { return m_total; }
    int level() const;
    int levelStart() const { return threshold(level()); }
    int levelEnd() const { return threshold(level() + 1); }
    int streak() const;
    int bestStreak() const { return m_best; }
    bool activeToday() const;

    Q_INVOKABLE QVariantList recent(int count) const;     // newest first: { points, why, when }
    Q_INVOKABLE QVariantList badges() const;              // { id, name, blurb, got }
    Q_INVOKABLE int forDue(const QString &due) const;     // what finishing a to-do due then would give today
    Q_INVOKABLE void finishedSession(int cards);          // a flashcard study session came to its end

signals:
    void changed();
    void earned(int points, const QString &why);          // for the little note that pops up

private slots:
    void onTodo(const QString &id, const QString &due, bool done);
    void onReview(const QString &rating);

private:
    static int threshold(int level) { return 50 * level * (level - 1); }
    void add(int points, const QString &why);
    void touchDay();
    void checkBadges();
    void load();
    void save() const;

    int m_total = 0;
    QJsonArray m_events;                   // the latest 60: { t, p, w }
    QString m_lastDay;                     // the last day something counted (yyyy-MM-dd)
    int m_streak = 0, m_best = 0;
    QHash<QString, int> m_awards;          // "<to-do id>|<due>" -> points it gave, so unticking can take them back
    QString m_cardDay;                     // today's flashcard points, for the daily cap
    int m_cardPoints = 0;
    int m_done = 0, m_early = 0, m_cards = 0, m_sessions = 0;
    QSet<QString> m_badges;
};
