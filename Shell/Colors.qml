pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root
    property var palette: ({})

    // Read Matugen output as data so theme updates do not replace QML files.
    readonly property var paletteReader: FileView {
        path: Quickshell.env("HOME") + "/.config/Hydrogen/Colors/Colors/Colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.palette = JSON.parse(text()) } catch (e) {
                console.warn("Colors: could not parse Matugen palette:", e)
            }
        }
    }

    readonly property color surface: root.palette.surface || "#0f1417"
    readonly property color surface_dim: root.palette.surface_dim || "#0f1417"
    readonly property color surface_bright: root.palette.surface_bright || "#353a3d"
    readonly property color surface_variant: root.palette.surface_variant || "#40484c"
    readonly property color surface_container_lowest: root.palette.surface_container_lowest || "#0a0f12"
    readonly property color surface_container_low: root.palette.surface_container_low || "#171c1f"
    readonly property color surface_container: root.palette.surface_container || "#1b2023"
    readonly property color surface_container_high: root.palette.surface_container_high || "#262b2e"
    readonly property color surface_container_highest: root.palette.surface_container_highest || "#303538"
    readonly property color on_surface: root.palette.on_surface || "#dfe3e7"
    readonly property color on_surface_variant: root.palette.on_surface_variant || "#c0c8cd"
    readonly property color primary: root.palette.primary || "#8ccff0"
    readonly property color on_primary: root.palette.on_primary || "#003547"
    readonly property color primary_container: root.palette.primary_container || "#004d65"
    readonly property color on_primary_container: root.palette.on_primary_container || "#bfe9ff"
    readonly property color secondary: root.palette.secondary || "#b4cad6"
    readonly property color on_secondary: root.palette.on_secondary || "#1f333d"
    readonly property color secondary_container: root.palette.secondary_container || "#354954"
    readonly property color on_secondary_container: root.palette.on_secondary_container || "#d0e6f2"
    readonly property color tertiary: root.palette.tertiary || "#c7c2ea"
    readonly property color on_tertiary: root.palette.on_tertiary || "#2f2d4c"
    readonly property color tertiary_container: root.palette.tertiary_container || "#464364"
    readonly property color on_tertiary_container: root.palette.on_tertiary_container || "#e4dfff"
    readonly property color error: root.palette.error || "#ffb4ab"
    readonly property color on_error: root.palette.on_error || "#690005"
    readonly property color error_container: root.palette.error_container || "#93000a"
    readonly property color on_error_container: root.palette.on_error_container || "#ffdad6"
    readonly property color outline: root.palette.outline || "#8a9297"
    readonly property color outline_variant: root.palette.outline_variant || "#40484c"
    readonly property color inverse_surface: root.palette.inverse_surface || "#dfe3e7"
    readonly property color inverse_on_surface: root.palette.inverse_on_surface || "#2c3134"
    readonly property color inverse_primary: root.palette.inverse_primary || "#146683"
    readonly property color red: root.palette.red || "#FF8A80"
    readonly property color blue: root.palette.blue || "#82B1FF"
    readonly property color green: root.palette.green || "#00E676"
    readonly property color yellow: root.palette.yellow || "#FFFF8D"
    readonly property color pink: root.palette.pink || "#FF4081"
    readonly property color orange: root.palette.orange || "#FFAB40"
    readonly property color sapphire: root.palette.sapphire || "#536DFE"
    readonly property color purple: root.palette.purple || "#AA00FF"

    readonly property color text: on_surface
    readonly property color errorColor: error
}
