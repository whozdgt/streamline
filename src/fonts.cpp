#include "fonts.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFont>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QQmlPropertyMap>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUrl>
#include <algorithm>

namespace {
constexpr qint64 kMaxFontBytes = 30 * 1024 * 1024;     // big CJK fonts run to 20 MB
constexpr int kMaxFonts = 12;

// What kind of font file the first bytes say this is: "ttf", "otf", "ttc", or "" for anything else.
QString fontKind(const QByteArray &head)
{
    if (head.startsWith(QByteArray("\x00\x01\x00\x00", 4)) || head.startsWith("true")) return QStringLiteral("ttf");
    if (head.startsWith("OTTO")) return QStringLiteral("otf");
    if (head.startsWith("ttcf")) return QStringLiteral("ttc");
    return {};
}
}

Fonts::Fonts(QQmlPropertyMap *settings, QObject *parent) : QObject(parent), m_settings(settings)
{
    const QStringList have = QFontDatabase::families();
    for (const char *f : {"JetBrains Mono", "DejaVu Sans Mono", "Consolas"})
        if (have.contains(QLatin1String(f))) { m_default = QLatin1String(f); break; }
    if (m_default.isEmpty()) m_default = QFontDatabase::systemFont(QFontDatabase::FixedFont).family();
    m_system = QFontDatabase::systemFont(QFontDatabase::GeneralFont).family();
    loadAll();
    connect(m_settings, &QQmlPropertyMap::valueChanged, this, [this](const QString &k) {
        if (k == QLatin1String("uiFont") || k == QLatin1String("fontScale")) apply();
    });
    apply();
}

QString Fonts::dir() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/fonts");
}

void Fonts::loadAll()
{
    const QDir d(dir());
    for (const QFileInfo &fi : d.entryInfoList({QStringLiteral("*.ttf"), QStringLiteral("*.otf"), QStringLiteral("*.ttc")}, QDir::Files, QDir::Name)) {
        const int id = QFontDatabase::addApplicationFont(fi.absoluteFilePath());
        const QStringList fams = id >= 0 ? QFontDatabase::applicationFontFamilies(id) : QStringList();
        if (!fams.isEmpty()) m_files.insert(fi.fileName(), {id, fams.first()});
    }
}

QVariantList Fonts::custom() const
{
    QStringList names = m_files.keys();
    std::sort(names.begin(), names.end(), [this](const QString &a, const QString &b) {
        return m_files.value(a).family.compare(m_files.value(b).family, Qt::CaseInsensitive) < 0;
    });
    QVariantList out;
    for (const QString &n : names) out.push_back(QVariantMap{{"key", QStringLiteral("file:") + n}, {"family", m_files.value(n).family}});
    return out;
}

void Fonts::apply()
{
    const QString choice = m_settings->value(QStringLiteral("uiFont")).toString();
    QString fam = m_default;
    if (choice == QLatin1String("system")) fam = m_system;
    else if (choice.startsWith(QLatin1String("file:")) && m_files.contains(choice.mid(5))) fam = m_files.value(choice.mid(5)).family;
    // Dialogs and anything not bound to fonts.family follow the application font.
    const qreal scale = std::clamp(m_settings->contains(QStringLiteral("fontScale")) ? m_settings->value(QStringLiteral("fontScale")).toInt() : 100, 85, 130) / 100.0;
    QFont f = QGuiApplication::font();
    f.setFamilies({fam, m_default, QStringLiteral("monospace")});
    f.setPixelSize(qRound(14 * scale));
    QGuiApplication::setFont(f);
    if (fam == m_family && qFuzzyCompare(scale, m_scale)) return;
    m_family = fam;
    m_scale = scale;
    emit changed();
}

void Fonts::setMessage(const QString &m)
{
    m_message = m;
    emit changed();
}

