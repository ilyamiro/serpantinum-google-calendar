import QtQuick
import qs as Shell
import qs.sdk

PluginText {
    textFormat: Text.PlainText
    elide: Text.ElideRight
    horizontalAlignment: Shell.I18n.textAlignment
    font.pixelSize: Math.round(Shell.Scaler.s(12))
}
