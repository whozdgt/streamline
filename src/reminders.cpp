#include "reminders.h"

#include <QColor>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlPropertyMap>
#include <QStringList>

#include "todos.h"

#ifdef Q_OS_ANDROID
#include <QJniEnvironment>
#include <QJniObject>
#include "android.h"

namespace {
const char *const kClass = "io/github/whozdgt/streamline/Reminders";
Reminders *g_reminders = nullptr;

// Reminders.java calls this when the widget ticks a to-do off while the app is running.
void JNICALL nativeTicked(JNIEnv *, jclass)
{
    if (!qApp || !g_reminders) return;
    QMetaObject::invokeMethod(g_reminders, "pullTicks", Qt::QueuedConnection);
}
} // namespace
#endif

Reminders::Reminders(Todos *todos, QQmlPropertyMap *settings, QObject *parent)
    : QObject(parent), m_todos(todos), m_settings(settings)
{
    m_delay.setSingleShot(true);
    m_delay.setInterval(700);
    connect(&m_delay, &QTimer::timeout, this, &Reminders::push);
#ifdef Q_OS_ANDROID
    g_reminders = this;
    static char name[] = "nativeTicked";
    static char sig[] = "()V";
    const JNINativeMethod methods[] = {{name, sig, reinterpret_cast<void *>(&nativeTicked)}};
    QJniEnvironment env;
    if (!env.registerNativeMethods(kClass, methods, 1)) qWarning("reminders: couldn't register the native method");
    connect(m_todos, &Todos::revisionChanged, this, &Reminders::schedule);
    connect(m_settings, &QQmlPropertyMap::valueChanged, this, [this](const QString &k) {
        if (k.startsWith(QLatin1String("remind")) || k == QLatin1String("accent") || k == QLatin1String("theme")) schedule();
    });
    // back in the app: what was ticked on the widget, whether notifications were allowed meanwhile, and today's
    // labels ("Today", "Overdue") may have moved on
    connect(qApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState s) {
        if (s != Qt::ApplicationActive) return;
        recheck();
        pullTicks();
        schedule();
    });
    recheck();
    pullTicks();
    push();                                         // at once: the widget learns the app is running
#endif
}

Reminders::~Reminders()
{
#ifdef Q_OS_ANDROID
    g_reminders = nullptr;
#endif
}

bool Reminders::supported() const
{
#ifdef Q_OS_ANDROID
    return true;
#else
    return qEnvironmentVariableIsSet("STREAMLINE_REMINDERS_DEMO");       // CI pictures of the phone's settings
#endif
}

void Reminders::ask()
{
#ifdef Q_OS_ANDROID
    android::askNotifications();
#endif
}

void Reminders::recheck()
{
#ifdef Q_OS_ANDROID
    const bool a = android::notificationsAllowed();
    bool b = false;
    const QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    if (ctx.isValid()) {
        b = QJniObject::callStaticMethod<jboolean>(kClass, "batteryRestricted", "(Landroid/content/Context;)Z", ctx.object());
        QJniEnvironment env;
        env.checkAndClearExceptions();
    }
    if (a != m_allowed || b != m_battery) { m_allowed = a; m_battery = b; emit allowedChanged(); }
#endif
}

QString Reminders::timeLabel(int minutes) const
{
    minutes = ((minutes % 1440) + 1440) % 1440;
    return QStringLiteral("%1:%2").arg(minutes / 60, 2, 10, QLatin1Char('0')).arg(minutes % 60, 2, 10, QLatin1Char('0'));
}

void Reminders::schedule() { m_delay.start(); }

void Reminders::sample()
{
#ifdef Q_OS_ANDROID
    push();                                         // with the latest to-dos
    if (!m_allowed) ask();
    const QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "sample", "(Landroid/content/Context;)V", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}

bool Reminders::hasAutostart() const
{
#ifdef Q_OS_ANDROID
    const bool h = QJniObject::callStaticMethod<jboolean>(kClass, "hasAutostart", "()Z");
    QJniEnvironment env;
    env.checkAndClearExceptions();
    return h;
#else
    return false;
#endif
}

void Reminders::askBattery()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "askBattery", "(Landroid/content/Context;)V", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}

void Reminders::askAutostart()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "askAutostart", "(Landroid/content/Context;)V", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}

void Reminders::pullTicks()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    if (!ctx.isValid()) return;
    const QString ids = QJniObject::callStaticObjectMethod(kClass, "takeTicked", "(Landroid/content/Context;)Ljava/lang/String;",
                                                           ctx.object()).toString();
    QJniEnvironment env;
    if (env.checkAndClearExceptions()) return;
    for (const QString &id : ids.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) m_todos->tickById(id);
#endif
}

void Reminders::push()
{
#ifdef Q_OS_ANDROID
    const auto col = [this](const char *k) { return m_settings->value(QLatin1String(k)).value<QColor>().name(); };
    const auto on = [this](const char *k, bool d) { const QVariant v = m_settings->value(QLatin1String(k)); return v.isValid() ? v.toBool() : d; };
    const auto at = [this](const char *k, int d) { const QVariant v = m_settings->value(QLatin1String(k)); return v.isValid() ? v.toInt() : d; };
    QJsonObject root;
    root.insert(QLatin1String("morning"), on("remindMorning", true));
    root.insert(QLatin1String("morningAt"), at("remindMorningAt", 450));
    root.insert(QLatin1String("evening"), on("remindEvening", true));
    root.insert(QLatin1String("eveningAt"), at("remindEveningAt", 1080));
    root.insert(QLatin1String("accent"), col("accent"));
    root.insert(QLatin1String("ground"), col("ground"));
    root.insert(QLatin1String("ink"), col("ink"));
    root.insert(QLatin1String("inkSoft"), col("inkSoft"));
    root.insert(QLatin1String("box"), col("boxFill"));
    root.insert(QLatin1String("round"), m_settings->value(QLatin1String("round")).toBool());
    QJsonArray list;
    const QVariantList colours = m_todos->colors();
    for (const QJsonObject &o : m_todos->upcoming(10)) {
        QString hex = QStringLiteral("#9AA0AE");
        for (const QVariant &c : colours)
            if (c.toMap().value(QStringLiteral("key")).toString() == o.value(QLatin1String("color")).toString())
                hex = c.toMap().value(QStringLiteral("hex")).toString();
        list.append(QJsonObject{
            {QStringLiteral("id"), o.value(QLatin1String("id"))},
            {QStringLiteral("t"), o.value(QLatin1String("title"))},
            {QStringLiteral("d"), o.value(QLatin1String("due")).toString()},
            {QStringLiteral("s"), o.value(QLatin1String("list")).toString()},
            {QStringLiteral("p"), Todos::effectivePriority(o)},
            {QStringLiteral("c"), hex}});
    }
    root.insert(QLatin1String("todos"), list);
    const QJniObject ctx = QNativeInterface::QAndroidApplication::context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "update", "(Landroid/content/Context;Ljava/lang/String;)V", ctx.object(),
        QJniObject::fromString(QString::fromUtf8(QJsonDocument(root).toJson(QJsonDocument::Compact))).object<jstring>());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}
