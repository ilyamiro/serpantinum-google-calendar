import QtQuick
import qs.sdk

PluginText {
    property var plugin: null

    textFormat: Text.PlainText
    elide: Text.ElideRight
    horizontalAlignment: plugin.shell.textAlignment
    font.pixelSize: Math.round(plugin.s(12))
}
