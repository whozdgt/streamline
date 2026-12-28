#pragma once
#include <QJsonArray>
#include <QJsonDocument>
#include <QNetworkAccessManager>
#include <QObject>
#include <QPair>
#include <QSet>
#include <QStringList>
#include <QTimer>
#include <QVariantMap>
#include <functional>

class Playlists;

// Username + password accounts on Supabase: sign up / in / out, profile, playlist sync.
class Account : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool signedIn READ signedIn NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString username READ username NOTIFY changed)
    Q_PROPERTY(QString displayName READ displayName NOTIFY changed)
    Q_PROPERTY(QString bio READ bio NOTIFY changed)
    Q_PROPERTY(QString visibility READ visibility NOTIFY changed)
    Q_PROPERTY(bool discoverable READ discoverable NOTIFY changed)
    Q_PROPERTY(bool showPlaylists READ showPlaylists NOTIFY changed)
    Q_PROPERTY(bool listeningPublic READ listeningPublic NOTIFY changed)
    Q_PROPERTY(bool showCounts READ showCounts NOTIFY changed)
    // Who may see your top artists: "everyone", "friends" (you follow each other) or "nobody" (supabase/top_artists.sql)
    Q_PROPERTY(QString topArtists READ topArtists NOTIFY changed)
    Q_PROPERTY(QString uid READ uid NOTIFY changed)
    Q_PROPERTY(bool syncPlaylists READ syncPlaylists WRITE setSyncPlaylists NOTIFY changed)
    Q_PROPERTY(QString avatarUrl READ avatarUrl NOTIFY changed)
    Q_PROPERTY(QString bannerUrl READ bannerUrl NOTIFY changed)
    Q_PROPERTY(bool bannerAnimated READ bannerAnimated NOTIFY changed)
    Q_PROPERTY(bool uploading READ uploading NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QString lastSync READ lastSync NOTIFY changed)
    // Recovery codes (supabase/recovery.sql): a code shown once that resets a forgotten password.
    Q_PROPERTY(QString recoveryCode READ recoveryCode NOTIFY changed)        // the code just made, until you say it's saved
    Q_PROPERTY(bool recoveryPending READ recoveryPending NOTIFY changed)     // one is being made
    Q_PROPERTY(QString recoveryMade READ recoveryMade NOTIFY changed)        // when yours was made; "" none; "?" unknown
    // Just signed in, and this device holds things made while signed out: "3 to-dos and 1 note". They only join the
    // account when you say they're yours (joinHere), so nobody's things end up in someone else's account.
    Q_PROPERTY(QString joinOffer READ joinOffer NOTIFY changed)
    // Signing out and removing your data from this device: your latest changes are saved to the account first.
    Q_PROPERTY(bool leaving READ leaving NOTIFY changed)                     // saving them now
    Q_PROPERTY(QString leaveUnsaved READ leaveUnsaved NOTIFY changed)        // what couldn't be saved: "2 notes"; "" when all is well
public:
    explicit Account(Playlists *pl, QObject *parent = nullptr);
    ~Account() override;

    bool signedIn() const { return !m_refresh.isEmpty() && !m_uid.isEmpty(); }
    bool busy() const { return m_busy || m_syncing || m_uploading; }
    bool uploading() const { return m_uploading; }
    // Local file URLs of the cached pictures (empty when there is none).
    QString avatarUrl() const { return m_avatarUrl; }
    QString bannerUrl() const { return m_bannerUrl; }
    bool bannerAnimated() const { return m_bannerPath.endsWith(QLatin1String(".gif"), Qt::CaseInsensitive); }
    QString username() const { return m_username; }
    QString displayName() const { return m_displayName; }
    QString bio() const { return m_bio; }
    QString visibility() const { return m_visibility; }
    bool discoverable() const { return m_discoverable; }
    bool showPlaylists() const { return m_showPlaylists; }
    bool listeningPublic() const { return m_listeningPublic; }
    bool showCounts() const { return m_showCounts; }
    QString topArtists() const { return m_topArtists; }
    QString uid() const { return m_uid; }
    bool syncPlaylists() const { return m_syncPlaylists; }
    void setSyncPlaylists(bool on);
    QString message() const { return m_message; }
    QString lastSync() const { return m_lastSync; }
    QString recoveryCode() const { return m_recoveryCode; }
    bool recoveryPending() const { return m_recoveryPending; }
    QString recoveryMade() const { return m_recoveryMade; }
    QString joinOffer() const { return m_joinOffer; }
    bool leaving() const { return m_leaving; }
    QString leaveUnsaved() const { return m_leaveUnsaved; }

    // What this device keeps for the person who's signed in. To-dos, notes, playlists, points and plays each put up a
    // shelf, and each keeps every account's things apart: signing out hides them, signing in again brings them back.
    struct Shelf {
        std::function<QStringList()> waiting;              // made while signed out: {"3 to-dos"}, or nothing
        std::function<void()> join;                        // they're yours: put them in the account that's signed in
        std::function<QStringList()> unsaved;              // what isn't in the account yet
        std::function<void()> save;                        // try to save that now
        std::function<void(const QString &uid)> forget;    // remove everything this device keeps for that account
    };
    void addShelf(const Shelf &shelf) { m_shelves << shelf; }

    Q_INVOKABLE void signUp(const QString &username, const QString &password);
    Q_INVOKABLE void signIn(const QString &username, const QString &password);
    // Ends the session here and on the server. forget: also remove what this device keeps for the account, once your
    // latest changes are safely in it. If they can't be saved, leaveUnsaved says what's left: then forgetAnyway or stay.
    Q_INVOKABLE void signOut(bool forget = false);
    Q_INVOKABLE void forgetAnyway();
    Q_INVOKABLE void stay();
    Q_INVOKABLE void joinHere(bool mine);
    Q_INVOKABLE void clearMessage() { if (!m_message.isEmpty()) setMessage(QString()); }
    Q_INVOKABLE void syncNow();
    Q_INVOKABLE void saveProfile(const QString &displayName, const QString &bio, const QString &visibility,
                                 bool discoverable, bool showPlaylists, bool listeningPublic, bool showCounts,
                                 const QString &topArtists = QString());
    // For the social features: a signed-in request to the database.
    using Reply = std::function<void(bool ok, const QJsonDocument &doc, int status)>;
    void call(const QByteArray &verb, const QString &path, const QJsonDocument &body, const Reply &done,
              const QList<QPair<QByteArray, QByteArray>> &extra = {})
    {
        request(verb, path, body, done, true, extra, true);
    }
    // For notes' photos: a file in one of your own storage folders (<bucket>/<your id>/<name>).
    void storePut(const QString &bucket, const QString &name, const QByteArray &data, const QByteArray &mime, const Reply &done)
    {
        putObject(bucket, m_uid + QLatin1Char('/') + name, data, mime, done, true);
    }
    void storeRemove(const QString &bucket, const QString &name) { removeObject(bucket, m_uid + QLatin1Char('/') + name); }
    void storeGet(const QString &bucket, const QString &name, const std::function<void(bool ok, const QByteArray &data)> &done);
    // kind is "avatar" or "banner". source is a file path or file:// URL.
    Q_INVOKABLE void uploadImage(const QString &kind, const QString &source);
    Q_INVOKABLE void removeImage(const QString &kind);
    // Turns a pasted path / dropped URL into a file:// URL, or "" if there is no such file.
    Q_INVOKABLE QString localFileUrl(const QString &source) const;
    Q_INVOKABLE void exportData();
    Q_INVOKABLE void makeRecoveryCode(const QString &password);
    Q_INVOKABLE void dismissRecoveryCode();
    Q_INVOKABLE void resetPassword(const QString &username, const QString &code, const QString &newPassword);
    Q_INVOKABLE void deleteAccount();

