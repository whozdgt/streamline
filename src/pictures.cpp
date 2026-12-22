#include "pictures.h"

#include <QBuffer>
#include <QFile>
#include <QImageReader>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QPointer>
#include <QRegularExpression>
#include <algorithm>
#include <cstring>

namespace {
const qint64 kMaxDownload = 8LL * 1024 * 1024;      // the buckets allow 3 MB at most
const int kMaxSide = 12000;                         // as when you pick a picture yourself (account.cpp)
const int kMaxGifSide = 2000;                       // a GIF is drawn over and over; the app uploads 1200 x 600 at most

bool within(const QSize &s, int most) { return s.isValid() && !s.isEmpty() && s.width() <= most && s.height() <= most; }

// `start`: at least the first 16 bytes; `s`: the size Qt read from it
bool saneSize(const QSize &s, const QByteArray &kind, const QByteArray &start)
{
    if (kind != "gif") return within(s, kMaxSide);
    // Qt may answer with the first frame's size, but it makes room for the whole canvas, which the header gives
    const auto two = [&start](int i) { return start.size() > i + 1 ? uchar(start[i]) | (uchar(start[i + 1]) << 8) : 0; };
    return within(s, kMaxGifSide) && within(QSize(two(6), two(8)), kMaxGifSide);
}

// Waits for the whole answer, looks at it, and only then passes it on.
// The real reply stays the network manager's child, as Qt made it, and is not this one's: a manager that is taken down
// deletes every reply under it, and would delete one inside another twice.
class CheckedReply : public QNetworkReply {
public:
    CheckedReply(QNetworkReply *real, QObject *parent) : QNetworkReply(parent), m_real(real)
    {
        setRequest(real->request());
        setOperation(real->operation());
        setUrl(real->url());
        QIODevice::open(QIODevice::ReadOnly | QIODevice::Unbuffered);
        connect(real, &QNetworkReply::downloadProgress, this, [this](qint64 got, qint64 total) {
            if (got > kMaxDownload || total > kMaxDownload) { abort(); return; }
            emit downloadProgress(got, total);
        });
        connect(real, &QNetworkReply::finished, this, &CheckedReply::done);
    }
    ~CheckedReply() override { if (m_real) m_real->deleteLater(); }
    void abort() override { if (m_real) m_real->abort(); }
    void close() override      // no longer wanted
    {
        QNetworkReply::close();
        abort();
    }
    // the whole picture is here by now, so it can be gone through again (a GIF does, each time round)
    bool isSequential() const override { return false; }
    qint64 size() const override { return m_body.size(); }
    bool seek(qint64 to) override
    {
        if (to < 0 || to > m_body.size() || !QIODevice::seek(to)) return false;
        m_at = to;
        return true;
    }

protected:
    qint64 readData(char *to, qint64 most) override
    {
        const qint64 n = std::min<qint64>(most, m_body.size() - m_at);
        if (n <= 0) return m_at >= m_body.size() && most > 0 ? -1 : 0;
        std::memcpy(to, m_body.constData() + m_at, size_t(n));
        m_at += n;
        return n;
    }

private:
    void done()
    {
        if (!m_real) return;
        setUrl(m_real->url());
        for (const auto a : {QNetworkRequest::HttpStatusCodeAttribute, QNetworkRequest::HttpReasonPhraseAttribute,
                             QNetworkRequest::RedirectionTargetAttribute})
            setAttribute(a, m_real->attribute(a));
        const bool redirect = m_real->attribute(QNetworkRequest::RedirectionTargetAttribute).isValid();
        if (m_real->error() != QNetworkReply::NoError) setError(m_real->error(), m_real->errorString());
        else if (!redirect) {
            m_body = m_real->readAll();
            if (!pictures::safe(m_body)) {
                m_body.clear();
                setError(QNetworkReply::ContentAccessDenied, QStringLiteral("not a picture Streamline opens"));
            }
        }
        m_real->deleteLater();
        m_real = nullptr;
        setFinished(true);
        if (error() != QNetworkReply::NoError) emit errorOccurred(error());
        emit finished();
    }

    QPointer<QNetworkReply> m_real;
    QByteArray m_body;
    qint64 m_at = 0;
};

class CheckedNetwork : public QNetworkAccessManager {
public:
    using QNetworkAccessManager::QNetworkAccessManager;

protected:
    QNetworkReply *createRequest(Operation op, const QNetworkRequest &rq, QIODevice *body) override
    {
        QNetworkRequest r = rq;
        r.setTransferTimeout(30000);
        return new CheckedReply(QNetworkAccessManager::createRequest(op, r, body), this);
    }
};
} // namespace

QByteArray pictures::kind(const QByteArray &start)
{
    if (start.startsWith("\x89PNG\r\n\x1a\n")) return "png";
    if (start.startsWith("\xff\xd8\xff")) return "jpeg";
    if (start.startsWith("GIF87a") || start.startsWith("GIF89a")) return "gif";
    if (start.size() >= 12 && start.startsWith("RIFF") && start.mid(8, 4) == "WEBP") return "webp";
    if (start.startsWith("BM")) return "bmp";
    return {};
}

bool pictures::safe(const QByteArray &data)
{
    const QByteArray k = kind(data.left(16));
    if (k.isEmpty()) return false;
    QBuffer b;
    b.setData(data);
    b.open(QIODevice::ReadOnly);
    QImageReader r(&b, k);
    r.setAutoDetectImageFormat(false);
    return saneSize(r.size(), k, data.left(16));
}

QImage pictures::read(QIODevice *from, const QSize &target)
{
    const QByteArray start = from->peek(16), k = kind(start);
    if (k.isEmpty()) return {};
    QImageReader r(from, k);
    r.setAutoDetectImageFormat(false);
    QSize s = r.size();
    if (!saneSize(s, k, start)) return {};
    if (target.isValid() && (s.width() > target.width() || s.height() > target.height())) {
        s.scale(target, Qt::KeepAspectRatio);
        r.setScaledSize(s);
    }
    return r.read();
}

QImage pictures::read(const QByteArray &data, const QSize &target)
{
    QBuffer b;
    b.setData(data);
    b.open(QIODevice::ReadOnly);
    return read(&b, target);
}

QImage pictures::readFile(const QString &path, const QSize &target)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly)) return {};
    return read(&f, target);
}

bool pictures::notePhotoName(const QString &name)
{
    static const QRegularExpression ok(QRegularExpression::anchoredPattern(QStringLiteral("[0-9a-f]{8}-[0-9a-z]{1,16}\\.jpg")));
    return ok.match(name).hasMatch();
}

QNetworkAccessManager *PictureNetwork::create(QObject *parent) { return new CheckedNetwork(parent); }
