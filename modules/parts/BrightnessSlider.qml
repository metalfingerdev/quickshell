import QtQuick
import qs.modules.components
import qs.modules.services

Slider {
    Accessible.name: "Brightness"
    icon: Backlight.icon
    value: Backlight.percent / 100
    onMoved: v => Backlight.set(v * 100)
    // read often while the level is on show (Backlight.watch)
    Component.onCompleted: Backlight.watch(true)
    Component.onDestruction: Backlight.watch(false)
}
