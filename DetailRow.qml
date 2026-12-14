import QtQuick
import qs.Commons as Commons

// A compact label/value row used by the popup's connection-detail block.
// The label is dim and left-aligned; the value is right-aligned and elides so
// long endpoints or account ids never wrap the panel.
Item {
  id: root

  property string label: ""
  property string value: ""
  property color foreground: Commons.Color.popups.text

  readonly property color dim: Qt.darker(foreground, 1.4)

  width: parent ? parent.width : implicitWidth
  implicitHeight: Math.max(labelText.implicitHeight, valueText.implicitHeight)

  Text {
    id: labelText
    anchors.left: parent.left
    anchors.verticalCenter: parent.verticalCenter
    text: root.label
    textFormat: Text.PlainText
    color: root.dim
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }

  Text {
    id: valueText
    anchors.right: parent.right
    anchors.left: labelText.right
    anchors.leftMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    text: root.value
    textFormat: Text.PlainText
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideRight
    color: root.foreground
    opacity: 0.85
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
  }
}
