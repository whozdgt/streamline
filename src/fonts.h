#pragma once
#include <QHash>
#include <QObject>
#include <QString>
#include <QVariantList>

class QQmlPropertyMap;

// The interface's font (Settings › Look › Font). The "uiFont" setting picks it:
//   ""            Streamline's own (JetBrains Mono, packed into the app where the system lacks it)
//   "system"      the device's usual font
//   "file:NAME"   a font you added: a .ttf or .otf copied into the app's own fonts folder, so it keeps working
//                 after the original moves or is deleted
// Every Text in the QML binds font.family to fonts.family, so a change shows everywhere at once.
class Fonts : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString family READ family NOTIFY changed)
    // Settings › Look › Text size ("fontScale", in percent): every Text's font.pixelSize is multiplied by this.
    Q_PROPERTY(qreal scale READ scale NOTIFY changed)
    Q_PROPERTY(QString defaultFamily READ defaultFamily CONSTANT)
    Q_PROPERTY(QString systemFamily READ systemFamily CONSTANT)
    Q_PROPERTY(QVariantList custom READ custom NOTIFY changed)      // [{ key: "file:NAME", family }]
    Q_PROPERTY(QString message READ message NOTIFY changed)
public:
    explicit Fonts(QQmlPropertyMap *settings, QObject *parent = nullptr);

    QString family() const { return m_family; }
    qreal scale() const { return m_scale; }
    QString defaultFamily() const { return m_default; }
    QString systemFamily() const { return m_system; }
    QVariantList custom() const;
    QString message() const { return m_message; }

    // source: a file path, file:// URL, or the content:// address a phone's file picker hands back
    Q_INVOKABLE void importFont(const QString &source);
    Q_INVOKABLE void removeFont(const QString &key);

signals:
    void changed();

private:
    struct Loaded { int id = -1; QString family; };
    QString dir() const;
    void loadAll();
    void apply();
    void setMessage(const QString &m);

    QQmlPropertyMap *m_settings;
    QHash<QString, Loaded> m_files;     // by file name in dir()
    QString m_default, m_system, m_family, m_message;
    qreal m_scale = 1.0;
};
