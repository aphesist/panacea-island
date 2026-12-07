# screens-patch module (build 7): round-2 Recording (B) and Power (A) as whole files of ours,
# and Panacea's own views pressing with the kit's small 0.97 shrink only (they shrank 0.9-0.96).
COPY = ["RecDisc.qml", "RecMicRow.qml"]
FILES = {
    "RecordView.qml": ("RecordView.qml", ["startRecord()", "pauseRecord()", "stopRecord()", "openRecordDir()",
                                          "recMicDevice", "recMics", "refreshMics()", "saveCfgNow()", "recTimeText"]),
    "PowerView.qml": ("PowerView.qml", ["runDetached(", "featLock", "collapse()", "systemctl poweroff"]),
}

PRESS = [(r"(\b\w+\.pressed \? )0\.(?:9[0-6]?|8\d*)\b", r"\g<1>0.97", 1)]
HOVERGROW = [(r"(\b\w+\.containsMouse \? )1\.(?:0[1-9]|1)\b", r"\g<1>1.0", 1)]   # owner: no hover grow, the pill is the hover
REGEX = {
    "ControlsView.qml": PRESS + HOVERGROW,
    "AudioView.qml": HOVERGROW,
    "MediaView.qml": PRESS,
}
NEEDS = {"MediaView.qml": "panacea-local portal patch"}
