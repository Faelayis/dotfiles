import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.lucidui

// Fullscreen drag-to-select region overlay on every connected monitor.
Variants {
    id: overlay

    property bool active: false

    signal picked(string outputName, int x, int y, int w, int h)
    signal canceled()

    model: overlay.active ? Quickshell.screens : []

    PanelWindow {
        id: win

        required property var modelData

        screen: win.modelData
        color: "transparent"
        exclusiveZone: -1
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "lucidshare-region"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        property bool dragging: false
        property real startX: 0
        property real startY: 0
        property real curX: 0
        property real curY: 0

        readonly property int selX: Math.round(Math.min(startX, curX))
        readonly property int selY: Math.round(Math.min(startY, curY))
        readonly property int selW: Math.round(Math.abs(curX - startX))
        readonly property int selH: Math.round(Math.abs(curY - startY))

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: overlay.canceled()

            // Dimmed backdrop (four strips around the selection when dragging)
            Rectangle {
                visible: !win.dragging
                anchors.fill: parent
                color: Theme.alpha(Theme.cShadow, 0.42)
            }

            Rectangle {
                visible: win.dragging
                x: 0; y: 0; width: parent.width; height: Math.max(0, win.selY)
                color: Theme.alpha(Theme.cShadow, 0.45)
            }
            Rectangle {
                visible: win.dragging
                x: 0; y: win.selY + win.selH; width: parent.width; height: Math.max(0, parent.height - (win.selY + win.selH))
                color: Theme.alpha(Theme.cShadow, 0.45)
            }
            Rectangle {
                visible: win.dragging
                x: 0; y: win.selY; width: Math.max(0, win.selX); height: win.selH
                color: Theme.alpha(Theme.cShadow, 0.45)
            }
            Rectangle {
                visible: win.dragging
                x: win.selX + win.selW; y: win.selY; width: Math.max(0, parent.width - (win.selX + win.selW)); height: win.selH
                color: Theme.alpha(Theme.cShadow, 0.45)
            }

            // Selection frame
            Rectangle {
                visible: win.dragging && win.selW > 2 && win.selH > 2
                x: win.selX
                y: win.selY
                width: win.selW
                height: win.selH
                color: Theme.alpha(Theme.primary, 0.12)
                border.width: 2
                border.color: Theme.primary
                radius: Theme.dp(4)
            }

            // Instruction / dimensions pill
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Theme.dp(24)
                height: Theme.dp(36)
                width: pillText.implicitWidth + Theme.dp(28)
                radius: Theme.pill(height)
                color: Theme.alpha(Theme.bg, 0.92)
                border.width: 1
                border.color: Theme.outline

                LText {
                    id: pillText
                    anchors.centerIn: parent
                    role: "labelMedium"
                    tabular: true
                    color: Theme.text
                    text: win.dragging
                        ? (win.modelData.name + "  •  " + win.selW + " × " + win.selH + " at [" + win.selX + ", " + win.selY + "]")
                        : "Drag to select region  •  Esc to cancel"
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton

                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        overlay.canceled();
                        return;
                    }
                    win.dragging = true;
                    win.startX = mouse.x;
                    win.startY = mouse.y;
                    win.curX = mouse.x;
                    win.curY = mouse.y;
                }

                onPositionChanged: mouse => {
                    if (!win.dragging)
                        return;
                    win.curX = Math.max(0, Math.min(parent.width, mouse.x));
                    win.curY = Math.max(0, Math.min(parent.height, mouse.y));
                }

                onReleased: mouse => {
                    if (!win.dragging)
                        return;
                    win.dragging = false;
                    if (win.selW >= 8 && win.selH >= 8) {
                        overlay.picked(win.modelData.name, win.selX, win.selY, win.selW, win.selH);
                    }
                }
            }
        }
    }
}
