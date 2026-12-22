// A profile picture that isn't what its name says must not be opened, and must not hold up anyone else's.
// Run with --unchecked to see what happens without the check.
#include <QBuffer>
#include <QElapsedTimer>
#include <QGuiApplication>
#include <QImage>
#include <QImageReader>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTcpServer>
#include <QTcpSocket>
#include <QThread>
#include <QTimer>
#include <cstdio>

#include "pictures.h"

static int failed = 0;
static void check(bool ok, const char *what)
{
    std::printf("%s  %s\n", ok ? "ok  " : "FAIL", what);
    std::fflush(stdout);
    if (!ok) ++failed;
}

static QByteArray made(const char *format, QSize s = QSize(64, 64))
{
    QImage img(s, QImage::Format_RGB32);
    img.fill(Qt::red);
    QByteArray d;
    QBuffer b(&d);
    b.open(QIODevice::WriteOnly);
    img.save(&b, format);
    return d;
}

// a small drawing; more `levels` make it take ten times as long each
static QByteArray drawing(int levels)
{
    QByteArray s = "<svg xmlns=\"http://www.w3.org/2000/svg\" xmlns:xlink=\"http://www.w3.org/1999/xlink\" width=\"64\" height=\"64\">"
                   "<defs><g id=\"a0\"><rect width=\"9\" height=\"9\" fill=\"#f00\"/></g>";
    for (int i = 1; i < levels; ++i) {
        s += "<g id=\"a" + QByteArray::number(i) + "\">";
        for (int k = 0; k < 10; ++k) s += "<use xlink:href=\"#a" + QByteArray::number(i - 1) + "\"/>";
        s += "</g>";
    }
    return s + "</defs><use xlink:href=\"#a" + QByteArray::number(levels - 1) + "\"/></svg>";
}

// two frames, 1 x 1, 0.1 s each, round and round
static QByteArray gif(int w = 1, int h = 1)
{
    const auto two = [](int v) { return QByteArray(1, char(v & 0xff)) + QByteArray(1, char(v >> 8)); };
    QByteArray d = "GIF89a" + two(w) + two(h) + QByteArray::fromHex("800000ff0000ffffff") + QByteArray::fromHex("21ff0b4e45545343415045322e300301000000");
    for (int i = 0; i < 2; ++i) d += QByteArray::fromHex("21f904000a000000") + QByteArray::fromHex("2c00000000010001000002024401") + QByteArray(1, '\0');
    return d + ";";
}

