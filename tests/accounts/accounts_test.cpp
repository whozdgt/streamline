// Signing in and out, and two people sharing one device. See CMakeLists.txt.
#include <QDir>
#include <QDirIterator>
#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QImage>
#include <QSettings>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <clocale>
#include <cstdio>
#include <memory>
#include <sys/stat.h>

#include "account.h"
#include "fakeserver.h"
#include "flashcards.h"
#include "library.h"
#include "notes.h"
#include "player.h"
#include "playlists.h"
#include "playstats.h"
#include "points.h"
#include "safekeep.h"
#include "todos.h"

static int failures = 0;
static void check(bool ok, const QString &what)
{
    std::printf("%s %s\n", ok ? "  ok  " : " FAIL ", qPrintable(what));
    std::fflush(stdout);
    if (!ok) ++failures;
}
static bool until(const std::function<bool()> &cond, int ms = 15000)
{
    QElapsedTimer t;
    t.start();
    while (t.elapsed() < ms) {
        if (cond()) return true;
        QCoreApplication::processEvents(QEventLoop::AllEvents, 20);
        QCoreApplication::sendPostedEvents(nullptr, QEvent::DeferredDelete);
    }
    return cond();
}
static void settle(int ms) { until([] { return false; }, ms); }

static QString dataDir() { return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation); }
static void put(const QString &name, const QByteArray &text)
{
    QDir().mkpath(dataDir());
    QFile f(dataDir() + '/' + name);
    if (f.open(QIODevice::WriteOnly)) f.write(text);
}
// Every file the app keeps on the device whose name or contents mention this.
static QStringList filesWith(const QString &what)
{
    QStringList out;
    for (const QString &root : {dataDir(), QFileInfo(QSettings().fileName()).absolutePath(), QStandardPaths::writableLocation(QStandardPaths::CacheLocation)}) {
        QDirIterator it(root, QDir::Files | QDir::Hidden, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString p = it.next();
            QFile f(p);
            if (p.contains(what) || (f.open(QIODevice::ReadOnly) && f.readAll().contains(what.toUtf8()))) out << p.mid(root.size() + 1);
        }
    }
    return out;
}
static void wipe()
{
    QSettings().clear();
    QSettings().sync();
    QDir(dataDir()).removeRecursively();
    QDir(QStandardPaths::writableLocation(QStandardPaths::CacheLocation)).removeRecursively();
}

// The parts of the app that belong to a person, put together as main.cpp does. Making another one is a restart.
struct App {
    Library library;
    Player player{&library, false, false};
    Playlists playlists{&library};
    Account account{&playlists};
    Todos todos{&account};
    PlayStats stats{&player, &library, &account};
    Flashcards cards;
    Points points{&todos, &cards};
    Notes notes;
    App()
    {
        points.setAccount(&account);
        notes.setAccount(&account);
    }
    QString note(const QString &title)
    {
        const QString id = notes.create(QString());
        notes.update(id, title, QStringLiteral("body of ") + title);
        return id;
    }
    QStringList todoTitles() const
    {
        QStringList out;
        for (const QVariant &v : todos.open("all", "manual", QString(), QString())) out << v.toMap().value("title").toString();
        out.sort();
        return out;
    }
    QStringList playlistNames() const
    {
        QStringList out;
        for (const QVariant &v : playlists.list()) out << v.toMap().value("name").toString();
        out.sort();
        return out;
    }
    QStringList noteTitles() const
    {
        QStringList out;
        for (const QVariant &v : notes.list(QString())) out << v.toMap().value("title").toString();
        out.sort();
        return out;
    }
    bool nothingShown() const
    {
        return todoTitles().isEmpty() && playlistNames().isEmpty() && noteTitles().isEmpty() && stats.total() == 0 && points.lifetime() == 0 && points.found() == 0;
    }
    bool signIn(const QString &name)
    {
        account.signIn(name, name + "-password");
        return until([&] { return account.signedIn() && !account.busy(); });
    }
    // Everything here that isn't on the server yet, sent now.
    void saveAll()
    {
        todos.syncNow(); account.syncNow(); stats.syncNow(); notes.syncNow(); points.syncNow();
        settle(5500);                       // the longest wait before something sends itself is four seconds
    }
};

static QByteArray plays(const QString &artist, int n)
{
    QByteArray out;
    for (int i = 0; i < n; ++i) out += QByteArray::number(QDateTime::currentSecsSinceEpoch() - 1000 + i) + '\t' + artist.toUtf8() + '\n';
    return out;
}

