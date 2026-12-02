#include "keyrelay.h"
#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QKeyEvent>
#include <QQuickWindow>
#include <xkbcommon/xkbcommon.h>
#include <xkbcommon/xkbcommon-compose.h>
#include <clocale>
#include <cstdlib>

// keysyms -> Qt keys: the special keys by table, everything printable by its character
// (public API only, so a Qt update can't break this the way Qt's private helpers would)
static int qtKeyFor(xkb_keysym_t s) {
    switch (s) {
    case XKB_KEY_Escape: return Qt::Key_Escape;     case XKB_KEY_Tab: return Qt::Key_Tab;
    case XKB_KEY_ISO_Left_Tab: return Qt::Key_Backtab; case XKB_KEY_BackSpace: return Qt::Key_Backspace;
    case XKB_KEY_Return: return Qt::Key_Return;     case XKB_KEY_KP_Enter: return Qt::Key_Enter;
    case XKB_KEY_Insert: case XKB_KEY_KP_Insert: return Qt::Key_Insert;
    case XKB_KEY_Delete: case XKB_KEY_KP_Delete: return Qt::Key_Delete;
    case XKB_KEY_Pause: return Qt::Key_Pause;       case XKB_KEY_Print: return Qt::Key_Print;
    case XKB_KEY_Home: case XKB_KEY_KP_Home: return Qt::Key_Home;
    case XKB_KEY_End: case XKB_KEY_KP_End: return Qt::Key_End;
    case XKB_KEY_Left: case XKB_KEY_KP_Left: return Qt::Key_Left;
    case XKB_KEY_Up: case XKB_KEY_KP_Up: return Qt::Key_Up;
    case XKB_KEY_Right: case XKB_KEY_KP_Right: return Qt::Key_Right;
    case XKB_KEY_Down: case XKB_KEY_KP_Down: return Qt::Key_Down;
    case XKB_KEY_Prior: case XKB_KEY_KP_Prior: return Qt::Key_PageUp;
    case XKB_KEY_Next: case XKB_KEY_KP_Next: return Qt::Key_PageDown;
    case XKB_KEY_Shift_L: case XKB_KEY_Shift_R: return Qt::Key_Shift;
    case XKB_KEY_Control_L: case XKB_KEY_Control_R: return Qt::Key_Control;
    case XKB_KEY_Alt_L: case XKB_KEY_Alt_R: return Qt::Key_Alt;
    case XKB_KEY_ISO_Level3_Shift: return Qt::Key_AltGr;
    case XKB_KEY_Super_L: case XKB_KEY_Super_R: return Qt::Key_Meta;
    case XKB_KEY_Caps_Lock: return Qt::Key_CapsLock; case XKB_KEY_Num_Lock: return Qt::Key_NumLock;
    case XKB_KEY_Menu: return Qt::Key_Menu;
    default: break;
    }
    if (s >= XKB_KEY_F1 && s <= XKB_KEY_F35) return Qt::Key_F1 + int(s - XKB_KEY_F1);
    const uint32_t u = xkb_keysym_to_utf32(s);
    if (u >= 0x20 && u != 0x7f) return int(QChar::toUpper(char32_t(u)));
    return Qt::Key_unknown;
}
static bool isModifierKey(int k) { return k == Qt::Key_Shift || k == Qt::Key_Control || k == Qt::Key_Alt
                                       || k == Qt::Key_AltGr || k == Qt::Key_Meta || k == Qt::Key_CapsLock || k == Qt::Key_NumLock; }
static Qt::KeyboardModifiers modsOf(xkb_state *st) {
    Qt::KeyboardModifiers m;
    auto on = [st](const char *n) { return xkb_state_mod_name_is_active(st, n, XKB_STATE_MODS_EFFECTIVE) > 0; };
    if (on(XKB_MOD_NAME_SHIFT)) m |= Qt::ShiftModifier;
    if (on(XKB_MOD_NAME_CTRL)) m |= Qt::ControlModifier;
    if (on(XKB_MOD_NAME_ALT)) m |= Qt::AltModifier;
    if (on(XKB_MOD_NAME_LOGO)) m |= Qt::MetaModifier;
    return m;
}

KeyRelay::KeyRelay(QObject *parent) : QObject(parent) {
    connect(&m_watch, &QFileSystemWatcher::fileChanged, this, [this] { readNew(); });
    connect(&m_watch, &QFileSystemWatcher::directoryChanged, this, [this] {
        if (!m_source.isEmpty() && !m_watch.files().contains(m_source) && QFileInfo::exists(m_source))
            m_watch.addPath(m_source);
        readNew();
    });
    m_repeat.setSingleShot(false);
    connect(&m_repeat, &QTimer::timeout, this, [this] {
        m_repeat.setInterval(qMax(10, 1000 / qMax(1, m_repeatRate)));
        if (m_repeatCode) key(m_repeatCode, true, true);
    });
    rebuild();
}

