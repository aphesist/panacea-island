import QtQuick

// Panacea kit - what you type, marked up: links underlined, `code` in its colour, ~~struck~~ struck,
// the Markdown marks (**, *, #, -, >) quiet, /commands and @names soft. A read-only twin laid exactly over
// the real TextEdit (the editor goes transparent while it shows), so only colour and lines change -
// nothing that would move a letter under the cursor.
//   PkInputMarks { id: marks; edit: input }     and on the editor: color: marks.needed ? "transparent" : fg
TextEdit {
    id: m
    property TextEdit edit
    property color ink: "white"
    readonly property bool needed: !!edit && edit.selectionStart === edit.selectionEnd && !edit.inputMethodComposing
        && /https?:\/\/|www\.|`|~~|\*|(^|\n)(#{1,3}|-|>|\d+\.) |(^|\s)[\/@]\w/.test(edit.text)
    visible: needed
    x: edit ? edit.x : 0; y: edit ? edit.y : 0; width: edit ? edit.width : 0
    readOnly: true; enabled: false; activeFocusOnPress: false
    textFormat: TextEdit.RichText
    wrapMode: edit ? edit.wrapMode : TextEdit.Wrap
    font: edit ? edit.font : Qt.font({})
    color: ink
    text: needed ? "<div style=\"white-space:pre-wrap\">" + mark(edit.text) + "</div>" : ""

    function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    function span(s, style) { return "<span style=\"" + style + "\">" + esc(s) + "</span>"; }
    function mark(s) {
        var re = /(`[^`\n]+`)|((?:https?:\/\/|www\.)[^\s<>]+)|(~~[^~\n]+~~)|(\*{1,3})|(^(?:#{1,3}|-|>|\d+\.)(?= ))|(^|\s)([\/@][A-Za-z][\w:-]*)(?=\s|$)/gm;
        var out = "", at = 0, x;
        var quiet = "color:#77777c";
        while ((x = re.exec(s)) !== null) {
            out += esc(s.slice(at, x.index));
            if (x[1]) out += span("`", quiet) + span(x[1].slice(1, -1), "color:#ff9b9f") + span("`", quiet);
            else if (x[2]) out += span(x[2], "color:#8ec5ff; text-decoration:underline");
            else if (x[3]) out += span("~~", quiet) + span(x[3].slice(2, -2), "text-decoration:line-through; color:#a0a0a5") + span("~~", quiet);
            else if (x[4]) out += span(x[4], quiet);
            else if (x[5]) out += span(x[5], quiet);
            else out += esc(x[6]) + span(x[7], "color:#8ec5ff");
            at = re.lastIndex;
        }
        return (out + esc(s.slice(at))).replace(/\n/g, "<br/>");
    }
}
