#pragma once
#include <QDate>
#include <QHash>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

class Account;
class Library;
class Player;

// Counts what you listen to, so the Home page can show your top artists.
// A play counts once you have really listened to half the song or 30 seconds, whichever comes first.
// Each play is kept on this device in a plain text file next to the other app data (one line per play: time, artist).
// Each account has its own (plays-<its id>.log), and so does listening while signed out (plays.log), which joins an
// account only when the person who signs in says it was them.
//
// Signed in (and unless "Sync my top artists" is off), the device also keeps its counts in the account's play_counts
// table (supabase/top_artists.sql): per artist and day for the last four weeks, and one all-time row per artist for
// anything older. No song titles and no times of day. Each device writes only its own rows, and reads the others', so
// the top artists are the same everywhere and nothing is counted twice. Who else may see them is the profile's
// top_artists setting (everyone, friends, nobody), checked by the database.
class PlayStats : public QObject {
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY changed)
    Q_PROPERTY(int total READ total NOTIFY changed)
    Q_PROPERTY(bool syncOn READ syncOn WRITE setSyncOn NOTIFY changed)
    // The database hasn't had supabase/top_artists.sql yet, so counts stay on this device.
    Q_PROPERTY(bool needsSetup READ needsSetup NOTIFY changed)
public:
    PlayStats(Player *player, Library *library, Account *account, QObject *parent = nullptr);

    int revision() const { return m_rev; }
    int total() const;
    bool syncOn() const { return m_syncOn; }
    void setSyncOn(bool on);
    bool needsSetup() const { return m_missing; }
    // [{ name, plays }], most played first. days = 0 means all time.
    Q_INVOKABLE QVariantList topArtists(int days, int limit) const;
    // Forgets every play: on this device, and (signed in) on the account, so the other devices forget theirs too.
    Q_INVOKABLE void clear();
    Q_INVOKABLE void syncNow() { sync(); }

signals:
    void changed();

private:
    struct Play { qint64 when; QString artist; };
    struct Count { QString artist; int plays = 0; };          // one row of play_counts
    struct Remote { QDate day; QString artist; int plays; };  // another device's row

    void reset(const QString &path);
    void onTrack();
    void onPosition();
    void record();
    QString dataDir() const;
    QString filePath(const QString &uid) const;
    QString devicePath(const QString &uid) const;
    static QVector<Play> read(const QString &file);
    void claimOldFile();                       // from when every account shared one file
    void load();
    QStringList waiting() const;
    void join();
    QStringList unsaved() const;
    void forget(const QString &uid);
    void rewrite();
    void loadDevice();

    // ---- sync ----
    void onAccount();
    void schedule(int ms);
    void sync();
    void checkCleared();
    void push();
    void runDeletes(const QStringList &deletes, const QList<QString> &keys, int i);
    void pushRows(const QList<QString> &keys, int from);
    void pull(int offset);
    void done(bool ok, int status, const QByteArray &body = {});
    QHash<QString, Count> wanted() const;      // this device's rows, by "day\tlowercase artist"
    static QDate rollupDay() { return QDate(2000, 1, 1); }
    static QDate windowStart();                // the first day kept day by day (UTC): today and the 27 days before

    Player *m_player;
    Library *m_lib;
    Account *m_acc;
    QVector<Play> m_plays;
    QString m_path;                 // the song being counted
    double m_lastPos = -1, m_listened = 0;
    bool m_counted = false;
    int m_rev = 0;

    QString m_device;               // this install's id in play_counts (kept next to the plays it goes with)
    QString m_uid;                  // the account the state below belongs to
    bool m_syncOn = true;
    bool m_missing = false;
    bool m_busy = false, m_again = false;
    bool m_fresh = true;            // nothing sent yet since starting (or signing in): send everything
    QHash<QString, Count> m_sent;   // what play_counts holds for this device, as far as we know
    QHash<QString, Count> m_sending;
    QVector<Remote> m_remote, m_pulling;
    QTimer m_timer;                 // a sync soon after a play
    QTimer m_every;                 // picks up the other devices' plays
};