void Fonts::importFont(const QString &source)
{
    QString path = source.trimmed();
    if (path.startsWith(QLatin1String("file:"))) path = QUrl(path).toLocalFile();
    if (path.isEmpty()) return;
    if (m_files.size() >= kMaxFonts) { setMessage(QStringLiteral("You can keep up to %1 fonts. Remove one first.").arg(kMaxFonts)); return; }

    QFile in(path);      // a content:// address opens too, on Android
    if (!in.open(QIODevice::ReadOnly)) { setMessage(QStringLiteral("Couldn't open that file.")); return; }
    if (in.size() > kMaxFontBytes) { setMessage(QStringLiteral("That file is too big for a font (over 30 MB).")); return; }
    const QByteArray data = in.readAll();
    const QString kind = fontKind(data.left(4));
    if (kind.isEmpty()) { setMessage(QStringLiteral("That isn't a font Streamline can use. Choose a .ttf or .otf file.")); return; }

    const int id = QFontDatabase::addApplicationFontFromData(data);
    const QStringList fams = id >= 0 ? QFontDatabase::applicationFontFamilies(id) : QStringList();
    if (fams.isEmpty()) {
        if (id >= 0) QFontDatabase::removeApplicationFont(id);
        setMessage(QStringLiteral("That font file seems damaged, so it wasn't added."));
        return;
    }
    for (auto it = m_files.cbegin(); it != m_files.cend(); ++it) {
        if (it->family == fams.first()) {      // already have it: just use it
            QFontDatabase::removeApplicationFont(id);
            m_settings->insert(QStringLiteral("uiFont"), QStringLiteral("file:") + it.key());
            emit m_settings->valueChanged(QStringLiteral("uiFont"), m_settings->value(QStringLiteral("uiFont")));
            setMessage(QStringLiteral("%1 is already added, so it's in use now.").arg(fams.first()));
            return;
        }
    }

    // Keep a copy, named after the font (a phone's picker doesn't say what the file was called).
    QString base = fams.first();
    base.replace(QRegularExpression(QStringLiteral("[^A-Za-z0-9 _-]")), QString());
    base = base.simplified().replace(QLatin1Char(' '), QLatin1Char('-')).left(60);
    if (base.isEmpty()) base = QStringLiteral("font");
    QDir().mkpath(dir());
    QString name = base + QLatin1Char('.') + kind;
    for (int n = 2; QFileInfo::exists(dir() + QLatin1Char('/') + name); ++n) name = base + QLatin1Char('-') + QString::number(n) + QLatin1Char('.') + kind;
    QSaveFile out(dir() + QLatin1Char('/') + name);
    if (!out.open(QIODevice::WriteOnly) || out.write(data) != data.size() || !out.commit()) {
        QFontDatabase::removeApplicationFont(id);
        setMessage(QStringLiteral("Couldn't save the font. Is the device full?"));
        return;
    }
    m_files.insert(name, {id, fams.first()});
    m_settings->insert(QStringLiteral("uiFont"), QStringLiteral("file:") + name);
    // insert() from C++ doesn't announce itself; announce it so the setting is saved and the font applied
    emit m_settings->valueChanged(QStringLiteral("uiFont"), m_settings->value(QStringLiteral("uiFont")));
    setMessage(QStringLiteral("Added %1.").arg(fams.first()));
}

void Fonts::removeFont(const QString &key)
{
    if (!key.startsWith(QLatin1String("file:"))) return;
    const QString name = key.mid(5);
    if (!m_files.contains(name)) return;
    const Loaded l = m_files.take(name);
    if (m_settings->value(QStringLiteral("uiFont")).toString() == key) {
        m_settings->insert(QStringLiteral("uiFont"), QString());
        emit m_settings->valueChanged(QStringLiteral("uiFont"), QString());
    }
    QFontDatabase::removeApplicationFont(l.id);
    QFile::remove(dir() + QLatin1Char('/') + name);
    setMessage(QStringLiteral("Removed %1.").arg(l.family));
}
