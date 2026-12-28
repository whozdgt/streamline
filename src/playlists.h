#pragma once
#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVector>

class Library;

// Playlists, saved as JSON per profile (guest = playlists.json, signed in = playlists-<id>.json). Playlists made while
// signed out join an account only when the person who signs in says they're theirs (Account::joinHere).
class Playlists : public QObject {
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
public:
    explicit Playlists(Library *lib, QObject *parent = nullptr);
    int revision() const { return m_rev; }
    int count() const { return int(m_pls.size()); }
    int edits() const { return m_edits; }          // goes up with every change made here (not with ones that arrive by sync)

    Q_INVOKABLE QVariantList list() const;
    Q_INVOKABLE QString create(const QString &name);
    Q_INVOKABLE QString createWith(const QString &name, const QStringList &paths);   // new playlist holding these songs
    Q_INVOKABLE void rename(const QString &id, const QString &name);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE void addTrack(const QString &id, const QString &path);
    Q_INVOKABLE void removeTrack(const QString &id, const QString &path);
    Q_INVOKABLE bool isShared(const QString &id) const;
    Q_INVOKABLE void setShared(const QString &id, bool shared);      // shown on your public profile
    Q_INVOKABLE QStringList paths(const QString &id) const;
    Q_INVOKABLE QVariantList suggest(const QString &query, int limit) const;

    // used by sign-in / sync
    QVariantList snapshot() const;
    void applyRemote(const QString &id, const QString &name, qint64 updatedMs, const QVariantList &tracks, bool shared = false);
    QStringList takeDeleted();
    void useProfile(const QString &id);
    QStringList waiting() const;                   // made while signed out: {"2 playlists"}, or nothing
    void join();                                   // move those to the profile in use
    void forget(const QString &id);                // remove a profile's playlists from this device

signals:
    void revisionChanged();

private:
    void reresolve();      // find local songs for playlist entries that arrived before the music was scanned
    struct Item { QString path, title, artist, album; };
    struct Pl { QString id, name; qint64 updated = 0; QVector<Item> items; bool shared = false; };
    Pl *find(const QString &id);
    QString filePath(const QString &profile) const;
    void load();
    static void read(const QString &file, QVector<Pl> &pls, QStringList &deleted);
    void save();
    static void write(const QString &file, const QVector<Pl> &pls, const QStringList &deleted);
    QVector<Pl> guests() const;                    // the signed-out playlists that aren't in this profile already
    void changed() { save(); ++m_rev; ++m_edits; emit revisionChanged(); }

    Library *m_lib;
    QVector<Pl> m_pls;
    QStringList m_deleted;
    QString m_profile;
    int m_rev = 0, m_edits = 0;
};
