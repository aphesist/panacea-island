import QtQuick

// Panacea kit - the frosted, dimmed desktop behind a full-screen overlay. `source` is a texture provider
// (a hidden, layered ScreencopyView). Halved three times, then blurred small and drawn up: even all over,
// and cheap.
Item {
    id: bd
    property Item source: null
    property real dim: 0.5
    readonly property size small: Qt.size(Math.max(1, Math.round(width / 5)), Math.max(1, Math.round(height / 5)))

    ShaderEffectSource { id: s2; sourceItem: bd.source; visible: false; smooth: true
                         width: bd.width; height: bd.height; textureSize: Qt.size(bd.small.width * 4, bd.small.height * 4) }
    ShaderEffectSource { id: s4; sourceItem: s2; visible: false; smooth: true
                         width: bd.width; height: bd.height; textureSize: Qt.size(bd.small.width * 2, bd.small.height * 2) }
    ShaderEffectSource { id: s8; sourceItem: s4; visible: false; smooth: true
                         width: bd.width; height: bd.height; textureSize: bd.small }
    ShaderEffect {
        id: passX
        visible: false; layer.enabled: true; layer.smooth: true
        width: bd.small.width; height: bd.small.height
        property var source: s8
        property point stp: Qt.point(1 / width, 0)
        property real mode: 0
        property real dim: 0
        fragmentShader: Qt.resolvedUrl("PkBackdrop.frag.qsb")
    }
    ShaderEffect {
        id: passY
        visible: false; layer.enabled: true; layer.smooth: true
        width: bd.small.width; height: bd.small.height
        property var source: passX
        property point stp: Qt.point(0, 1 / height)
        property real mode: 0
        property real dim: 0
        fragmentShader: Qt.resolvedUrl("PkBackdrop.frag.qsb")
    }
    ShaderEffect {
        anchors.fill: parent
        property var source: passY
        property point stp: Qt.point(0, 0)
        property real mode: 1
        property real dim: bd.dim
        fragmentShader: Qt.resolvedUrl("PkBackdrop.frag.qsb")
    }
}