class Site : public QTcpServer {
public:
    QHash<QByteArray, QByteArray> files;
protected:
    void incomingConnection(qintptr h) override
    {
        auto *s = new QTcpSocket(this);
        s->setSocketDescriptor(h);
        connect(s, &QTcpSocket::readyRead, this, [this, s]() {
            const QByteArray path = s->readAll().split(' ').value(1);
            if (path.startsWith("/slow")) return;      // never answers
            const QByteArray body = files.value(path);
            s->write((files.contains(path) ? "HTTP/1.1 200 OK" : "HTTP/1.1 404 Not Found") + QByteArray("\r\nContent-Type: image/png\r\nConnection: close\r\nContent-Length: ")
                     + QByteArray::number(body.size()) + "\r\n\r\n" + body);
            s->disconnectFromHost();
        });
    }
};

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    const bool unchecked = app.arguments().contains(QStringLiteral("--unchecked"));
    std::printf("Qt %s, reads:", qVersion());
    for (const QByteArray &f : QImageReader::supportedImageFormats()) std::printf(" %s", f.constData());
    std::printf("\n");

    // kinds
    check(pictures::kind(made("PNG")) == "png" && pictures::safe(made("PNG")), "a PNG is a picture");
    check(pictures::kind(made("JPEG")) == "jpeg" && pictures::safe(made("JPEG")), "a JPEG is a picture");
    check(pictures::kind(gif()) == "gif" && pictures::safe(gif()), "a GIF is a picture");
    check(!pictures::safe(drawing(2)), "an SVG drawing isn't");
    check(!pictures::safe("<?xml version=\"1.0\"?>" + drawing(2)), "nor with an XML line first");
    check(!pictures::safe("\n\n " + drawing(2)), "nor with space first");
    check(!pictures::safe(QByteArray()) && !pictures::safe("hello") && !pictures::safe("\x89PNG\r\n\x1a\n"), "nor nothing, words, or a PNG cut short");
    check(!pictures::safe(gif(9000, 9000)), "nor an enormous GIF");
    check(pictures::read(drawing(9)).isNull(), "a cover that is a drawing isn't opened");
    check(pictures::read(made("PNG", QSize(800, 400)), QSize(100, 100)).size() == QSize(100, 50), "a big cover is shrunk to fit");
    check(pictures::read(made("JPEG", QSize(800, 400)), QSize(100, 100)).size() == QSize(100, 50), "a JPEG one too");

    // note photos
    check(pictures::notePhotoName(QStringLiteral("3f2a9c1e-m1x2y3z4.jpg")), "a photo name the app gives is fine");
    for (const char *bad : {"../todos.json", "3f2a9c1e-m1x2y3z4.jpg#/../../../x.bat", "3f2a9c1e-m1x2y3z4.jpg/../x.jpg", "..\\x.jpg", "",
                            "3f2a9c1e-m1x2y3z4.jpg\n", "3f2a9c1e-m1x2y3z4.exe", "C:3f2a9c1e-m1x2y3z4.jpg", "camera.jpg"})
        check(!pictures::notePhotoName(QString::fromLatin1(bad)), qPrintable(QStringLiteral("not a photo name: \"%1\"").arg(QString::fromLatin1(bad).replace('\n', QLatin1String("\\n")))));

    // on screen: a drawing named .png beside a friend's real picture and a moving banner
    Site site;
    site.listen(QHostAddress::LocalHost);
    site.files = {{"/hostile.png", drawing(9)}, {"/friend.png", made("PNG")}, {"/banner.gif", gif()}, {"/fake.gif", drawing(3)}};
    PictureNetwork net;
    QQmlApplicationEngine engine;
    if (!unchecked) engine.setNetworkAccessManagerFactory(&net);
    const QByteArray at = "http://127.0.0.1:" + QByteArray::number(site.serverPort());
    engine.loadData(QByteArray(R"(import QtQuick
Window { width: 300; height: 100; visible: true
    property int a: h.status; property int b: f.status; property int c: g.status; property int d: k.status; property int m: missing.status; property int l: late.status
    property int turns: 0
    property string go: "@/slow1.png"
    Row {
        Image { id: h; width: 64; height: 64; asynchronous: true; cache: false; sourceSize.width: 256; source: "@/hostile.png" }
        Image { id: f; width: 64; height: 64; asynchronous: true; cache: false; sourceSize.width: 256; source: "@/friend.png" }
        AnimatedImage { id: g; width: 64; height: 64; cache: false; source: "@/banner.gif"; onCurrentFrameChanged: ++turns }
        AnimatedImage { id: k; width: 64; height: 64; cache: false; source: "@/fake.gif" }
        Image { id: late; width: 64; height: 64; asynchronous: true; cache: false; source: go }
        AnimatedImage { width: 64; height: 64; cache: false; source: "@/slow3.gif" }
        Image { id: missing; width: 64; height: 64; asynchronous: true; source: "@/gone.png" }
    }
})").replace("@", at));
    QObject *w = engine.rootObjects().value(0);
    if (!w) { std::printf("FAIL  the test window didn't load\n"); return 1; }
    const auto st = [w](const char *p) { return w->property(p).toInt(); };      // Image: 1 ready, 2 loading, 3 error
    QElapsedTimer t;
    t.start();
    while (t.elapsed() < 8000 && !(st("a") != 2 && st("b") != 2 && st("c") != 2 && st("d") != 2 && st("m") != 2 && st("turns") > 6))
        QCoreApplication::processEvents(QEventLoop::AllEvents | QEventLoop::WaitForMoreEvents, 50);
    std::printf("after %.1f s: hostile %d, friend %d, banner %d (%d frames), fake banner %d, missing %d\n", t.elapsed() / 1000.0,
                st("a"), st("b"), st("c"), st("turns"), st("d"), st("m"));
    check(st("a") == 3, "the drawing named .png is turned down");
    check(st("b") == 1, "the friend's picture shows");
    check(st("c") == 1 && st("turns") > 6, "the moving banner plays, more than once round");
    check(st("d") == 3, "the drawing named .gif is turned down");
    check(st("m") == 3, "a missing picture is an error, as before");

    // a picture given up on half way, and pictures still on their way when the app closes
    w->setProperty("go", QString::fromLatin1(at + "/friend.png"));
    t.restart();
    while (t.elapsed() < 4000 && st("l") != 1) QCoreApplication::processEvents(QEventLoop::AllEvents | QEventLoop::WaitForMoreEvents, 50);
    check(st("l") == 1, "giving up on one picture and asking for another works");
    w->setProperty("go", QString::fromLatin1(at + "/slow2.png"));
    t.restart();
    while (t.elapsed() < 300) QCoreApplication::processEvents(QEventLoop::AllEvents | QEventLoop::WaitForMoreEvents, 50);
    if (failed) std::printf("%d FAILED\n", failed);
    else std::printf("all fine\n");
    std::fflush(stdout);
    if (unchecked) std::_Exit(failed ? 1 : 0);      // (Qt would wait for the drawing to be finished)
    return failed ? 1 : 0;
}
