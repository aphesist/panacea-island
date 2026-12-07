"""English for the strings that still showed in Russian (build 7, task 4).

Panacea's UI strings go through tr() and Translations.qml's `en` dictionary (Russian key ->
English); the few keys it lacks are added at the top of that dictionary. Scripts that call
notify-send directly (no tr()) get their English text in place.
"""
import json

_EN = {
    # shell.qml: dropping a non-local file on the island
    "Файлы": "Files",
    # QuickFileView.qml: an action is running
    "Выполняется…": "Working…",
    # SetLauncher.qml: agent events filter, and the Chat tab API note
    "Все": "All",
    "Настройки API для вкладки «Чат» в острове: OpenAI-совместимый сервис, модель и ключ.":
        "The island's Chat tab: any OpenAI-compatible service, its model and key.",
}

_ANCHOR = "    readonly property var en: ({\n"
_BLOCK = "".join("        %s: %s,   // panacea-local screens: build 7\n"
                 % (json.dumps(k, ensure_ascii=False), json.dumps(v, ensure_ascii=False))
                 for k, v in _EN.items())

PATCHES = {
    "Translations.qml": [(_ANCHOR, _ANCHOR + _BLOCK)],
    "scripts/record.sh": [
        ('-u critical "Запись недоступна" "wf-recorder не установлен"',
         '-u critical "Can\'t record" "wf-recorder isn\'t installed"'),
        ('-u critical "Запись не началась" "$err"',
         '-u critical "Recording didn\'t start" "$err"'),
    ],
    "scripts/captive.sh": [
        ('title="${PANACEA_CAPTIVE_TITLE:-Требуется вход в сеть}"',
         'title="${PANACEA_CAPTIVE_TITLE:-Sign in to the network}"'),
        ('body="${PANACEA_CAPTIVE_BODY:-Откройте страницу входа, чтобы получить доступ к интернету}"',
         'body="${PANACEA_CAPTIVE_BODY:-Open the sign-in page to get online}"'),
        ('btn="${PANACEA_CAPTIVE_BTN:-Войти}"',
         'btn="${PANACEA_CAPTIVE_BTN:-Sign in}"'),
    ],
    # the built-in panel's name in the brightness list (Home, Settings > Display)
    "scripts/brightness.sh": [
        ('${DISPLAY_LABEL:-Встроенный экран}', '${DISPLAY_LABEL:-Built-in display}'),
    ],
}