KeyRelay::~KeyRelay() {
    if (m_compose) xkb_compose_state_unref(m_compose);
    if (m_ctable) xkb_compose_table_unref(m_ctable);
    if (m_state) xkb_state_unref(m_state);
    if (m_map) xkb_keymap_unref(m_map);
    if (m_ctx) xkb_context_unref(m_ctx);
}

void KeyRelay::rebuild() {
    if (!m_ctx) m_ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    if (!m_ctx) return;
    QByteArray l = m_layout.toUtf8(), v = m_variant.toUtf8(), o = m_options.toUtf8();
    xkb_rule_names names{"evdev", "pc105", l.constData(), v.constData(), o.constData()};
    xkb_keymap *map = xkb_keymap_new_from_names(m_ctx, &names, XKB_KEYMAP_COMPILE_NO_FLAGS);
    if (!map) { qWarning("KeyRelay: no keymap for layout %s", l.constData()); return; }
    if (m_state) xkb_state_unref(m_state);
    if (m_map) xkb_keymap_unref(m_map);
    m_map = map; m_state = xkb_state_new(m_map);
    if (!m_ctable) {
        const char *loc = std::getenv("LC_ALL");
        if (!loc || !*loc) loc = std::getenv("LC_CTYPE");
        if (!loc || !*loc) loc = std::getenv("LANG");
        if (!loc || !*loc) loc = "C";
        m_ctable = xkb_compose_table_new_from_locale(m_ctx, loc, XKB_COMPOSE_COMPILE_NO_FLAGS);
        if (m_ctable) m_compose = xkb_compose_state_new(m_ctable, XKB_COMPOSE_STATE_NO_FLAGS);
    }
}

void KeyRelay::setSource(const QString &s) {
    if (s == m_source) return;
    if (!m_watch.files().isEmpty()) m_watch.removePaths(m_watch.files());
    if (!m_watch.directories().isEmpty()) m_watch.removePaths(m_watch.directories());
    m_source = s;
    if (!s.isEmpty()) {
        m_watch.addPath(QFileInfo(s).absolutePath());
        if (QFileInfo::exists(s)) m_watch.addPath(s);
        m_offset = QFileInfo(s).size();   // only what comes after
    }
    emit sourceChanged();
}

void KeyRelay::setTarget(QQuickItem *t) { if (t != m_target) { m_target = t; emit targetChanged(); } }

void KeyRelay::setActive(bool a) {
    if (a == m_active) return;
    if (!a) setRouting(false, false);
    m_active = a;
    m_offset = m_source.isEmpty() ? 0 : QFileInfo(m_source).size();
    emit activeChanged();
}

void KeyRelay::readNew() {
    if (m_source.isEmpty()) return;
    QFile f(m_source);
    if (!f.open(QIODevice::ReadOnly)) return;
    if (f.size() < m_offset) m_offset = 0;   // the Lua side started a new file
    if (!f.seek(m_offset)) return;
    QByteArray data = f.readAll();
    int end = data.lastIndexOf('\n');
    if (end < 0) return;                      // half a line: wait for the rest
    m_offset += end + 1;
    if (!m_active) return;
    for (const QByteArray &ln : data.left(end).split('\n'))
        handleLine(QString::fromUtf8(ln).trimmed());
}

void KeyRelay::handleLine(const QString &line) {
    const QStringList p = line.split(' ', Qt::SkipEmptyParts);
    if (p.size() < 3) return;
    if (p[0] == "k") key(p[1].toUInt(), p[2] == "1");
    else if (p[0] == "r") setRouting(p[1] == "1", p[2] == "1");
}

void KeyRelay::setRouting(bool r, bool l) {
    if (r == m_routing && l == m_latched) return;
    const bool started = r && !m_routing;
    if (!r && m_routing) releaseAll();
    m_routing = r; m_latched = r && l;
    if (started && m_state) {
        xkb_state_unref(m_state);             // a clean state, in the layout Hyprland is on now
        m_state = xkb_state_new(m_map);
        xkb_state_update_mask(m_state, 0, 0, 0, 0, 0, m_group);
        if (m_compose) xkb_compose_state_reset(m_compose);
    }
    if (started && m_target && m_target->window() && m_target->window()->contentItem())
        m_target->window()->contentItem()->setFocus(true);   // the window never gets the keyboard itself
    emit routingChanged();
}

