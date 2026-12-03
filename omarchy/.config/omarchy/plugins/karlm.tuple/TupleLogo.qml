import QtQuick
import QtQuick.Shapes

// Tuple's mark, the two panels from the favicon on tuple.app, without its
// purple tile and in one colour so it follows the theme like the bar's glyph
// icons. The back panel is half opacity, as in the original. (The PNG the
// Tuple client installs on Linux is a different, generic icon.)
Item {
  id: root

  property real iconSize: 16
  property color color: "white"

  // The panels span x 4–12 and y 2.56–13.6 of the favicon's 16-unit box.
  readonly property real unit: iconSize / 11.04

  width: 8 * unit
  height: iconSize

  Shape {
    x: -4 * root.unit
    y: -2.56 * root.unit
    width: 16
    height: 16
    scale: root.unit
    transformOrigin: Item.TopLeft
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeWidth: -1
      fillColor: root.color
      PathSvg {
        path: "M4 4.20284V8.68394C4 8.99668 4.20745 9.27148 4.50823 9.35716L8.60823 10.525C8.98004 10.6309 9.36731 10.4154 9.47322 10.0436C9.49099 9.98121 9.5 9.91667 9.5 9.85182V3.25859C9.5 2.87199 9.1866 2.55859 8.8 2.55859C8.74713 2.55859 8.69442 2.56458 8.6429 2.57645L4.5429 3.52069C4.22514 3.59387 4 3.87676 4 4.20284Z"
      }
    }

    ShapePath {
      strokeWidth: -1
      fillColor: Qt.rgba(root.color.r, root.color.g, root.color.b, root.color.a * 0.5)
      PathSvg {
        path: "M11.3 5.87305C11.6866 5.87305 12 6.18645 12 6.57305V12.8998C12 12.9527 11.994 13.0054 11.9821 13.0569C11.8954 13.4336 11.5196 13.6687 11.1429 13.5819L7.27557 12.6913C6.82163 12.5867 6.5 12.1826 6.5 11.7168V11.139L7.9521 11.5536C9.01441 11.8562 10.1209 11.2403 10.4235 10.178C10.4742 9.99978 10.5 9.81538 10.5 9.63008V6.11505L11.0643 5.91392C11.1147 5.89589 11.167 5.88373 11.22 5.87763L11.3 5.87305Z"
      }
    }
  }
}
