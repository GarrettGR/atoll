pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Material 3 color roles from matugen. Config.colorsPath points at either a
// build-time palette seeded from the Stylix accent, or (wallpaper mode) the
// file quickshell-matugen.service rewrites whenever the wallpaper changes.
// The file is watched, so the shell recolors live. Defaults are a baked dark
// palette for `qs -p` runs without settings.
//
// Roles are prefixed `m3` (as in end-4's shell): a property named `onX`
// next to a property `X` (onPrimary/primary, onSurface/surface) collides
// with QML's on<Signal> handler naming and silently reads as black. JSON
// keys carry a `c_` prefix for the same reason on the JsonAdapter side.
Singleton {
    id: root

    readonly property color m3primary: json.c_primary
    readonly property color m3onPrimary: json.c_on_primary
    readonly property color m3primaryContainer: json.c_primary_container
    readonly property color m3onPrimaryContainer: json.c_on_primary_container
    readonly property color m3secondary: json.c_secondary
    readonly property color m3onSecondary: json.c_on_secondary
    readonly property color m3secondaryContainer: json.c_secondary_container
    readonly property color m3onSecondaryContainer: json.c_on_secondary_container
    readonly property color m3tertiary: json.c_tertiary
    readonly property color m3onTertiary: json.c_on_tertiary
    readonly property color m3tertiaryContainer: json.c_tertiary_container
    readonly property color m3onTertiaryContainer: json.c_on_tertiary_container
    readonly property color m3error: json.c_error
    readonly property color m3onError: json.c_on_error
    readonly property color m3errorContainer: json.c_error_container
    readonly property color m3onErrorContainer: json.c_on_error_container
    readonly property color m3surface: json.c_surface
    readonly property color m3surfaceDim: json.c_surface_dim
    readonly property color m3surfaceBright: json.c_surface_bright
    readonly property color m3surfaceContainerLowest: json.c_surface_container_lowest
    readonly property color m3surfaceContainerLow: json.c_surface_container_low
    readonly property color m3surfaceContainer: json.c_surface_container
    readonly property color m3surfaceContainerHigh: json.c_surface_container_high
    readonly property color m3surfaceContainerHighest: json.c_surface_container_highest
    readonly property color m3onSurface: json.c_on_surface
    readonly property color m3onSurfaceVariant: json.c_on_surface_variant
    readonly property color m3outline: json.c_outline
    readonly property color m3outlineVariant: json.c_outline_variant
    readonly property color m3inverseSurface: json.c_inverse_surface
    readonly property color m3inverseOnSurface: json.c_inverse_on_surface
    readonly property color m3inversePrimary: json.c_inverse_primary
    readonly property color m3shadow: json.c_shadow
    readonly property color m3scrim: json.c_scrim

    // Translucent neutral surfaces for use *inside* translucent panels and
    // islands (cards, inactive tiles, tracks). Opaque ones would cover most
    // of a panel and hide the blur behind it.
    readonly property color layerLow: alpha(m3surfaceContainerLow, Config.layerOpacity)
    readonly property color layer: alpha(m3surfaceContainer, Config.layerOpacity)
    readonly property color layerHigh: alpha(m3surfaceContainerHigh, Config.layerOpacity)
    readonly property color layerHighest: alpha(m3surfaceContainerHighest, Config.layerOpacity)

    // State-layer opacities. Stronger than M3's 8%/12%, which all but
    // vanish over translucent surfaces.
    readonly property real hoverOpacity: 0.14
    readonly property real pressOpacity: 0.24

    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // The palette file (matugen output, see nix/hm-module.nix). The
    // defaults below are used until it loads, or without one (`nix run` on a
    // fresh machine): the same dark tonal-spot palette from Material's
    // baseline seed #6750a4 that the Home Manager module uses by default.
    FileView {
        path: Config.colorsPath
        watchChanges: true
        onFileChanged: reload()
        printErrors: false

        JsonAdapter {
            id: json

            property string c_primary: "#cfbdfe"
            property string c_on_primary: "#36275d"
            property string c_primary_container: "#4d3d75"
            property string c_on_primary_container: "#e9ddff"
            property string c_secondary: "#cbc2db"
            property string c_on_secondary: "#332d41"
            property string c_secondary_container: "#4a4458"
            property string c_on_secondary_container: "#e8def8"
            property string c_tertiary: "#efb8c8"
            property string c_on_tertiary: "#4a2532"
            property string c_tertiary_container: "#633b48"
            property string c_on_tertiary_container: "#ffd9e3"
            property string c_error: "#ffb4ab"
            property string c_on_error: "#690005"
            property string c_error_container: "#93000a"
            property string c_on_error_container: "#ffdad6"
            property string c_surface: "#141218"
            property string c_surface_dim: "#141218"
            property string c_surface_bright: "#3b383e"
            property string c_surface_container_lowest: "#0f0d13"
            property string c_surface_container_low: "#1d1b20"
            property string c_surface_container: "#211f24"
            property string c_surface_container_high: "#2b292f"
            property string c_surface_container_highest: "#36343a"
            property string c_on_surface: "#e6e0e9"
            property string c_on_surface_variant: "#cac4cf"
            property string c_outline: "#948f99"
            property string c_outline_variant: "#49454e"
            property string c_inverse_surface: "#e6e0e9"
            property string c_inverse_on_surface: "#322f35"
            property string c_inverse_primary: "#65558f"
            property string c_shadow: "#000000"
            property string c_scrim: "#000000"
        }
    }
}
