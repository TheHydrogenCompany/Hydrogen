import QtQuick
import qs.Settings.User as UserSettings

StyledText {
    font.pixelSize: UserSettings.Appearance.fontSize
    font.weight: Font.Normal
}
