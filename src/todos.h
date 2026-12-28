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
#include <QVector>

class Account;
class QJsonDocument;

// The to-do list from Dayline, kept as the same records Dayline keeps (id, title, notes, due, color, flag, status…),
// saved in todos.json; each account has its own file (todos-<its id>.json), so nobody's list turns up in someone else's.
// Signing out goes back to the signed-out list, and signing in again brings the account's back. To-dos made while signed
// out join an account only when the person who signs in says they're theirs. Signed in, it syncs with the account's "dayline_items" rows exactly as Dayline does: pull what
// changed since last time, keep whichever copy was edited most recently, push what changed here. So the same to-dos
// show up in Dayline on a phone and in Streamline. Calendar events live in the same table and are left untouched.
class Todos : public QObject {
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
    Q_PROPERTY(bool syncing READ syncing NOTIFY syncChanged)
    Q_PROPERTY(QString syncLine READ syncLine NOTIFY syncChanged)
public:
    explicit Todos(Account *account, QObject *parent = nullptr);
    int revision() const { return m_rev; }
    bool syncing() const { return m_syncing; }
    QString syncLine() const;

    // Each to-do is { id, title, notes, snippet, due, dueLabel, overdue, color, hex, flag, doing, done,
    //                 list, priority (0 none, 1 low, 2 medium, 3 high; from the due date unless set by hand), priorityAuto, progress (0-100; from the steps when it has any),
    //                 steps [{ id, title, done }], stepsDone, repeat ("" | daily | weekdays | weekly | monthly), repeatLabel }.
    // filter: all | today | doing | overdue | flagged.   sort: manual | due | priority | flag | color | az.
    // list: only that subject ("" for all of them).
    Q_INVOKABLE QVariantList open(const QString &filter, const QString &sort, const QString &query, const QString &color,
                                  const QString &list = QString()) const;
    Q_INVOKABLE QVariantList done(const QString &filter, const QString &query, const QString &color, const QString &list = QString()) const;
    Q_INVOKABLE QVariantMap item(const QString &id) const;
    Q_INVOKABLE int attention() const;          // not done, and due today or earlier
    Q_INVOKABLE QVariantList colors() const;    // { key, name, hex }
    Q_INVOKABLE QVariantList lists() const;     // the subjects in use: { name, open }, A to Z

    Q_INVOKABLE QString add(const QString &title, const QString &filter, const QString &color, const QString &list = QString());
    Q_INVOKABLE void toggle(const QString &id);  // a repeating to-do moves on to its next date instead of being done
    Q_INVOKABLE void toggleStep(const QString &id, const QString &stepId);
    Q_INVOKABLE void setProgress(const QString &id, int percent);
    Q_INVOKABLE int autoPriority(const QString &due) const;     // what a date gives when priority is left automatic
    static int effectivePriority(const QJsonObject &o);           // set by hand, or from the due date          // from the slider on the row
    // A subject's colour: every to-do in that subject takes it (so it syncs and shows on the widget). Returns how many.
    Q_INVOKABLE int setListColor(const QString &list, const QString &color);
    // fields: title, notes, due, color, flag, doing, list, priority, progress, repeat, steps ([{ id, title, done }])
    Q_INVOKABLE bool update(const QString &id, const QVariantMap &fields);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE int clearDone();
    Q_INVOKABLE QString newStepId() const;
    Q_INVOKABLE QString nextDue(const QString &due, const QString &repeat) const;    // the date a repeat moves on to

    // For reminders and the home-screen widget: open to-dos, those with a date first (soonest first).
    QVector<QJsonObject> upcoming(int undated) const;
    // A to-do ticked off somewhere else (the widget): done, or on to its next date. False if it was already done.
    bool tickById(const QString &id);

    // dates are "YYYY-MM-DD"
    Q_INVOKABLE QString dayFromToday(int days) const;
    Q_INVOKABLE bool validDate(const QString &ymd) const;
    Q_INVOKABLE QString dueLabel(const QString &ymd) const;

    Q_INVOKABLE void syncNow();
    Q_INVOKABLE void refresh();                 // the page came into view: sync if it has been a while

signals:
    // ticked off (done, or a repeating one moved on) or unticked; due = its date when it was ticked off
    void completedChanged(const QString &id, const QString &due, bool done);
    void revisionChanged();
    void syncChanged();

private:
    int indexOf(const QString &id) const;
    QVariantMap view(const QJsonObject &o) const;
    void complete(QJsonObject &o);               // tick it off, or move a repeating one on
    bool matches(const QJsonObject &o, const QString &filter, const QString &query, const QString &color, const QString &list) const;
    QString filePath(const QString &uid) const;
    void load();                                 // m_uid's list
    void save() const;
    void claimOldFile();                         // from when every account shared one file
    QVector<QJsonObject> guests() const;         // made while signed out, and not in this account's list
    void join();
    QStringList waiting() const;
    void forget(const QString &uid);
    void stamp(QJsonObject &o);                  // mark as edited now, and queue it for sync
    void changed();
    void accountChanged();
    void scheduleSync(int ms);
    void sync();
    void pull(int offset, const QString &uid);
    bool mergeRow(const QJsonObject &row);
    void push(const QString &uid);
    void pushChunk(int from, const QString &uid);
    void finish(bool ok, int status, const QJsonDocument &doc);

    Account *m_account;
    QVector<QJsonObject> m_todos;
    QHash<QString, qint64> m_gone;               // deleted here, not yet told to the server: id -> when
    QSet<QString> m_dirty;                        // ids to push
    QString m_uid, m_cursor;                      // the account these were last synced with, and how far
    QString m_lastColor = QStringLiteral("amber");
    QTimer m_timer, m_every;
    // one sync run
    QString m_since, m_newCursor, m_error;
    qint64 m_newCursorMs = 0, m_lastSync = 0;
    QJsonArray m_pushRows;
    QHash<QString, qint64> m_sent;
    bool m_syncing = false, m_again = false, m_pullChanged = false;
    int m_rev = 0, m_run = 0;                    // m_run: which sync run an answer belongs to
};