void KeyRelay::releaseAll() {
    m_repeat.stop(); m_repeatCode = 0;
    const auto down = m_down;
    for (quint32 c : down) key(c, false);
    m_down.clear();
    if (m_compose) xkb_compose_state_reset(m_compose);
}

void KeyRelay::key(quint32 code, bool down, bool autoRepeat) {
    if (!m_state || !m_routing || !code) return;
    if (!autoRepeat) {
        if (down) { if (m_down.contains(code)) return; m_down.append(code); }
        else if (!m_down.removeAll(code)) return;   // its press went to the app, not here
    }
    xkb_keysym_t sym = xkb_state_key_get_one_sym(m_state, code);
    QString text;
    if (down) {
        bool composed = false;
        if (m_compose && xkb_compose_state_feed(m_compose, sym) == XKB_COMPOSE_FEED_ACCEPTED) {
            switch (xkb_compose_state_get_status(m_compose)) {
            case XKB_COMPOSE_COMPOSING:
                if (!autoRepeat) xkb_state_update_key(m_state, code, XKB_KEY_DOWN);
                return;                               // a dead key: wait for the next one
            case XKB_COMPOSE_COMPOSED: {
                char buf[64];
                xkb_compose_state_get_utf8(m_compose, buf, sizeof buf);
                text = QString::fromUtf8(buf);
                sym = xkb_compose_state_get_one_sym(m_compose);
                xkb_compose_state_reset(m_compose);
                composed = true;
                break; }
            case XKB_COMPOSE_CANCELLED:
                xkb_compose_state_reset(m_compose);
                if (!autoRepeat) xkb_state_update_key(m_state, code, XKB_KEY_DOWN);
                return;
            default: break;
            }
        }
        if (!composed) {
            char buf[64];
            xkb_state_key_get_utf8(m_state, code, buf, sizeof buf);
            text = QString::fromUtf8(buf);
        }
    }
    Qt::KeyboardModifiers mods = modsOf(m_state);
    // the route key (Ctrl) isn't in this state, so letters come plain; Alt stands in for Ctrl,
    // so the island's own shortcuts still work (Ctrl+Alt+N -> Ctrl+N)
    if (mods & Qt::AltModifier) mods = (mods & ~Qt::AltModifier) | Qt::ControlModifier;
    if (mods & (Qt::ControlModifier | Qt::MetaModifier)) text.clear();
    if (!text.isEmpty() && (text.at(0).unicode() < 0x20 || text.at(0).unicode() == 0x7f)
            && sym != XKB_KEY_Return && sym != XKB_KEY_KP_Enter && sym != XKB_KEY_Tab && sym != XKB_KEY_BackSpace)
        text.clear();
    if (sym >= XKB_KEY_KP_Space && sym <= XKB_KEY_KP_Equal) mods |= Qt::KeypadModifier;
    const int qtKey = qtKeyFor(sym);
    if (!autoRepeat) xkb_state_update_key(m_state, code, down ? XKB_KEY_DOWN : XKB_KEY_UP);
    deliver(down ? QEvent::KeyPress : QEvent::KeyRelease, qtKey, mods, code, sym, text, autoRepeat);
    if (!autoRepeat) {
        if (down && m_map && xkb_keymap_key_repeats(m_map, code) && !isModifierKey(qtKey)) {
            m_repeatCode = code; m_repeat.start(qMax(50, m_repeatDelay));
        } else if (!down && code == m_repeatCode) { m_repeat.stop(); m_repeatCode = 0; }
    }
}

void KeyRelay::deliver(int type, int qtKey, Qt::KeyboardModifiers mods, quint32 code, quint32 sym,
                       const QString &text, bool rep) {
    if (!m_target) return;
    QQuickWindow *w = m_target->window();
    if (!w) return;
    QKeyEvent ev(QEvent::Type(type), qtKey, mods, code, sym, 0, text, rep);
    QCoreApplication::sendEvent(w, &ev);
}

int KeyRelay::keycodeFor(const QString &keysymName) const {
    if (!m_map) return 0;
    const xkb_keysym_t want = xkb_keysym_from_name(keysymName.toUtf8().constData(), XKB_KEYSYM_CASE_INSENSITIVE);
    if (want == XKB_KEY_NoSymbol) return 0;
    for (xkb_keycode_t c = xkb_keymap_min_keycode(m_map); c <= xkb_keymap_max_keycode(m_map); ++c) {
        const xkb_keysym_t *syms = nullptr;
        int n = xkb_keymap_key_get_syms_by_level(m_map, c, 0, 0, &syms);
        for (int i = 0; i < n; ++i) if (syms[i] == want) return int(c);
    }
    return 0;
}
