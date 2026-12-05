import QtQuick
import QtQuick.Effects

// The picture behind the sign-in: awake (veil 1) it softens and dims; at rest no effect runs at all.
// No sourceSize, which would rescale every frame of a GIF on the CPU.
AnimatedImage {
    property real veil: 0
    property real softness: 1
    fillMode: Image.PreserveAspectCrop
    asynchronous: true
    cache: false                // a long GIF would keep every frame in memory
    layer.enabled: veil > 0
    layer.effect: MultiEffect {
        blurEnabled: true
        blur: veil * softness
        blurMax: 64
        brightness: -0.18 * veil
    }
}
