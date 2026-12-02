// KeyRelay: types keys into a Quickshell window that doesn't have the keyboard.
// Hyprland's Lua side (island-type.lua) appends one line per event to a file:
//   "k <xkb keycode> <1 pressed | 0 released>"   a key, while you route typing to the island
//   "r <routing 0|1> <latched 0|1>"             the route key went down/up (or the latch changed)
// This reads the new lines (inotify), runs them through xkbcommon with your layout (dead
// keys and compose included) and sends real QKeyEvents to the window, so every page's
// own key handling works unchanged.
#pragma once
#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QQmlEngine>
#include <QTimer>
#include <QFileSystemWatcher>

struct xkb_context; struct xkb_keymap; struct xkb_state;
struct xkb_compose_table; struct xkb_compose_state;

class KeyRelay : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QQuickItem *target READ target WRITE setTarget NOTIFY targetChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QString layout MEMBER m_layout WRITE setLayout NOTIFY keymapChanged)
    Q_PROPERTY(QString variant MEMBER m_variant WRITE setVariant NOTIFY keymapChanged)
    Q_PROPERTY(QString options MEMBER m_options WRITE setOptions NOTIFY keymapChanged)
    Q_PROPERTY(int group MEMBER m_group NOTIFY groupChanged)
    Q_PROPERTY(int repeatDelay MEMBER m_repeatDelay NOTIFY repeatChanged)
    Q_PROPERTY(int repeatRate MEMBER m_repeatRate NOTIFY repeatChanged)
    Q_PROPERTY(bool routing READ routing NOTIFY routingChanged)
    Q_PROPERTY(bool latched READ latched NOTIFY routingChanged)
public:
    explicit KeyRelay(QObject *parent = nullptr);
    ~KeyRelay() override;
    QString source() const { return m_source; }
    void setSource(const QString &s);
    QQuickItem *target() const { return m_target; }
    void setTarget(QQuickItem *t);
    bool active() const { return m_active; }
    void setActive(bool a);
    void setLayout(const QString &v) { if (v != m_layout) { m_layout = v; rebuild(); emit keymapChanged(); } }
    void setVariant(const QString &v) { if (v != m_variant) { m_variant = v; rebuild(); emit keymapChanged(); } }
    void setOptions(const QString &v) { if (v != m_options) { m_options = v; rebuild(); emit keymapChanged(); } }
    bool routing() const { return m_routing; }
    bool latched() const { return m_latched; }
    // the xkb keycode of a key by its keysym name ("Control_L"), for the Lua side; 0 if none
    Q_INVOKABLE int keycodeFor(const QString &keysymName) const;
    // feed one line by hand (tests)
    Q_INVOKABLE void feed(const QString &line) { handleLine(line.trimmed()); }
signals:
    void sourceChanged(); void targetChanged(); void activeChanged(); void keymapChanged();
    void groupChanged(); void repeatChanged(); void routingChanged();
private:
    void rebuild();
    void readNew();
    void handleLine(const QString &line);
    void key(quint32 code, bool down, bool autoRepeat = false);
    void setRouting(bool r, bool l);
    void releaseAll();
    void deliver(int type, int qtKey, Qt::KeyboardModifiers mods, quint32 code, quint32 sym, const QString &text, bool rep);
    QString m_source, m_layout = "us", m_variant, m_options;
    QPointer<QQuickItem> m_target;
    bool m_active = false, m_routing = false, m_latched = false;
    int m_group = 0, m_repeatDelay = 600, m_repeatRate = 25;
    qint64 m_offset = 0;
    QFileSystemWatcher m_watch;
    QTimer m_repeat;
    quint32 m_repeatCode = 0;
    QList<quint32> m_down;   // keys pressed while routing (released when routing ends)
    xkb_context *m_ctx = nullptr; xkb_keymap *m_map = nullptr; xkb_state *m_state = nullptr;
    xkb_compose_table *m_ctable = nullptr; xkb_compose_state *m_compose = nullptr;
};
