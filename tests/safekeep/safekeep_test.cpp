#include <QString>
#include <cstdio>

#include "safekeep.h"

static int failures = 0;
static void check(bool ok, const char *what)
{
    std::printf("%s %s\n", ok ? "  ok  " : " FAIL ", what);
    if (!ok) ++failures;
}

int main()
{
    const QString key = QStringLiteral("ref-abcdefghijklmnop");
    const QString sealed = safekeep::seal(key);
    check(safekeep::unseal(sealed) == key, "a key comes back as it went in");
    check(safekeep::unseal(key) == key, "a key saved before sealing still works");
    check(safekeep::seal(QString()).isEmpty() && safekeep::unseal(QString()).isEmpty(), "no key stays no key");
#ifdef Q_OS_WIN
    check(sealed.startsWith(QStringLiteral("dpapi:")) && !sealed.contains(key), "what's saved doesn't show the key");
    QString damaged = sealed;
    damaged[damaged.size() / 2] = damaged[damaged.size() / 2] == QLatin1Char('A') ? QLatin1Char('B') : QLatin1Char('A');
    check(safekeep::unseal(damaged).isEmpty(), "a damaged one gives nothing");
    check(safekeep::unseal(QStringLiteral("dpapi:")).isEmpty(), "and so does an empty one");
#endif
    std::printf("%s\n", failures ? "FAILED" : "all passed");
    return failures ? 1 : 0;
}
