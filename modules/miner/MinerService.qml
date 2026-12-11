pragma Singleton
import QtQuick
import Quickshell.Io

QtObject {
    id: service

    readonly property string daemonScript: Qt.resolvedUrl("mining_daemon.py").toString().replace(/^file:\/\//, "")

    // Mode & Test Controls
    property bool testMode: false
    property string testOutcome: "normal" // "normal" | "nearmiss" | "jackpot"

    // Pool & Mining Config
    property string poolHost: "public-pool.io"
    property int poolPort: 3333
    property string btcAddress: ""
    property string worker: "jackpot-laptop"
    property int autoHashRate: 5
    property int manualHashes: 10

    // Daemon & Connection State
    property bool connected: false
    property bool authorized: false
    property bool connecting: false
    property bool hasJob: false
    property bool autoEnabled: false
    property string lastError: ""

    // Non-technical Lottery Stats
    property int totalSpins: 0
    property int nearMisses: 0
    property int jackpots: 0

    // Slot Machine State (5 reels)
    readonly property var symbols: ["₿", "💎", "7", "⚡", "🍀", "🔔"]
    property var slots: [0, 1, 2, 3, 4]
    property var matchedMask: [false, false, false, false, false]
    property string lastOutcome: "idle" // "idle" | "normal" | "nearmiss" | "jackpot"
    property string statusBanner: "Live · Ready to Play"
    property bool spinning: false

    // Signaled when a manual fancy spin starts with target symbols
    signal spinStarted(var targetSlots, string outcome)

    property string _pendingOutcome: "normal"

    function sendCmd(obj) {
        if (!daemonProc.running) {
            daemonProc.running = true;
        }
        try {
            daemonProc.write(JSON.stringify(obj) + "\n");
        } catch (e) {
            lastError = "Connection error";
        }
    }

    function setRates(autoRate, manualCount) {
        autoHashRate = Math.max(1, Math.min(1000, Math.round(autoRate)));
        manualHashes = Math.max(1, Math.min(30, Math.round(manualCount)));
        sendCmd({
            cmd: "set_config",
            auto_hash_rate: autoHashRate,
            manual_hashes: manualHashes
        });
    }

    function applyConfig(host, port, addr, wrk, isTest) {
        poolHost = (host || "public-pool.io").trim();
        poolPort = parseInt(port, 10) || 3333;
        btcAddress = (addr || "").trim();
        worker = (wrk || "jackpot-laptop").trim() || "jackpot-laptop";
        testMode = !!isTest;
        if (testMode) {
            autoEnabled = false;
            statusBanner = "Test Mode · Ready to Play";
        }
        sendCmd({
            cmd: "set_config",
            pool_host: poolHost,
            pool_port: poolPort,
            btc_address: btcAddress,
            worker: worker,
            test_mode: testMode,
            auto_hash_rate: autoHashRate,
            manual_hashes: manualHashes
        });
    }

    function setTestMode(enabled) {
        testMode = !!enabled;
        autoEnabled = false;
        lastError = "";
        if (testMode) {
            statusBanner = "Test Mode · Ready to Play";
            sendCmd({
                cmd: "set_config",
                test_mode: true
            });
        } else {
            statusBanner = btcAddress ? "Connecting to lottery..." : "Add your BTC address in ⚙";
            sendCmd({
                cmd: "set_config",
                pool_host: poolHost,
                pool_port: poolPort,
                btc_address: btcAddress,
                worker: worker,
                test_mode: false
            });
            if (btcAddress) {
                sendCmd({ cmd: "connect" });
            }
        }
    }

    function connectPool() {
        if (testMode) return;
        sendCmd({
            cmd: "set_config",
            pool_host: poolHost,
            pool_port: poolPort,
            btc_address: btcAddress,
            worker: worker,
            test_mode: false
        });
        sendCmd({ cmd: "connect" });
    }

    function toggleAuto() {
        if (spinning) return;
        autoEnabled = !autoEnabled;
        if (testMode) {
            statusBanner = autoEnabled ? "Auto Lottery · Active" : "Test Mode · Ready to Play";
        } else {
            sendCmd({ cmd: "set_auto", enabled: autoEnabled });
            statusBanner = autoEnabled ? "Auto Lottery · Running" : "Live · Ready to Play";
        }
    }

    function roll() {
        if (spinning || autoEnabled) return;
        lastError = "";
        totalSpins += 1;

        if (testMode) {
            _beginFancySpin(testOutcome);
        } else {
            if (!connected || !authorized || !hasJob) {
                statusBanner = btcAddress ? "Waiting for lottery ticket..." : "Add your BTC address in ⚙";
                return;
            }
            // Start spinning right away; daemon result updates outcome if share/block hit
            _beginFancySpin("normal");
            sendCmd({ cmd: "roll" });
        }
    }

    function _computeTargetSlots(outcome) {
        let n = symbols.length;
        if (outcome === "jackpot") {
            return {
                slots: [0, 0, 0, 0, 0],
                mask: [true, true, true, true, true]
            };
        }
        if (outcome === "nearmiss") {
            let sym = Math.floor(Math.random() * n);
            let diff = (sym + 1 + Math.floor(Math.random() * (n - 1))) % n;
            let missPos = Math.floor(Math.random() * 5);
            let res = [];
            let mask = [];
            for (let i = 0; i < 5; i++) {
                if (i === missPos) {
                    res.push(diff);
                    mask.push(false);
                } else {
                    res.push(sym);
                    mask.push(true);
                }
            }
            return { slots: res, mask: mask };
        }
        let res = [];
        for (let i = 0; i < 5; i++) {
            res.push(Math.floor(Math.random() * n));
        }
        let counts = {};
        let maxCount = 0;
        for (let i = 0; i < 5; i++) {
            counts[res[i]] = (counts[res[i]] || 0) + 1;
            if (counts[res[i]] > maxCount) maxCount = counts[res[i]];
        }
        if (maxCount >= 4) {
            res[0] = (res[0] + 1) % n;
            res[2] = (res[2] + 2) % n;
        }
        return { slots: res, mask: [false, false, false, false, false] };
    }

    function _beginFancySpin(outcome) {
        spinning = true;
        _pendingOutcome = outcome;
        lastOutcome = "idle";
        matchedMask = [false, false, false, false, false];
        statusBanner = "Spinning...";

        let built = _computeTargetSlots(outcome);
        slots = built.slots;
        spinStarted(built.slots, outcome);
    }

    // Called by LotteryMinerWidget when the 5th reel finishes its staggered stop
    function finishFancySpin() {
        spinning = false;
        let out = _pendingOutcome;
        let built = _computeTargetSlots(out === "candidate_accepted" ? "jackpot" : out);
        if (out === "jackpot") {
            slots = [0, 0, 0, 0, 0];
            matchedMask = [true, true, true, true, true];
            lastOutcome = "jackpot";
            jackpots += 1;
            statusBanner = "JACKPOT! 5/5 MATCHED!";
        } else if (out === "candidate_accepted") {
            slots = [0, 0, 0, 0, 0];
            matchedMask = [true, true, true, true, true];
            lastOutcome = "jackpot";
            statusBanner = "5/5 CANDIDATE ACCEPTED (UNCONFIRMED)";
        } else if (out === "nearmiss") {
            // Preserve the exact slots chosen at spin start
            let counts = {};
            let bestSym = slots[0];
            let bestCnt = 0;
            for (let i = 0; i < 5; i++) {
                let s = slots[i];
                counts[s] = (counts[s] || 0) + 1;
                if (counts[s] > bestCnt) {
                    bestCnt = counts[s];
                    bestSym = s;
                }
            }
            let mask = [];
            for (let j = 0; j < 5; j++) {
                mask.push(slots[j] === bestSym);
            }
            matchedMask = mask;
            lastOutcome = "nearmiss";
            nearMisses += 1;
            statusBanner = "4/5 Matched · So Close!";
        } else {
            matchedMask = [false, false, false, false, false];
            lastOutcome = "normal";
            statusBanner = "Better luck next spin";
        }
    }

    function _applySilentAutoOutcome(out) {
        // No spin animation during auto mode — only update display if we hit near-miss or candidate/jackpot
        if (out === "jackpot") {
            slots = [0, 0, 0, 0, 0];
            matchedMask = [true, true, true, true, true];
            lastOutcome = "jackpot";
            jackpots += 1;
            statusBanner = "JACKPOT! 5/5 MATCHED!";
        } else if (out === "candidate_accepted") {
            slots = [0, 0, 0, 0, 0];
            matchedMask = [true, true, true, true, true];
            lastOutcome = "jackpot";
            statusBanner = "5/5 CANDIDATE ACCEPTED (UNCONFIRMED)";
        } else if (out === "nearmiss") {
            let built = _computeTargetSlots("nearmiss");
            slots = built.slots;
            matchedMask = built.mask;
            lastOutcome = "nearmiss";
            nearMisses += 1;
            statusBanner = "4/5 Matched · So Close!";
        }
    }

    property Timer testAutoTimer: Timer {
        interval: 1000
        repeat: true
        running: service.testMode && service.autoEnabled
        onTriggered: {
            // Silent background ticks in test auto mode (no spin animation)
            service.totalSpins += 1;
            if (service.testOutcome !== "normal") {
                service._applySilentAutoOutcome(service.testOutcome);
            }
        }
    }

    property Process daemonProc: Process {
        command: ["python3", "-u", service.daemonScript]
        running: true
        stdinEnabled: true

        stdout: SplitParser {
            onRead: (line) => {
                let text = (line || "").trim();
                if (!text) return;
                try {
                    let msg = JSON.parse(text);
                    if (msg.type === "state") {
                        service.connected = !!msg.connected;
                        service.authorized = !!msg.authorized;
                        service.connecting = !!msg.connecting;
                        service.hasJob = !!msg.has_job;
                        if (!service.testMode) {
                            service.autoEnabled = !!msg.auto_enabled;
                        }
                        service.lastError = msg.last_error || "";
                        if (msg.pool_host) service.poolHost = msg.pool_host;
                        if (msg.pool_port) service.poolPort = msg.pool_port;
                        if (msg.btc_address !== undefined) service.btcAddress = msg.btc_address;
                        if (msg.worker) service.worker = msg.worker;
                        if (msg.test_mode !== undefined) service.testMode = !!msg.test_mode;
                        if (msg.auto_hash_rate !== undefined) service.autoHashRate = msg.auto_hash_rate;
                        if (msg.manual_hashes !== undefined) service.manualHashes = msg.manual_hashes;
                        if (!service.testMode && !service.spinning && service.lastOutcome === "idle") {
                            if (service.autoEnabled) {
                                service.statusBanner = "Auto Lottery · Running";
                            } else if (service.connected && service.authorized) {
                                service.statusBanner = "Live · Ready to Play";
                            } else if (!service.btcAddress) {
                                service.statusBanner = "Add your BTC address in ⚙";
                            } else if (service.connecting) {
                                service.statusBanner = "Connecting to lottery...";
                            }
                        }
                    } else if (msg.type === "roll_result") {
                        let out = msg.outcome || "normal";
                        if (msg.error) {
                            service.lastError = msg.error;
                        }
                        if (service.autoEnabled) {
                            service.totalSpins += 1;
                            service._applySilentAutoOutcome(out);
                        } else if (service.spinning) {
                            if (out === "jackpot" || out === "candidate_accepted" || out === "nearmiss") {
                                service._pendingOutcome = out;
                                let built = service._computeTargetSlots(out === "candidate_accepted" ? "jackpot" : out);
                                service.slots = built.slots;
                                service.spinStarted(built.slots, out);
                            }
                        }
                    }
                } catch (e) {
                    // Ignore malformed lines
                }
            }
        }

        onExited: (exitCode, exitStatus) => {
            service.connected = false;
            service.authorized = false;
        }
    }
}
