import QtQuick
import Quickshell
import qs.Components.Animations
import qs.Components.Core
import qs.Components.Typography

Item {
    id: root

    property var appData: null
    property string iconSource: ""
    property int buttonSize: 40
    property int iconSize: 26

    signal activated()

    implicitWidth: buttonSize
    implicitHeight: buttonSize

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: hoverArea.containsMouse ? Colors.surface_container_low : "transparent"

        Behavior on color { CAnim {} }
    }

    Item {
        id: iconWrap
        anchors.fill: parent
        transform: Translate {
            y: hoverArea.containsMouse ? -5 : 0
            Behavior on y {
                NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
            }
        }
        scale: hoverArea.containsMouse ? 1.06 : 1.0
        Behavior on scale {
            NumberAnimation { duration: 170; easing.type: Easing.OutCubic }
        }

        Image {
            id: appIcon
            anchors.centerIn: parent
            width: root.iconSize
            height: root.iconSize
            source: root.iconSource
            sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            asynchronous: true
            visible: status === Image.Ready
        }

        Rectangle {
            anchors.centerIn: parent
            width: root.iconSize + 4
            height: root.iconSize + 4
            radius: 8
            visible: appIcon.status !== Image.Ready
            color: hoverArea.containsMouse ? Colors.surface_container_high : Colors.surface_container_low

            StyledText {
                anchors.centerIn: parent
                text: root.appData ? String(root.appData.name || "?").charAt(0).toUpperCase() : "?"
                font.family: "Google Sans Flex"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Colors.on_surface
            }
        }
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }
}
