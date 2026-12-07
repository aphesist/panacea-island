import QtQuick
import QtQuick.Shapes
import "PkModel.js" as Model

// Panacea kit - the mark of an AI model (PkModel.js markOf: Claude's spark for Anthropic's models, ChatGPT's
// knot, Gemini's star, xAI, Mistral, DeepSeek, Meta, Qwen), small and tinted (grey by default); a local or unknown
// model gets Phosphor's chip. `lab` directly, or `model` (+ `provider`) to work it out.
Item {
    id: li
    property var sys
    readonly property var t: sys ? sys.pk : null
    property string model: ""
    property string provider: ""
    property string lab: Model.lab(model, provider)
    property int size: 12
    property color color: t ? t.muted : Qt.rgba(1, 1, 1, 0.45)
    readonly property var mark: Model.markOf(lab)
    width: size; height: size
    Shape {
        visible: !!li.mark
        width: li.mark ? li.mark.vb : 24; height: width
        scale: li.size / width; transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: li.color; strokeWidth: -1; strokeColor: "transparent"
            fillRule: ShapePath.WindingFill
            PathSvg { path: li.mark ? li.mark.d : "" }
        }
    }
    PkIcon { visible: !li.mark; sys: li.sys; anchors.centerIn: parent; name: "cpu"; size: li.size + 1; color: li.color }
}
