import QtQuick
import qs.Components.Core
import qs.Settings.User as UserSettings

StyledText {
    color: Colors.on_surface_variant
    font.pixelSize: UserSettings.Appearance.fontSizeSmall
    font.weight: Font.DemiBold
    font.letterSpacing: 1
}
