import QtQuick
import qs.Components.Core
import qs.Settings.User as UserSettings

// Compact rounded pill surface used by the bar.
StyledRect {
    id: root

    property int padding: 6

    default property alias contentChildren: content.data

    color: Colors.surface_container_lowest
    radius: UserSettings.Appearance.radiusLarge
    border.width: 0
    implicitWidth: content.childrenRect.width + padding * 2
    implicitHeight: content.childrenRect.height + padding * 2

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: root.padding
    }
}
