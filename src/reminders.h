#pragma once
#include <QObject>
#include <QTimer>

class QQmlPropertyMap;
class Todos;

// Phones: the to-do reminders and the two home-screen widgets (android/src/.../Reminders.java, TodoWidget.java,
// NowPlayingWidget.java). Whenever the to-dos or the reminder settings change, the open to-dos and the settings are
// handed to Android, which keeps them so the reminders and the widget work while the app is closed. A to-do ticked
// off on the widget is collected here and ticked off in the list.
// Settings: remindMorning / remindMorningAt (minutes after midnight), remindEvening / remindEveningAt.
class Reminders : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool supported READ supported CONSTANT)              // only phones (Android) have them
    Q_PROPERTY(bool allowed READ allowed NOTIFY allowedChanged)     // may the app show notifications?
    Q_PROPERTY(bool batteryRestricted READ batteryRestricted NOTIFY allowedChanged)   // may battery saving hold reminders back?
    Q_PROPERTY(bool hasAutostart READ hasAutostart CONSTANT)        // Xiaomi, Redmi, POCO: an Autostart switch too
public:
    Reminders(Todos *todos, QQmlPropertyMap *settings, QObject *parent = nullptr);
    ~Reminders() override;
    bool supported() const;
    bool allowed() const { return m_allowed; }
    bool batteryRestricted() const { return m_battery; }
    bool hasAutostart() const;
    Q_INVOKABLE void askBattery();                                  // "let Streamline run in the background?"
    Q_INVOKABLE void askAutostart();                                // the phone maker's Autostart list
    Q_INVOKABLE void ask();                                         // Android's "allow notifications?" question
    Q_INVOKABLE QString timeLabel(int minutes) const;               // 450 -> "07:30"
    Q_INVOKABLE void pullTicks();
    Q_INVOKABLE void sample();                                      // show the morning summary now, to see how it looks                                   // collect what was ticked on the widget

signals:
    void allowedChanged();

private:
    void schedule();
    void push();
    void recheck();

    Todos *m_todos;
    QQmlPropertyMap *m_settings;
    QTimer m_delay;
    bool m_allowed = true;
    bool m_battery = false;
};
