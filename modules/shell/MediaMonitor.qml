pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Services.Mpris

// Tracks active MPRIS media player and processes live system audio into level + 16-band spectrum
Item {
    id: media

    property var activePlayer: null
    property bool focusMode: false
    readonly property bool hasPlayer: activePlayer !== null
    readonly property bool isPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

    readonly property string trackTitle: (activePlayer && activePlayer.trackTitle) ? activePlayer.trackTitle : "Unknown Track"
    readonly property string trackArtist: (activePlayer && activePlayer.trackArtist) ? activePlayer.trackArtist : ""
    readonly property string trackAlbum: (activePlayer && activePlayer.trackAlbum) ? activePlayer.trackAlbum : ""
    readonly property string trackArtUrl: (activePlayer && activePlayer.trackArtUrl) ? activePlayer.trackArtUrl : ""
    readonly property string playerIdentity: (activePlayer && activePlayer.identity) ? activePlayer.identity : "Media"

    readonly property bool canGoNext: activePlayer ? activePlayer.canGoNext : false
    readonly property bool canGoPrevious: activePlayer ? activePlayer.canGoPrevious : false
    readonly property bool canTogglePlaying: activePlayer ? activePlayer.canTogglePlaying : false

    // Normalized audio level [0..1] for thin bottom-bar length, plus 16 frequency bands [0..1]
    property real audioLevel: 0.0
    property var bands: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]

    function pickActivePlayer() {
        if (!Mpris.players || !Mpris.players.values) {
            activePlayer = null;
            return;
        }
        let list = Mpris.players.values;
        let playing = null;
        let fallback = null;
        for (let i = 0; i < list.length; i++) {
            let p = list[i];
            if (!p) continue;
            if (!fallback) fallback = p;
            if (p.playbackState === MprisPlaybackState.Playing) {
                playing = p;
                break;
            }
        }
        activePlayer = playing || fallback;
    }

    function togglePlay() {
        if (activePlayer && activePlayer.canTogglePlaying) {
            activePlayer.togglePlaying();
        }
    }

    function next() {
        if (activePlayer && activePlayer.canGoNext) {
            activePlayer.next();
        }
    }

    function previous() {
        if (activePlayer && activePlayer.canGoPrevious) {
            activePlayer.previous();
        }
    }

    onIsPlayingChanged: {
        if (!isPlaying) {
            audioLevel = 0.0;
            bands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        }
    }

    onFocusModeChanged: {
        if (focusMode) {
            audioLevel = 0.0;
            bands = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        }
    }

    Timer {
        interval: 400
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: media.pickActivePlayer()
    }

    // Real-time audio level + 16-band Goertzel spectrum via parec + Python stdlib
    Process {
        id: audioProc
        running: media.isPlaying && !media.focusMode
        command: [
            "sh", "-c",
            "sink=$(pactl get-default-sink 2>/dev/null); " +
            "[ -n \"$sink\" ] || exit 0; " +
            "parec --client-name=rushell-visualizer --stream-name=rushell-monitor --format=s16le --rate=16000 --channels=1 --latency-msec=40 -d \"${sink}.monitor\" 2>/dev/null | " +
            "python3 -u -c \"" +
            "import sys, array, math\n" +
            "rate = 16000\n" +
            "n = 512\n" +
            "freqs = [65, 95, 135, 190, 270, 380, 540, 760, 1080, 1520, 2150, 3040, 4200, 5200, 6200, 7200]\n" +
            "coeffs = [2.0 * math.cos(2.0 * math.pi * f / rate) for f in freqs]\n" +
            "smooth_lvl = 0.0\n" +
            "smooth_b = [0.0] * 16\n" +
            "inp = sys.stdin.buffer\n" +
            "while True:\n" +
            "    raw = inp.read(n * 2)\n" +
            "    if len(raw) < n * 2:\n" +
            "        break\n" +
            "    samples = array.array('h')\n" +
            "    samples.frombytes(raw)\n" +
            "    sq = 0.0\n" +
            "    for s in samples:\n" +
            "        sq += s * s\n" +
            "    rms = math.sqrt(sq / n) / 32768.0\n" +
            "    lvl = min(1.0, math.pow(rms * 3.8, 0.72))\n" +
            "    smooth_lvl = lvl if lvl > smooth_lvl else (smooth_lvl * 0.78 + lvl * 0.22)\n" +
            "    out_b = []\n" +
            "    for idx, c in enumerate(coeffs):\n" +
            "        q1 = 0.0\n" +
            "        q2 = 0.0\n" +
            "        for s in samples:\n" +
            "            q0 = c * q1 - q2 + (s / 32768.0)\n" +
            "            q2 = q1\n" +
            "            q1 = q0\n" +
            "        mag = math.sqrt(max(0.0, q1*q1 + q2*q2 - q1*q2*c)) / (n * 0.5)\n" +
            "        val = min(1.0, math.pow(mag * 5.0, 0.65))\n" +
            "        sb = val if val > smooth_b[idx] else (smooth_b[idx] * 0.72 + val * 0.28)\n" +
            "        smooth_b[idx] = sb\n" +
            "        out_b.append(f'{sb:.3f}')\n" +
            "    sys.stdout.write(f'{smooth_lvl:.3f} ' + ' '.join(out_b) + '\\n')\n" +
            "    sys.stdout.flush()\n" +
            "\""
        ]
        stdout: SplitParser {
            onRead: data => {
                let parts = data.trim().split(" ");
                if (parts.length >= 17) {
                    let lvl = parseFloat(parts[0]);
                    if (!isNaN(lvl)) media.audioLevel = Math.max(0, Math.min(1, lvl));
                    let nextBands = [];
                    for (let i = 1; i <= 16; i++) {
                        let v = parseFloat(parts[i]);
                        nextBands.push(isNaN(v) ? 0 : Math.max(0, Math.min(1, v)));
                    }
                    media.bands = nextBands;
                }
            }
        }
    }
}
