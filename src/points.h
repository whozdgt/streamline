#pragma once
#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QObject>
#include <QSet>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class Todos;
class Flashcards;
class Account;

// Points for getting things done, and the study pets they buy.
//  - a to-do finished early: 10, plus 5 for each day early (up to a week: 45); on the day: 10; no date: 5;
//    late: minus 5 for each day late (down to minus 20). Unticking it takes back what it gave.
//  - a flashcard reviewed (not "Again"): 1, up to 60 a day; a study session of 5 cards or more: 10 more.
//  - the first of these each day keeps the streak going: 5 points for each day in a row, up to 50.
//  - focus mode: 1 a minute (up to 4 hours a day), and 10 more for finishing a session of 15 minutes or longer.
// Two numbers: the points you can spend (total) and every point you've earned (lifetime). Levels follow lifetime, so
// opening a crate never lowers your level: level n starts at 50 * n * (n - 1) (0, 100, 300, 600, 1000, ...).
// Crates cost 100, and every new level gives one free. Rarities: Common 50%, Uncommon 25%, Rare 15%, Epic 8%,
// Legendary 1.99%, Transcendent 0.01%. A pet you already have levels up instead: level 2 at 2 copies, 3 at 5; after
// that a copy gives 50 points back. Your active pet boosts one kind of points (cards, to-dos or your streak; the two
// Transcendent pets boost everything) by 2, 4, 6, 8, 12 or 20% by rarity, plus 2% for each level after the first, and
// every pet boosts focus minutes.
// Kept in your account (study_progress, supabase/pets.sql) and in points-<account id>.json when you're signed in, and in
// points.json when you're not. What was earned while signed out is added to an account only when the person who signs in
// says it's theirs.
class Points : public QObject {
    Q_OBJECT
    Q_PROPERTY(int total READ total NOTIFY changed)               // points to spend
    Q_PROPERTY(int lifetime READ lifetime NOTIFY changed)         // every point earned
    Q_PROPERTY(int level READ level NOTIFY changed)
    Q_PROPERTY(int levelStart READ levelStart NOTIFY changed)     // lifetime points where this level began
    Q_PROPERTY(int levelEnd READ levelEnd NOTIFY changed)         // and where the next one begins
    Q_PROPERTY(int streak READ streak NOTIFY changed)             // days in a row, still alive if yesterday counted
    Q_PROPERTY(int bestStreak READ bestStreak NOTIFY changed)
    Q_PROPERTY(bool activeToday READ activeToday NOTIFY changed)
    Q_PROPERTY(int freeCrates READ freeCrates NOTIFY changed)
    Q_PROPERTY(int crateCost READ crateCost CONSTANT)
    Q_PROPERTY(QString activePet READ activePet NOTIFY changed)   // "" until you have one
    Q_PROPERTY(int found READ found NOTIFY changed)               // different pets you have
    Q_PROPERTY(int petCount READ petCount CONSTANT)
    Q_PROPERTY(int focusToday READ focusToday NOTIFY changed)     // focus minutes counted today
    Q_PROPERTY(QString syncNote READ syncNote NOTIFY changed)     // "" when all is well
public:
    Points(Todos *todos, Flashcards *cards, QObject *parent = nullptr);
    void setAccount(Account *account);

    int total() const { return m_total; }
    int lifetime() const { return m_lifetime; }
    int level() const;
    int levelStart() const { return threshold(level()); }
    int levelEnd() const { return threshold(level() + 1); }
    int streak() const;
    int bestStreak() const { return m_best; }
    bool activeToday() const;
    int freeCrates() const { return m_free; }
    int crateCost() const { return 100; }
    QString activePet() const { return m_active; }
    int found() const { return int(m_pets.size()); }
    int petCount() const;
    int focusToday() const;
    QString syncNote() const { return m_syncNote; }

