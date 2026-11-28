import QtQuick

Text {
    font.family: fonts.family
    textFormat: Text.PlainText
    font.pixelSize: Math.round(11 * fonts.scale)
    font.letterSpacing: 1
    color: Qt.rgba(settings.ink.r, settings.ink.g, settings.ink.b, 0.72)
    topPadding: 20
    bottomPadding: 4
}
