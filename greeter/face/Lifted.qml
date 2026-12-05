import QtQuick
import QtQuick.Effects

// a shadow, not a backing: the words stay readable on a bright picture and cover none of it
MultiEffect {
    shadowEnabled: true
    shadowColor: "#000000"
    shadowOpacity: 0.6
    shadowBlur: 0.6
    shadowVerticalOffset: 1
    shadowHorizontalOffset: 0
    blurMax: 24
}