    Q_INVOKABLE QVariantList recent(int count) const;     // newest first: { points, why, when }
    Q_INVOKABLE QVariantList badges() const;              // { id, name, blurb, got }
    Q_INVOKABLE int forDue(const QString &due) const;     // what finishing a to-do due then would give today (before a pet's boost)
    Q_INVOKABLE void finishedSession(int cards);          // a flashcard study session came to its end

    // Pets: { id, name, tier (0-5), tierName, color, focus, focusLabel, blurb, copies, level, bonus, got, active }
    Q_INVOKABLE QVariantList pets() const;
    Q_INVOKABLE QVariantMap pet(const QString &id) const;
    Q_INVOKABLE QVariantList odds() const;                // { tier, name, color, percent, found, of }
    // Opens one: free uses a free crate, else it costs crateCost. Returns the pet's fields plus isNew, levelUp,
    // bonusBefore and refund; or { ok: false, why } when there's nothing to open it with.
    Q_INVOKABLE QVariantMap openCrate(bool free);
    Q_INVOKABLE void setActive(const QString &id);
    Q_INVOKABLE QString petMood() const;                  // normal | happy | sleepy | worried
    Q_INVOKABLE QString petLine() const;                  // what the pet says on Home
    Q_INVOKABLE int focusBonus() const;                   // % the active pet adds to focus minutes
    // A focus session ended after this many minutes; finished = it ran to the end. Returns the points it gave.
    Q_INVOKABLE int focusDone(int minutes, bool finished);
    Q_INVOKABLE void syncNow();

signals:
    void changed();
    void earned(int points, const QString &why);          // for the little note that pops up

private slots:
    void onTodo(const QString &id, const QString &due, bool done);
    void onReview(const QString &rating);

private:
    static int threshold(int level) { return 50 * level * (level - 1); }
    int boosted(int points, const QString &kind) const;   // with the active pet's boost
    int bonusFor(const QString &kind) const;
    void add(int points, const QString &why);
    void touchDay();
    void checkBadges();
    void checkLevel();
    void load();                              // m_owner's
    void write();
    void save();                              // something changed: write it, and send it to the account soon
    void claimOldFile();                      // from when every account shared one file
    void switchTo(const QString &uid);
    QJsonObject guest() const;                // earned while signed out; {} if there's nothing to speak of
    void absorb(const QJsonObject &other);    // add someone's points, pets and badges to these
    QStringList waiting() const;
    void join();
    QStringList unsaved() const;
    void forget(const QString &uid);
    QJsonObject toJson() const;
    void fromJson(const QJsonObject &o);
    void pull();
    void push();
    void merge(const QJsonObject &remote);

    Todos *m_todos;
    Account *m_account = nullptr;
    QTimer m_pushTimer;
    QString m_syncedUid, m_owner, m_syncNote;  // m_owner: whose these are ("" while signed out)
    bool m_pulling = false, m_joining = false; // m_joining: add the signed-out ones once the account's own have come
    bool m_new = false;                       // this device hasn't seen the account's own points yet
    int m_run = 0;                            // goes up when the account changes: older answers are ignored
    qint64 m_updated = 0, m_sent = -1;        // m_sent: the m_updated the account has

    int m_total = 0, m_lifetime = 0;
    QJsonArray m_events;                   // the latest 60: { t, p, w }
    QString m_lastDay;                     // the last day something counted (yyyy-MM-dd)
    int m_streak = 0, m_best = 0;
    QHash<QString, int> m_awards;          // "<to-do id>|<due>" -> points it gave, so unticking can take them back
    QString m_cardDay;                     // today's flashcard points, for the daily cap
    int m_cardPoints = 0;
    int m_done = 0, m_early = 0, m_cards = 0, m_sessions = 0;
    QSet<QString> m_badges;
    QHash<QString, int> m_pets;            // pet id -> copies found
    QString m_active;
    int m_free = 0, m_levelSeen = 1, m_opened = 0;
    QString m_focusDay;
    int m_focusToday = 0, m_focusMinutes = 0, m_focusSessions = 0;
};