int main(int argc, char **argv)
{
    QTemporaryDir home;
    qputenv("HOME", home.path().toUtf8());
    qputenv("XDG_DATA_HOME", (home.path() + "/data").toUtf8());
    qputenv("XDG_CONFIG_HOME", (home.path() + "/config").toUtf8());
    qputenv("XDG_CACHE_HOME", (home.path() + "/cache").toUtf8());
    for (const char *p : {"http_proxy", "https_proxy", "HTTP_PROXY", "HTTPS_PROXY", "all_proxy", "ALL_PROXY"}) qunsetenv(p);
    qputenv("STREAMLINE_CRATE", "pebble");
    QGuiApplication app(argc, argv);
    std::setlocale(LC_NUMERIC, "C");
    QGuiApplication::setApplicationName("streamline");
    QGuiApplication::setOrganizationName("streamline");

    FakeServer server;
    if (!server.listen()) { std::printf("couldn't start the pretend server\n"); return 2; }
    server.addUser("ann", "ann-password");
    server.addUser("bob", "bob-password");
    const QString ann = server.uid("ann"), bob = server.uid("bob");

    std::printf("\n1. Ann signs in, does things and signs out; then Bob signs in on the same device\n");
    {
        App a;
        check(a.signIn("ann"), "Ann signs in");
        check(a.account.joinOffer().isEmpty(), "nothing to ask about on a clean device");
        a.todos.add("Ann secret todo", "all", "amber");
        const QString done = a.todos.add("Ann finished todo", "all", "amber");
        a.todos.toggle(done);
        const QString note = a.note("Ann secret note");
        QImage(8, 8, QImage::Format_RGB32).save(home.path() + "/pic.png");
        check(a.notes.addPhoto(note, home.path() + "/pic.png"), "Ann adds a photo to her note");
        a.playlists.create("Ann secret playlist");
        a.points.openCrate(true);
        a.account.signOut();
        put(QStringLiteral("plays-%1.log").arg(ann), plays("Ann Artist", 7));       // seven plays, as the player would have written them
        check(a.signIn("ann"), "Ann signs out and in again");
        a.saveAll();
        const QString on = server.all("ann");
        for (const char *t : {"Ann secret todo", "Ann finished todo", "Ann secret note", "Ann secret playlist", "Ann Artist", "pebble", "file note-photos"})
            check(on.contains(QLatin1String(t)), QStringLiteral("on her account: %1").arg(QLatin1String(t)));
        check(a.stats.total() == 7 && a.points.found() == 1 && a.points.lifetime() > 0, "her plays, pet and points are showing");

        a.account.signOut();
        check(!a.account.signedIn() && a.nothingShown(), "signed out: nothing of hers is showing");
        check(a.points.freeCrates() == 0, "and signing out doesn't hand out another free crate");
        check(until([&] { return server.openSessions("ann") == 0; }), "her session is over on the server too");
        check(a.notes.get(note).isEmpty(), "her note can't be opened by its id either");

        check(a.signIn("bob"), "Bob signs in");
        check(a.account.joinOffer().isEmpty(), "nothing of Ann's is offered to him");
        a.saveAll();
        check(!server.all("bob").contains("Ann") && !server.all("bob").contains("pebble"), "nothing of Ann's reached Bob's account");
        check(a.nothingShown(), "and none of it is showing");
        check(a.points.freeCrates() == 1, "Bob's new account has its welcome crate");
        check(server.refused == 0, "nothing was even tried");
        a.todos.add("Bob todo", "all", "amber");
        a.saveAll();
        a.account.signOut();

        check(a.signIn("ann"), "Ann comes back");
        check(a.todoTitles() == QStringList{"Ann secret todo"} && a.playlistNames() == QStringList{"Ann secret playlist"}
              && a.noteTitles() == QStringList{"Ann secret note"} && a.stats.total() == 7 && a.points.found() == 1, "everything of hers is back straight away");
        a.saveAll();
        check(!server.all("ann").contains("Bob") && server.all("ann").count("Ann secret todo") == 1, "nothing of Bob's in her account, nothing doubled");
        check(a.stats.total() == 7, "her plays aren't counted twice");
        a.account.signOut();
    }
    check(server.openSessions("ann") == 0, "closing the app straight after signing out still ends her session");

    std::printf("\n2. Things made while signed out are only added when you say they're yours\n");
    {
        App a;
        a.todos.add("Guest todo", "all", "amber");
        a.todos.toggle(a.todos.add("Guest finished", "all", "amber"));
        a.note("Guest note");
        a.playlists.create("Guest playlist");
        const int points = a.points.total();
        put("plays.log", plays("Guest Artist", 3));
        check(a.signIn("bob"), "Bob signs in");
        const QString offer = a.account.joinOffer();
        check(offer == QStringLiteral("1 playlist, 2 to-dos, 3 song plays, %1 points and 1 note").arg(points), "he's asked about: " + offer);
        check(!a.todoTitles().contains("Guest todo"), "they aren't mixed in while he's asked");
        a.saveAll();
        check(!server.all("bob").contains("Guest"), "and not sent");
        a.account.joinHere(false);
        a.saveAll();
        check(a.account.joinOffer().isEmpty() && !server.all("bob").contains("Guest"), "“leave it here”: still not sent");
        a.account.signOut();
        check(a.todoTitles() == QStringList{"Guest todo"} && a.noteTitles() == QStringList{"Guest note"} && a.playlistNames() == QStringList{"Guest playlist"}
              && a.points.total() == points, "signed out: they're there again");
    }
    {
        App a;
        check(a.signIn("bob") && !a.account.joinOffer().isEmpty(), "next time he's asked again");
    }
    {
        App a;                              // closed without answering
        check(until([&] { return !a.account.joinOffer().isEmpty(); }), "closed without answering: asked when the app opens again");
        until([&] { return !a.account.busy(); });
        const int had = a.points.total(), guest = QJsonDocument::fromJson([] { QFile f(dataDir() + "/points.json"); f.open(QIODevice::ReadOnly); return f.readAll(); }()).object().value("total").toInt();
        a.account.joinHere(true);
        a.saveAll();
        const QString on = server.all("bob");
        for (const char *t : {"Guest todo", "Guest finished", "Guest note", "Guest playlist", "Guest Artist"})
            check(on.contains(QLatin1String(t)), QStringLiteral("“add to my account”: %1 is on it").arg(QLatin1String(t)));
        check(guest > 0 && a.points.total() == had + guest, QStringLiteral("points add up: %1 + %2").arg(had).arg(guest));
        a.account.signOut();
        check(a.nothingShown(), "they moved: nothing is left on the device for the next person");
    }

    std::printf("\n3. Sign out and remove my data\n");
    {
        App a;
        check(a.signIn("ann"), "Ann signs in");
        a.saveAll();
        a.todos.add("Ann last minute", "all", "amber");
        a.note("Ann last note");
        a.account.signOut(true);
        check(a.account.leaving() && a.account.signedIn(), "saving first");
        check(until([&] { return !a.account.signedIn(); }), "then signed out");
        check(server.all("ann").contains("Ann last minute") && server.all("ann").contains("Ann last note"), "the last changes made it to her account");
        check(filesWith(ann).isEmpty() && filesWith("Ann").isEmpty(), "nothing of hers is left in any file: " + (filesWith(ann) + filesWith("Ann")).join(", "));
        check(QDir(dataDir() + "/note-photos").entryList(QDir::Files).isEmpty(), "her photo is gone too");
        check(!filesWith(bob).isEmpty(), "Bob's things are still there");
        check(a.nothingShown(), "nothing is showing");
        check(until([&] { return server.openSessions("ann") == 0; }), "her session is over");
        check(a.signIn("ann"), "she signs in again");
        a.saveAll();
        check(a.todoTitles() == QStringList({"Ann last minute", "Ann secret todo"}) && a.stats.total() == 7 && a.points.found() == 1
              && a.playlistNames() == QStringList{"Ann secret playlist"}, "and gets everything back from her account");
    }

    std::printf("\n4. The same with no connection\n");
    {
        App a;
        until([&] { return !a.account.busy(); });
        a.saveAll();
        server.offline = true;
        a.todos.add("Ann offline todo", "all", "amber");
        a.account.signOut(true);
        check(until([&] { return !a.account.leaveUnsaved().isEmpty(); }, 25000), "it says what isn't saved: " + a.account.leaveUnsaved());
        check(a.account.leaveUnsaved().contains("1 to-do") && a.account.signedIn() && !filesWith(ann).isEmpty(), "nothing was removed, and she's still signed in");
        a.account.stay();
        check(a.account.leaveUnsaved().isEmpty() && a.todoTitles().contains("Ann offline todo"), "she stays");
        server.offline = false;
        a.account.signOut(true);
        check(until([&] { return !a.account.signedIn(); }, 25000) && server.all("ann").contains("Ann offline todo"), "back online it saves, then signs out");
        check(filesWith(ann).isEmpty(), "and removes everything");

        check(a.signIn("ann"), "she signs in again");
        a.saveAll();
        server.offline = true;
        a.todos.add("Ann lost todo", "all", "amber");
        a.account.signOut(true);
        until([&] { return !a.account.leaveUnsaved().isEmpty(); }, 25000);
        a.account.forgetAnyway();
        check(!a.account.signedIn() && filesWith(ann).isEmpty() && filesWith("Ann").isEmpty(), "“remove it anyway” does");
        check(server.openSessions("ann") == 1, "the server couldn't be told yet");
        server.offline = false;
        check(until([&] { return server.openSessions("ann") == 0; }, 20000), "it's told as soon as there's a connection");
    }

    std::printf("\n5. Signing out at an awkward moment\n");
    {
        server.lifetime = 1;                // the key has always just run out
        server.refreshDelay = 1500;
        App a;
        a.account.signIn("ann", "ann-password");
        until([&] { return a.account.signedIn(); });
        settle(200);                        // a new key is on its way now
        a.account.signOut();
        settle(4000);
        check(!a.account.signedIn() && !QSettings().contains("account/refresh"), "a new key arriving late doesn't sign her back in");
        check(server.openSessions("ann") == 0, "and it's ended on the server");
        server.refreshDelay = 0;
        a.account.signIn("ann", "ann-password");
        until([&] { return a.account.signedIn() && !a.account.busy(); });
        settle(1200);
        a.account.signOut();
        check(until([&] { return server.openSessions("ann") == 0; }), "signing out with a key that has run out ends the session too");
        server.lifetime = 3600;

        check(a.signIn("ann"), "Ann signs in");
        a.saveAll();
        server.notesDelay = 2500;
        const QString id = a.note("Ann slow note");
        settle(3600);                       // it's being saved
        a.notes.update(id, "Ann slow note", "changed while it was being saved");
        settle(9000);
        check(server.all("ann").contains("changed while it was being saved"), "a note changed while it was being saved is saved again");
        server.notesDelay = 0;

        // out, and straight in as someone else, with answers for the first still coming
        a.todos.add("Ann racing todo", "all", "amber");
        a.todos.syncNow(); a.account.syncNow(); a.notes.syncNow(); a.points.syncNow(); a.stats.syncNow();
        a.account.signOut();
        check(a.signIn("bob"), "out, and Bob straight in");
        a.saveAll();
        check(a.account.username() == "bob" && !a.todoTitles().join(' ').contains("Ann") && !server.all("bob").contains("Ann"), "late answers for Ann change nothing of Bob's");
        check(server.refused == 0, "and nothing was sent to the wrong account");
        a.account.signOut();
    }

    std::printf("\n6. Updating from 0.9.12, where everyone shared the same files\n");
    wipe();
    {
        const QByteArray device(32, 'a');
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        put("todos.json", QJsonDocument(QJsonObject{{"uid", bob}, {"cursor", "2026-01-01T00:00:00+00:00"}, {"todos", QJsonArray{
            QJsonObject{{"id", "old-1"}, {"title", "Bob old todo"}, {"status", "todo"}, {"color", "amber"}, {"updated", double(now)}}}}, {"dirty", QJsonArray{"old-1"}}}).toJson());
        put("plays.log", plays("Bob Old Artist", 4));
        put("plays.device", device);
        put("points.json", QJsonDocument(QJsonObject{{"owner", bob}, {"total", 900}, {"lifetime", 900}, {"levelSeen", 4}, {"updated", double(now)}, {"pets", QJsonObject{{"inky", 2}}}}).toJson());
        const QByteArray pl = QJsonDocument(QJsonObject{{"playlists", QJsonArray{QJsonObject{{"id", "11111111-1111-1111-1111-111111111111"}, {"name", "Bob old playlist"}, {"updated", double(now)}, {"tracks", QJsonArray()}}}}}).toJson();
        put("playlists.json", pl);                                       // 0.9.12 left a copy here
        put(QStringLiteral("playlists-%1.json").arg(bob), pl);
        server.tables["play_counts"].removeIf([&](const QJsonObject &r) { return r.value("user_id").toString() == bob; });
        server.tables["study_progress"].removeIf([&](const QJsonObject &r) { return r.value("user_id").toString() == bob; });
        // Bob was signed in when he updated
        const QString refresh = "ref-old";
        server.sessions.insert("acc-old", {bob, refresh, true});
        QSettings st;
        st.setValue("account/refresh", refresh); st.setValue("account/uid", bob); st.setValue("account/username", "bob");
        st.sync();
        App a;
        check(a.account.signedIn() && a.todoTitles() == QStringList{"Bob old todo"} && a.stats.total() == 4 && a.points.total() == 900 && a.points.found() == 1, "everything is still his");
        until([&] { return !a.account.busy(); });
        check(a.account.joinOffer().isEmpty(), "and he isn't asked about his own things: " + a.account.joinOffer());
        a.saveAll();
        const QString on = server.all("bob");
        check(on.contains("Bob old todo") && on.contains("Bob old playlist") && on.contains(QString::fromLatin1(device)), "it's all on his account, under the same device");
        a.account.signOut();
        check(a.signIn("ann"), "Ann signs in on it");
        a.saveAll();
        check(!server.all("ann").contains("Bob") && !server.all("ann").contains("inky") && a.points.total() != 900, "nothing of Bob's reaches her account");
        a.account.signOut();
        check(a.signIn("bob"), "Bob signs in");
        a.saveAll();
        a.account.signOut(true);
        check(until([&] { return !a.account.signedIn(); }, 25000), "he signs out and removes his data");
        check(filesWith(bob).isEmpty() && filesWith("Bob").isEmpty(), "the old copies are gone as well: " + (filesWith(bob) + filesWith("Bob")).join(", "));
    }

    wipe();
    {
        // and someone whose points never reached their account: 0.9.12 hadn't put a name on them yet
        put("points.json", QJsonDocument(QJsonObject{{"total", 70}, {"lifetime", 70}, {"levelSeen", 1}, {"updated", double(QDateTime::currentMSecsSinceEpoch())}}).toJson());
        server.tables["study_progress"].removeIf([&](const QJsonObject &r) { return r.value("user_id").toString() == bob; });
        server.sessions.insert("acc-old2", {bob, "ref-old2", true});
        QSettings st;
        st.setValue("account/refresh", "ref-old2"); st.setValue("account/uid", bob); st.setValue("account/username", "bob");
        st.sync();
        App a;
        a.saveAll();
        check(a.points.total() == 70 && a.account.joinOffer().isEmpty() && server.all("bob").contains("\"total\":70"), "points from before their first sync are his, without asking");
        a.account.signOut();
        check(a.points.total() == 0 && a.points.freeCrates() == 0, "and hidden when he signs out");
    }

    std::printf("\n7. Deleting an account\n");
    {
        App a;
        a.account.signUp("cat", "cat-password");
        check(until([&] { return a.account.signedIn() && !a.account.busy(); }), "Cat makes an account");
        const QString cat = server.uid("cat");
        a.todos.add("Cat todo", "all", "amber");
        const QString note = a.note("Cat note");
        a.notes.addPhoto(note, home.path() + "/pic.png");
        a.saveAll();
        check(server.all("cat").contains("Cat todo"), "and uses it");
        a.account.deleteAccount();
        check(until([&] { return !a.account.signedIn(); }), "then deletes it");
        bool left = server.users.contains("cat");
        for (const auto &rows : std::as_const(server.tables)) for (const QJsonObject &r : rows) left = left || QJsonDocument(r).toJson().contains(cat.toUtf8());
        for (const QString &f : std::as_const(server.files)) left = left || f.contains(cat);
        check(!left, "the server has nothing left");
        check(filesWith(cat).isEmpty() && filesWith("Cat").isEmpty() && QDir(dataDir() + "/note-photos").entryList(QDir::Files).size() <= 1, "and neither has the device");
    }

    std::printf("\n8. Files only their owner can open\n");
    {
        wipe();
        QDir().mkpath(dataDir());
        QSettings().setValue("x", 1);
        QSettings().sync();
        const QString conf = QSettings().fileName();
        chmod(qPrintable(QFileInfo(conf).absolutePath()), 0755);
        chmod(qPrintable(conf), 0644);
        chmod(qPrintable(home.path() + "/config"), 0755);
        safekeep::lockFolders();
        const auto mode = [](const QString &p) { struct stat s{}; return stat(qPrintable(p), &s) == 0 ? int(s.st_mode & 0777) : -1; };
        check(mode(dataDir()) == 0700 && mode(QFileInfo(conf).absolutePath()) == 0700 && mode(conf) == 0600, "the app's folders and its settings file are locked");
        check(mode(home.path() + "/config") == 0755, "folders it shares with other apps are left alone");
        QSettings().setValue("x", 2);
        QSettings().sync();
        check(mode(conf) == 0600, "the settings file stays locked when it's saved again");
        check(safekeep::unseal(safekeep::seal("ref-123")) == "ref-123" && safekeep::unseal("ref-123") == "ref-123", "a key comes back as it went in");
    }

    std::printf("\n%s\n", failures ? qPrintable(QStringLiteral("%1 FAILED").arg(failures)) : "all passed");
    return failures ? 1 : 0;
}
