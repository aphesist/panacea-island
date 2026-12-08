import QtQuick
import QtQuick.Shapes
import "PkModel.js" as Model

// written by portal-patch.py (panacea-island): a lab's STATIC official logo (PkModel.js marks). Never the animated
// mark: those (PkLabMark) belong to notifications, the thinking bubble and approval cards only.
// grey: the monochrome version for the model selector and the chat's message logos.
Item {
    id: lg
    property string labId: "claude"
    property bool grey: false
    property real size: 24
    readonly property var m: Model.markOf(({ claude: "claude", openai: "openai", gemini: "google", grok: "xai", copilot: "copilot", openrouter: "openrouter" })[labId] || labId)
    width: size; height: size
    // official colours where the brand has one (Claude's terracotta, Gemini's blue-to-rose spark); OpenAI, Grok, Copilot, OpenRouter are monochrome: white
    readonly property color brand: labId === "claude" ? "#D97757" : "#e8e8e8"
    // Gemini in colour = the official 2025 spark (blurred red/yellow/green/blue fields in the star), drawn by PkLabMark at
    // rest: still, identical to Google's logo (verified against gemini_sparkle_4g_512.png)
    readonly property bool geminiColour: labId === "gemini" && !grey
    Loader { active: lg.geminiColour; anchors.fill: parent
        sourceComponent: PkLabMark { lab: "gemini"; state: "idle"; size: lg.size } }
    Shape {
        visible: !!lg.m && !lg.geminiColour
        width: lg.m ? lg.m.vb : 24; height: width
        scale: lg.size / width; transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1; strokeColor: "transparent"; fillRule: ShapePath.WindingFill
            fillColor: lg.grey ? Qt.rgba(1, 1, 1, 0.42) : lg.brand
            PathSvg { path: lg.m ? lg.m.d : "" }
        }
    }
    Rectangle { visible: !lg.m; anchors.centerIn: parent; width: lg.size * 0.36; height: width; radius: width / 2; color: "#8a8a8a" }
}