signals:
    void changed();
    void signedUp(const QString &username);      // a brand-new account was just made
    void forgotten();                            // an account's things were just removed from this device
    void imageDone(const QString &kind, bool ok, const QString &text);

private:
    using Done = std::function<void(bool ok, const QJsonDocument &doc, int status)>;
    using Extra = QList<QPair<QByteArray, QByteArray>>;
    using Job = std::function<void(std::function<void(bool)>)>;

    // A signed-in request belongs to the session it was made in. If you've signed out meanwhile it isn't sent, and an
    // answer still on its way is dropped (tellStale: reported as a failure instead, for callers waiting on it).
    void request(const QByteArray &verb, const QString &path, const QJsonDocument &body, const Done &done,
                 bool auth = true, const Extra &extra = {}, bool tellStale = false);
    void ensureToken(const std::function<void(bool)> &cb);
    void storeSession(const QJsonObject &o);
    void afterSignIn();
    void passwordSignIn(const QString &u, const QString &password, const std::function<void()> &then);
    void checkRecovery();
    void patchProfile(const QList<QJsonObject> &tries, int i);
    void signedInAs(const QString &username, const QJsonObject &session);
    void signOutLocal();
    void endSession();
    void revoke(const QString &access, const QString &refresh, int tries, bool renewed = false);
    void offerJoin();
    QStringList unsavedHere() const;
    void leaveTick();
    void leaveNow();
    static QString listed(const QStringList &things);
    void setMessage(const QString &m);
    void fail(const QString &m);
    void reconcile(const QJsonArray &remote);
    void queue(const QByteArray &verb, const QString &path, const QJsonDocument &body, const Extra &extra = {});
    void queuePush(const QVariantMap &pl);
    void runJobs();
    void finishSync(bool ok, const QString &err = {});
    void putObject(const QString &bucket, const QString &path, const QByteArray &data, const QByteArray &mime,
                   const Done &done, bool tellStale = false);
    void removeObject(const QString &bucket, const QString &path);
    void purgeStorage(QStringList buckets, const std::function<void(bool)> &done);
    void loadImage(const QString &kind);
    void finishImage(const QString &kind, bool ok, const QString &text);
    QString cacheDir() const;

    QNetworkAccessManager m_net;
    Playlists *m_playlists;
    QTimer m_syncTimer;
    QList<Job> m_jobs;
    QString m_access, m_refresh, m_uid, m_username, m_displayName, m_bio, m_visibility = QStringLiteral("private");
    QString m_message, m_lastSync;
    QString m_recoveryCode, m_recoveryMade = QStringLiteral("?");
    bool m_recoveryPending = false;
    QString m_avatarPath, m_bannerPath, m_avatarUrl, m_bannerUrl;   // storage path / cached file URL
    QSet<QString> m_fetching;
    QList<std::function<void(bool)>> m_tokenWaiters;
    bool m_refreshingToken = false;
    qint64 m_expires = 0;
    quint64 m_session = 0;                       // goes up when a session ends: anything from before is out of date
    QList<Shelf> m_shelves;
    QString m_joinOffer, m_leaveUnsaved;
    QTimer m_leaveTimer;
    int m_leaveTicks = 0;
    int m_ending = 0;                            // sessions being ended on the server right now
    bool m_leaving = false, m_offline = false;
    int m_editsSynced = -1, m_editsSending = 0;  // playlist changes the account has; see Playlists::edits()
    bool m_uploading = false;
    bool m_busy = false, m_syncing = false, m_discoverable = false, m_showPlaylists = false, m_syncPlaylists = true,
         m_listeningPublic = false, m_showCounts = true;
    QString m_topArtists = QStringLiteral("friends");
};
