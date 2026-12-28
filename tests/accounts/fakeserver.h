#pragma once
#include <QDateTime>
#include <QHash>
#include <QHostAddress>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSet>
#include <QStringList>
#include <QTcpServer>
#include <QTcpSocket>
#include <QTimer>
#include <QUrl>
#include <QUrlQuery>
#include <QUuid>

// Just enough of Supabase for the tests: sign-in sessions, and tables that only let you touch your own rows.
class FakeServer : public QObject {
public:
    struct Session { QString uid, refresh; bool open = true; };
    QHash<QString, QPair<QString, QString>> users;      // name -> { password, uid }
    QHash<QString, Session> sessions;                   // access key -> session
    QHash<QString, QList<QJsonObject>> tables;
    QSet<QString> files;                                // stored photos: "<bucket>/<uid>/<name>"
    QStringList log;                                    // "POST /auth/v1/logout" ...
    bool offline = false;
    int refreshDelay = 0;                               // ms before a new key is handed out
    int notesDelay = 0;                                 // ms before a saved note is answered
    int lifetime = 3600;                                // how long a key lasts, in seconds

    bool listen() { return m_server.listen(QHostAddress::LocalHost, 38917); }
    FakeServer()
    {
        connect(&m_server, &QTcpServer::newConnection, this, [this]() {
            while (QTcpSocket *s = m_server.nextPendingConnection()) {
                if (offline) { s->abort(); s->deleteLater(); continue; }
                connect(s, &QTcpSocket::readyRead, this, [this, s]() { read(s); });
                connect(s, &QTcpSocket::disconnected, this, [this, s]() { m_buf.remove(s); s->deleteLater(); });
            }
        });
    }
    void addUser(const QString &name, const QString &pass)
    {
        const QString uid = QUuid::createUuid().toString(QUuid::WithoutBraces);
        users.insert(name, {pass, uid});
        tables[QStringLiteral("profiles")] << QJsonObject{{"id", uid}, {"username", name}, {"visibility", "private"}, {"plays_cleared_at", QJsonValue::Null}};
    }
    QString uid(const QString &name) const { return users.value(name).second; }
    int openSessions(const QString &name) const
    {
        QSet<QString> open;
        for (const Session &s : sessions) if (s.open && s.uid == uid(name)) open << s.refresh;
        return int(open.size());
    }
    // Everything the server holds for an account, as text to search in.
    QString all(const QString &name) const
    {
        QString out;
        for (auto it = tables.begin(); it != tables.end(); ++it)
            for (const QJsonObject &r : it.value())
                if (ownerOf(r) == uid(name)) out += it.key() + QLatin1Char(' ') + QString::fromUtf8(QJsonDocument(r).toJson(QJsonDocument::Compact)) + QLatin1Char('\n');
        for (const QString &f : files) if (f.contains(uid(name))) out += QStringLiteral("file ") + f + QLatin1Char('\n');
        return out;
    }

private:
    static QString ownerOf(const QJsonObject &r)
    {
        for (const char *k : {"user_id", "owner", "id"})
            if (r.contains(QLatin1String(k))) return r.value(QLatin1String(k)).toString();
        return {};
    }
    void read(QTcpSocket *s)
    {
        QByteArray &b = m_buf[s];
        b += s->readAll();
        const qsizetype end = b.indexOf("\r\n\r\n");
        if (end < 0) return;
        const QList<QByteArray> lines = b.left(end).split('\n');
        qsizetype len = 0;
        QByteArray auth, prefer;
        for (const QByteArray &l : lines) {
            const QByteArray low = l.trimmed().toLower();
            if (low.startsWith("content-length:")) len = low.mid(15).trimmed().toLongLong();
            if (low.startsWith("authorization: bearer ")) auth = l.trimmed().mid(22);
        }
        if (b.size() < end + 4 + len) return;
        const QByteArray body = b.mid(end + 4, len);
        const QList<QByteArray> first = lines.first().trimmed().split(' ');
        m_buf.remove(s);
        disconnect(s, &QTcpSocket::readyRead, this, nullptr);
        answer(s, first.value(0), QUrl::fromEncoded(first.value(1)), QString::fromLatin1(auth), body);
    }
    void send(QTcpSocket *s, int code, const QJsonDocument &d, int delay = 0)
    {
        QTimer::singleShot(delay, s, [s, code, d]() {
            const QByteArray out = d.isNull() ? QByteArray() : d.toJson(QJsonDocument::Compact);
            s->write("HTTP/1.1 " + QByteArray::number(code) + " x\r\nContent-Type: application/json\r\nConnection: close\r\nContent-Length: "
                     + QByteArray::number(out.size()) + "\r\n\r\n" + out);
            s->disconnectFromHost();
        });
    }
    QJsonDocument newSession(const QString &uid, const QString &replaces = {})
    {
        if (!replaces.isEmpty())
            for (Session &old : sessions) if (old.refresh == replaces) old.open = false;
        const QString access = QStringLiteral("acc-") + QUuid::createUuid().toString(QUuid::Id128), refresh = QStringLiteral("ref-") + QUuid::createUuid().toString(QUuid::Id128);
        sessions.insert(access, {uid, refresh, true});
        return QJsonDocument(QJsonObject{{"access_token", access}, {"refresh_token", refresh}, {"expires_in", lifetime}, {"user", QJsonObject{{"id", uid}}}});
    }
    void answer(QTcpSocket *s, const QByteArray &verb, const QUrl &url, const QString &auth, const QByteArray &raw)
    {
        const QString path = url.path();
        const QUrlQuery q(url);
        const QJsonDocument body = QJsonDocument::fromJson(raw);
        log << QString::fromLatin1(verb) + QLatin1Char(' ') + path;
        const auto refuse = [&](int code, const char *why) { send(s, code, QJsonDocument(QJsonObject{{"message", QString::fromLatin1(why)}})); };

        if (path == QLatin1String("/auth/v1/signup")) {
            const QString name = body.object().value("email").toString().section('@', 0, 0);
            if (users.contains(name)) return refuse(400, "User already registered");
            addUser(name, body.object().value("password").toString());
            return send(s, 200, newSession(uid(name)));
        }
        if (path == QLatin1String("/auth/v1/token")) {
            if (q.queryItemValue("grant_type") == QLatin1String("password")) {
                const auto u = users.value(body.object().value("email").toString().section('@', 0, 0));
                if (u.second.isEmpty() || u.first != body.object().value("password").toString()) return refuse(400, "Invalid login credentials");
                return send(s, 200, newSession(u.second));
            }
            const QString refresh = body.object().value("refresh_token").toString();
            for (const Session &x : std::as_const(sessions))
                if (x.open && x.refresh == refresh) return send(s, 200, newSession(QString(x.uid), refresh), refreshDelay);
            return refuse(400, "Invalid Refresh Token");
        }
        // everything else needs you to be signed in. (Like Supabase, a key works until it runs out even after signing out,
        // but not for signing out again.)
        if (!sessions.contains(auth)) return refuse(401, "JWT expired");
        const QString me = sessions.value(auth).uid;
        if (path == QLatin1String("/auth/v1/logout")) {
            sessions[auth].open = false;
            return send(s, 204, {});
        }
        if (path == QLatin1String("/rest/v1/rpc/delete_my_account")) {
            for (auto &rows : tables) rows.removeIf([&](const QJsonObject &r) { return ownerOf(r) == me; });
            sessions.removeIf([&](const auto &it) { return it.value().uid == me; });
            for (auto it = users.begin(); it != users.end();) it = it.value().second == me ? users.erase(it) : std::next(it);
            return send(s, 204, {});
        }
        if (path == QLatin1String("/rest/v1/rpc/make_recovery_code")) return send(s, 200, QJsonDocument(QJsonObject{{"code", "AAAA-BBBB-CCCC-DDDD"}}));
        if (path.startsWith(QLatin1String("/rest/v1/rpc/"))) return send(s, 200, QJsonDocument(QJsonObject{}));
        if (path.startsWith(QLatin1String("/storage/v1/object/list/"))) {
            QJsonArray names;
            const QString in = path.mid(24) + QLatin1Char('/') + me + QLatin1Char('/');
            for (const QString &f : std::as_const(files)) if (f.startsWith(in)) names << QJsonObject{{"name", f.mid(in.size())}};
            return send(s, 200, QJsonDocument(names));
        }
        if (path.startsWith(QLatin1String("/storage/v1/object/"))) {
            const QString f = path.mid(19);
            if (verb == "POST") { if (f.section('/', 1, 1) != me) return refuse(403, "not yours"); files << f; }
            if (verb == "DELETE") for (const QJsonValue &v : body.object().value("prefixes").toArray()) files.remove(f + QLatin1Char('/') + v.toString());
            return send(s, 200, QJsonDocument(QJsonObject{}));
        }
        if (!path.startsWith(QLatin1String("/rest/v1/"))) return refuse(404, "no such thing");

        const QString table = path.mid(9);
        QList<QJsonObject> &rows = tables[table];
        const auto matches = [&](const QJsonObject &r) {
            if (table != QLatin1String("playlist_tracks") && ownerOf(r) != me) return false;       // row-level security
            for (const auto &p : q.queryItems(QUrl::FullyDecoded)) {
                const QString v = p.second.section('.', 1), have = r.value(p.first).isDouble() ? QString::number(r.value(p.first).toDouble()) : r.value(p.first).toString();
                if (p.second.startsWith(QLatin1String("eq.")) && have != v) return false;
                if (p.second.startsWith(QLatin1String("neq.")) && have == v) return false;
                if (p.second.startsWith(QLatin1String("gt.")) && !(have > v)) return false;
                if (p.second.startsWith(QLatin1String("lt.")) && !(have < v)) return false;
            }
            return true;
        };
        if (verb == "GET") {
            QJsonArray out;
            if (q.queryItemValue("offset").toInt() == 0)
                for (QJsonObject r : std::as_const(rows)) if (matches(r)) {
                    if (table == QLatin1String("playlists")) {
                        QJsonArray tr;
                        for (const QJsonObject &t : std::as_const(tables[QStringLiteral("playlist_tracks")])) if (t.value("playlist_id") == r.value("id")) tr << t;
                        r.insert("playlist_tracks", tr);
                    }
                    out << r;
                }
            return send(s, 200, QJsonDocument(out));
        }
        if (verb == "DELETE") { rows.removeIf(matches); return send(s, 204, {}); }
        if (verb == "PATCH") {
            const QJsonObject set = body.object();
            for (QJsonObject &r : rows) if (matches(r)) for (auto it = set.begin(); it != set.end(); ++it) r.insert(it.key(), it.value());
            return send(s, 204, {});
        }
        const QStringList keys = q.queryItemValue("on_conflict").split(',', Qt::SkipEmptyParts);
        for (const QJsonValue &v : body.isArray() ? body.array() : QJsonArray{body.object()}) {
            QJsonObject r = v.toObject();
            if (table != QLatin1String("playlist_tracks") && ownerOf(r) != me) { ++refused; return refuse(403, "new row violates row-level security policy"); }
            r.insert("updated_at", r.value("updated_at").toString(QDateTime::currentDateTimeUtc().toString(Qt::ISODateWithMs)));
            bool put = false;
            for (QJsonObject &old : rows) {
                const bool same = !keys.isEmpty() && std::all_of(keys.begin(), keys.end(), [&](const QString &k) { return old.value(k) == r.value(k); });
                if (!same) continue;
                if (ownerOf(old) != ownerOf(r)) { ++refused; return refuse(403, "someone else's row"); }
                old = r;
                put = true;
                break;
            }
            if (!put) rows << r;
        }
        send(s, 201, {}, table == QLatin1String("notes") ? notesDelay : 0);
    }

public:
    int refused = 0;                                    // tries to write into someone else's account

private:
    QTcpServer m_server;
    QHash<QTcpSocket *, QByteArray> m_buf;
};
