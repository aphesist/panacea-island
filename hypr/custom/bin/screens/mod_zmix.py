# screens-patch module: replace AudioView.qml with the Apple-style Sound & Volume Mixer
# (pure #000000 + t.stroke cards, capsule sliders, inline output device rows, live mic meter,
# and baked app icons from ~/.local/share/panacea-island/app-icons/).
# Undo: copy ~/.config/panacea/AudioView.qml.screens-base back over AudioView.qml.

FILES = {
    "AudioView.qml": (
        "AudioView.qml",
        ["Pipewire.defaultAudioSink", "audio_streams.sh", "audioSinks", "setSink"],
    )
}
