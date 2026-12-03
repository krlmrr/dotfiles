import QtQuick

// Tuple's mark, two overlapping rounded squares, drawn in one colour so it
// follows the theme like the bar's glyph icons. The back square is faded, as
// it is lighter in the original.
Item {
  id: root

  property real iconSize: 16
  property color color: "white"

  width: iconSize
  height: iconSize

  Rectangle {
    x: root.iconSize * 0.26
    y: root.iconSize * 0.28
    width: root.iconSize * 0.72
    height: root.iconSize * 0.72
    radius: root.iconSize * 0.14
    color: root.color
    opacity: 0.45
  }

  Rectangle {
    width: root.iconSize * 0.72
    height: root.iconSize * 0.72
    radius: root.iconSize * 0.14
    color: root.color
  }
}
