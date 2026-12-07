# screens-patch module: the Super+Tab overview (build 9, task 1): option A on the blurred desktop.
# OverviewView.qml is ours as a whole (bin/screens/OverviewView.qml): windows to scale and centred
# (Hyprland's monitor size is physical px, the clients' geometry logical: divided by the scale), one
# scale for every desktop, borderless G2 cards with concentric clipped windows, PkFocusRing for the
# keyboard selection, a separate hover (wash + 1.015), the number + the apps' icons under each card,
# PkKeyCap key row. Applied only while Panacea's file still has the API it uses (anchors).
# The backdrop (blur + dim) is in shell.qml: portal-patch v122.

COPY = ["PkFocusRing.qml", "PkKeyCap.qml"]

FILES = {"OverviewView.qml": ("OverviewView.qml", [
    "view.sys.overviewToplevels",
    "view.sys.closeOverview()",
    "view.sys.gotoWorkspace(",
    "view.sys.wsId",
])}
