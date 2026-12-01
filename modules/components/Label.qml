import QtQuick

Text {
    // Plain: a name, a title or a message from outside is text. Auto would read "<img src=...>" as rich text and
    // fetch the picture (an SSID, a window title, a track name or a page title could do that). Nothing here uses markup.
    textFormat: Text.PlainText
    color: Config.text
    font.family: Config.font
    font.pixelSize: Config.body
}
