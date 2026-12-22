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

class Account;

// Notes: a title, the writing, an optional subject (a to-do subject, so it shares its colour) and photos (from the
// camera, scaled to 1600 px, kept beside notes.json). Saved to your account when you're signed in: the notes table and
// the note-photos storage folder (supabase/notes.sql). A note made while signed out joins the account you sign in to;
// signing out hides an account's notes on this device until you sign in again.
class Notes : public QObject {
    Q_OBJECT
    Q_PROPERTY(int revision READ revision NOTIFY changed)       // goes up with every change, for bindings
    Q_PROPERTY(int count READ count NOTIFY changed)
    Q_PROPERTY(QString syncNote READ syncNote NOTIFY changed)
public:
    explicit Notes(QObject *parent = nullptr);
    void setAccount(Account *account);
    int revision() const { return m_revision; }
    int count() const;
    QString syncNote() const { return m_syncNote; }

    // Newest first: { id, title, preview, subject, when, photos (count), firstPhoto (url) }. query matches title and text.
    Q_INVOKABLE QVariantList list(const QString &query) const;
    // { id, title, body, subject, when, photos: [{ name, url }] }; {} if there's no such note.
    Q_INVOKABLE QVariantMap get(const QString &id) const;
    Q_INVOKABLE QString create(const QString &subject);          // a new, empty note; returns its id
    Q_INVOKABLE void update(const QString &id, const QString &title, const QString &body);
    Q_INVOKABLE void setSubject(const QString &id, const QString &subject);
    Q_INVOKABLE void remove(const QString &id);
    Q_INVOKABLE bool isEmpty(const QString &id) const;           // nothing written and no photos
    // A picture file (from the camera or picked on a computer) added to the note: scaled down, saved as JPEG.
    Q_INVOKABLE bool addPhoto(const QString &id, const QString &file);
    Q_INVOKABLE void removePhoto(const QString &id, const QString &name);
    Q_INVOKABLE QString cameraFile() const;                      // where the camera writes its picture
    Q_INVOKABLE void syncNow();

signals:
    void changed();

private:
    QString owner() const;                     // whose notes show now ("" when signed out)
    QJsonObject *find(const QString &id);
    const QJsonObject *find(const QString &id) const;
    QString photoDir() const;
    QString photoFile(const QString &name) const;               // where a photo is kept; empty for a name the app wouldn't give
    QString photoUrl(const QString &name) const;
    void touch(QJsonObject &n);
    void load();
    void save();
    void pull();
    void push();
    void fetchPhotos(const QJsonObject &n);

    QList<QJsonObject> m_notes;                // { id, owner, title, body, subject, photos[], created, updated, deleted }
    Account *m_account = nullptr;
    QTimer m_pushTimer;
    QSet<QString> m_dirty;                     // ids not yet saved to the account
    QSet<QString> m_uploaded;                  // photo names already in storage
    QSet<QString> m_fetching;
    QString m_syncedUid, m_syncNote;
    bool m_pulling = false;
    int m_revision = 0;
};
