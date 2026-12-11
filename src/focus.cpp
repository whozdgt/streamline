#include "focus.h"

#include <QGuiApplication>

#ifdef Q_OS_ANDROID
#include <QJniEnvironment>
#include <QJniObject>
namespace {
const char *const kClass = "io/github/whozdgt/streamline/Focus";
QJniObject context() { return QNativeInterface::QAndroidApplication::context(); }
}
#endif

FocusMode::FocusMode(QObject *parent) : QObject(parent)
{
#ifdef Q_OS_ANDROID
    // back from Settings: Do Not Disturb may have been allowed meanwhile
    connect(qApp, &QGuiApplication::applicationStateChanged, this, [this](Qt::ApplicationState s) {
        if (s == Qt::ApplicationActive) recheck();
    });
    recheck();
#endif
}

bool FocusMode::supported() const
{
#ifdef Q_OS_ANDROID
    return true;
#else
    return qEnvironmentVariableIsSet("STREAMLINE_FOCUS_DEMO");         // CI pictures of the phone's focus screen
#endif
}

void FocusMode::recheck()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return;
    const bool q = QJniObject::callStaticMethod<jboolean>(kClass, "quietAllowed", "(Landroid/content/Context;)Z", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
    if (q != m_quiet) { m_quiet = q; emit changed(); }
#endif
}

void FocusMode::start(bool quiet)
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "start", "(Landroid/content/Context;Z)V", ctx.object(), jboolean(quiet));
    QJniEnvironment env;
    env.checkAndClearExceptions();
#else
    Q_UNUSED(quiet);
#endif
}

void FocusMode::stop()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "stop", "(Landroid/content/Context;)V", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}

bool FocusMode::pinned() const
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return false;
    const bool p = QJniObject::callStaticMethod<jboolean>(kClass, "pinned", "(Landroid/content/Context;)Z", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
    return p;
#else
    return false;
#endif
}

void FocusMode::askQuiet()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "askQuiet", "(Landroid/content/Context;)V", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}

void FocusMode::emergency()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "emergency", "(Landroid/content/Context;)V", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}

QString FocusMode::camera(const QString &path)
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return QStringLiteral("none");
    const QJniObject r = QJniObject::callStaticObjectMethod(kClass, "camera", "(Landroid/content/Context;Ljava/lang/String;)Ljava/lang/String;",
                                                            ctx.object(), QJniObject::fromString(path).object<jstring>());
    QJniEnvironment env;
    if (env.checkAndClearExceptions()) return QStringLiteral("none");
    return r.toString();
#else
    Q_UNUSED(path);
    return QStringLiteral("none");
#endif
}

void FocusMode::repin()
{
#ifdef Q_OS_ANDROID
    const QJniObject ctx = context();
    if (!ctx.isValid()) return;
    QJniObject::callStaticMethod<void>(kClass, "repin", "(Landroid/content/Context;)V", ctx.object());
    QJniEnvironment env;
    env.checkAndClearExceptions();
#endif
}
