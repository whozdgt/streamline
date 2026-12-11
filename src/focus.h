#pragma once
#include <QObject>

// Focus mode's phone side (Focus.java): screen pinning, Do Not Disturb and an emergency call. Elsewhere it's just a timer.
class FocusMode : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool supported READ supported CONSTANT)          // can it pin the screen here (Android)?
    Q_PROPERTY(bool quietAllowed READ quietAllowed NOTIFY changed)
public:
    explicit FocusMode(QObject *parent = nullptr);
    bool supported() const;
    bool quietAllowed() const { return m_quiet; }

    Q_INVOKABLE void start(bool quiet);
    Q_INVOKABLE void stop();
    Q_INVOKABLE bool pinned() const;
    Q_INVOKABLE void askQuiet();
    Q_INVOKABLE void emergency();
    Q_INVOKABLE void recheck();
    // a photo for the session's notes: "ok", "permission" (asked; try again) or "none"
    Q_INVOKABLE QString camera(const QString &path);
    Q_INVOKABLE void repin();

signals:
    void changed();

private:
    bool m_quiet = false;
};
