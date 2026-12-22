#pragma once
#include <QByteArray>
#include <QImage>
#include <QQmlNetworkAccessManagerFactory>
#include <QSize>
#include <QString>

class QIODevice;

// Pictures that come from somewhere else (other people's profiles, music servers, song files) are opened only if they
// really start like a PNG, JPEG, GIF, WebP or BMP, whatever they are called. Left to itself, Qt works out a file's kind
// from what's inside it, so an SVG drawing named "avatar.png" would be drawn too, and a small one can be made to take
// hours to draw and hold up every other picture meanwhile.
namespace pictures {
// "png", "jpeg", "gif", "webp" or "bmp"; empty for anything else
QByteArray kind(const QByteArray &start);
// one of those, and not of an absurd size
bool safe(const QByteArray &data);
// null if it isn't one of those. A bigger picture is shrunk to fit `target` as it is read.
QImage read(QIODevice *from, const QSize &target = QSize());
QImage read(const QByteArray &data, const QSize &target = QSize());
QImage readFile(const QString &path, const QSize &target = QSize());

// A note's photo, as Notes::addPhoto names it ("3f2a9c1e-m1x2y3z4.jpg"). The names also come back from the account, so
// anything else is turned down: "../todos.json" would be a file outside the photos' folder.
bool notePhotoName(const QString &name);
}

// Everything the interface itself loads from the internet is a picture (profile pictures and banners): this hands over
// only safe ones, and gives the rest back as an error, so the page shows its usual stand-in.
class PictureNetwork : public QQmlNetworkAccessManagerFactory {
public:
    QNetworkAccessManager *create(QObject *parent) override;      // (called from Qt's picture thread as well)
};
