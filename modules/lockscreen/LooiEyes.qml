import QtQuick

// Procedural, spring-damped LOOI robot eyes with glowing white oval eyes,
// full-close blinking, gaze saccades, idle behaviors, and miniature animated hands.
Item {
    id: eyesRoot

    // Public control API
    property bool active: true
    property string mood: "neutral" // "neutral", "curious", "happy", "sleepy", "startled", "focused", "scheming"
    property real lookX: 0.0        // -1.0 (left) .. 1.0 (right)
    property real lookY: 0.0        // -1.0 (up)   .. 1.0 (down)
    property color eyeColor: "#FFFFFF"
    property color glowColor: "#E8F4FF"

    // Responsive sizing based on screen dimensions
    readonly property real baseSize: Math.max(96, Math.min(width, height) * 0.17)
    readonly property real eyeBaseW: baseSize * 0.84
    readonly property real eyeBaseH: baseSize * 1.18
    readonly property real eyeSpacing: baseSize * 0.56

    // Internal procedural state
    property real blinkScaleY: 1.0
    property real blinkScaleX: 1.0
    property real blinkOpacity: 1.0
    property real breatheY: 0.0
    property real faceTilt: 0.0
    property real bounceY: 0.0
    property real handTap: 0.0
    property bool isBlinking: false
    property bool pointerTracking: false

    // Data-driven expression presets (easy to extend with new moods later)
    readonly property var expressions: ({
        "neutral":  { sxL: 1.00, syL: 1.00, sxR: 1.00, syR: 1.00, rotL:  0, rotR:  0, yOffL:  0.00, yOffR:  0.00, glow: 0.32, hands: "none" },
        "curious":  { sxL: 1.04, syL: 1.10, sxR: 0.96, syR: 0.82, rotL: -5, rotR:  3, yOffL: -0.02, yOffR:  0.02, glow: 0.38, hands: "none" },
        "happy":    { sxL: 1.16, syL: 0.24, sxR: 1.16, syR: 0.24, rotL: -8, rotR:  8, yOffL:  0.00, yOffR:  0.00, glow: 0.44, hands: "none" },
        "sleepy":   { sxL: 1.04, syL: 0.40, sxR: 1.04, syR: 0.40, rotL:  4, rotR: -4, yOffL:  0.04, yOffR:  0.04, glow: 0.20, hands: "none" },
        "startled": { sxL: 1.12, syL: 1.16, sxR: 1.12, syR: 1.16, rotL:  9, rotR: -9, yOffL:  0.00, yOffR:  0.00, glow: 0.44, hands: "none" },
        "focused":  { sxL: 1.02, syL: 0.72, sxR: 1.02, syR: 0.72, rotL:  4, rotR: -4, yOffL:  0.02, yOffR:  0.02, glow: 0.34, hands: "none" },
        "scheming": { sxL: 0.98, syL: 0.56, sxR: 1.10, syR: 1.24, rotL: 12, rotR: -6, yOffL:  0.10, yOffR: -0.08, glow: 0.42, hands: "scheming" }
    })

    readonly property var currentExpr: expressions[mood] || expressions["neutral"]
    readonly property bool handsActive: currentExpr.hands !== "none"

    // Spring-damped gaze coordinates for organic saccades & settle
    property real smoothLookX: 0.0
    property real smoothLookY: 0.0

    Behavior on smoothLookX {
        SpringAnimation {
            spring: 3.4
            damping: 0.30
            mass: 1.0
        }
    }

    Behavior on smoothLookY {
        SpringAnimation {
            spring: 3.4
            damping: 0.30
            mass: 1.0
        }
    }

    Behavior on faceTilt {
        SpringAnimation {
            spring: 2.6
            damping: 0.34
            mass: 1.0
        }
    }

    onLookXChanged: smoothLookX = Math.max(-1.0, Math.min(1.0, lookX))
    onLookYChanged: smoothLookY = Math.max(-1.0, Math.min(1.0, lookY))

    // Public helpers for LockScreen integration
    function setMood(newMood: string): void {
        if (expressions[newMood] !== undefined) {
            mood = newMood;
        }
    }

    function lookAt(nx: real, ny: real): void {
        lookX = Math.max(-1.0, Math.min(1.0, nx));
        lookY = Math.max(-1.0, Math.min(1.0, ny));
    }

    function triggerBlink(doubleBlink: bool): void {
        if (!active || isBlinking) return;
        if (doubleBlink) {
            doubleBlinkAnim.restart();
        } else {
            singleBlinkAnim.restart();
        }
    }

    function reactTyping(hasText: bool): void {
        if (hasText) {
            setMood("focused");
            lookAt(0.0, 0.45);
            faceTilt = 2.0;
        } else {
            setMood("neutral");
            lookAt(0.0, 0.0);
            faceTilt = 0.0;
        }
    }

    function reactAuthError(): void {
        errorResetTimer.stop();
        setMood("startled");
        lookAt(0.0, 0.15);
        errorResetTimer.restart();
    }

    function reactAuthSuccess(): void {
        errorResetTimer.stop();
        setMood("happy");
        lookAt(0.0, -0.1);
        happyHopAnim.restart();
    }

    function resetIdle(): void {
        setMood("neutral");
        lookAt(0.0, 0.0);
        faceTilt = 0.0;
    }

    Timer {
        id: errorResetTimer
        interval: 1100
        repeat: false
        onTriggered: eyesRoot.resetIdle()
    }

    // Subtle idle breathing float
    SequentialAnimation {
        running: eyesRoot.active && eyesRoot.visible
        loops: Animation.Infinite
        NumberAnimation {
            target: eyesRoot
            property: "breatheY"
            from: -5
            to: 5
            duration: 2100
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: eyesRoot
            property: "breatheY"
            from: 5
            to: -5
            duration: 2100
            easing.type: Easing.InOutSine
        }
    }

    // Subtle fingertip-tapping / rubbing animation for scheming hands
    SequentialAnimation {
        running: eyesRoot.active && eyesRoot.visible && eyesRoot.handsActive
        loops: Animation.Infinite
        NumberAnimation {
            target: eyesRoot
            property: "handTap"
            from: 0.0
            to: 1.0
            duration: 380
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: eyesRoot
            property: "handTap"
            from: 1.0
            to: 0.0
            duration: 380
            easing.type: Easing.InOutSine
        }
    }

    // Natural single blink that completely closes the eyes
    SequentialAnimation {
        id: singleBlinkAnim
        onStarted: eyesRoot.isBlinking = true
        onStopped: {
            eyesRoot.blinkScaleY = 1.0;
            eyesRoot.blinkScaleX = 1.0;
            eyesRoot.blinkOpacity = 1.0;
            eyesRoot.isBlinking = false;
        }

        ParallelAnimation {
            NumberAnimation { target: eyesRoot; property: "blinkScaleY"; to: 0.0; duration: 80; easing.type: Easing.InQuad }
            NumberAnimation { target: eyesRoot; property: "blinkScaleX"; to: 1.08; duration: 80; easing.type: Easing.InQuad }
            NumberAnimation { target: eyesRoot; property: "blinkOpacity"; to: 0.0; duration: 75; easing.type: Easing.InQuad }
        }
        PauseAnimation { duration: 45 }
        ParallelAnimation {
            NumberAnimation { target: eyesRoot; property: "blinkScaleY"; to: 1.0; duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.35 }
            NumberAnimation { target: eyesRoot; property: "blinkScaleX"; to: 1.0; duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
            NumberAnimation { target: eyesRoot; property: "blinkOpacity"; to: 1.0; duration: 90; easing.type: Easing.OutQuad }
        }
    }

    // Cute double-blink with full close
    SequentialAnimation {
        id: doubleBlinkAnim
        onStarted: eyesRoot.isBlinking = true
        onStopped: {
            eyesRoot.blinkScaleY = 1.0;
            eyesRoot.blinkScaleX = 1.0;
            eyesRoot.blinkOpacity = 1.0;
            eyesRoot.isBlinking = false;
        }

        ParallelAnimation {
            NumberAnimation { target: eyesRoot; property: "blinkScaleY"; to: 0.0; duration: 70; easing.type: Easing.InQuad }
            NumberAnimation { target: eyesRoot; property: "blinkScaleX"; to: 1.08; duration: 70; easing.type: Easing.InQuad }
            NumberAnimation { target: eyesRoot; property: "blinkOpacity"; to: 0.0; duration: 65; easing.type: Easing.InQuad }
        }
        PauseAnimation { duration: 25 }
        ParallelAnimation {
            NumberAnimation { target: eyesRoot; property: "blinkScaleY"; to: 0.92; duration: 105; easing.type: Easing.OutQuad }
            NumberAnimation { target: eyesRoot; property: "blinkScaleX"; to: 1.00; duration: 105; easing.type: Easing.OutQuad }
            NumberAnimation { target: eyesRoot; property: "blinkOpacity"; to: 1.0; duration: 70; easing.type: Easing.OutQuad }
        }
        PauseAnimation { duration: 35 }
        ParallelAnimation {
            NumberAnimation { target: eyesRoot; property: "blinkScaleY"; to: 0.0; duration: 70; easing.type: Easing.InQuad }
            NumberAnimation { target: eyesRoot; property: "blinkScaleX"; to: 1.08; duration: 70; easing.type: Easing.InQuad }
            NumberAnimation { target: eyesRoot; property: "blinkOpacity"; to: 0.0; duration: 65; easing.type: Easing.InQuad }
        }
        PauseAnimation { duration: 40 }
        ParallelAnimation {
            NumberAnimation { target: eyesRoot; property: "blinkScaleY"; to: 1.0; duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
            NumberAnimation { target: eyesRoot; property: "blinkScaleX"; to: 1.0; duration: 165; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
            NumberAnimation { target: eyesRoot; property: "blinkOpacity"; to: 1.0; duration: 90; easing.type: Easing.OutQuad }
        }
    }

    // Joyful hop on unlock
    SequentialAnimation {
        id: happyHopAnim
        NumberAnimation { target: eyesRoot; property: "bounceY"; to: -18; duration: 110; easing.type: Easing.OutQuad }
        NumberAnimation { target: eyesRoot; property: "bounceY"; to: 0; duration: 140; easing.type: Easing.OutBounce }
    }

    // Randomized autonomous blink timer
    Timer {
        id: blinkScheduler
        interval: 2800
        running: eyesRoot.active && eyesRoot.visible
        repeat: true
        onTriggered: {
            if (eyesRoot.mood !== "happy") {
                let isDouble = Math.random() < 0.24;
                eyesRoot.triggerBlink(isDouble);
            }
            interval = 2200 + Math.floor(Math.random() * 3400);
        }
    }

    // Autonomous idle behavior sequencer (look left/right, curious tilt, scheming, center)
    Timer {
        id: idleBehaviorTimer
        interval: 2600
        running: eyesRoot.active && eyesRoot.visible
        repeat: true
        onTriggered: {
            if (eyesRoot.mood === "focused" || eyesRoot.mood === "startled" || eyesRoot.mood === "happy" || eyesRoot.pointerTracking) {
                interval = 1800;
                return;
            }

            let roll = Math.random();
            if (roll < 0.20) {
                eyesRoot.setMood("neutral");
                eyesRoot.lookAt(-0.78 - Math.random() * 0.18, (Math.random() - 0.5) * 0.25);
                eyesRoot.faceTilt = -4.0;
                interval = 1600 + Math.floor(Math.random() * 1400);
            } else if (roll < 0.40) {
                eyesRoot.setMood("neutral");
                eyesRoot.lookAt(0.78 + Math.random() * 0.18, (Math.random() - 0.5) * 0.25);
                eyesRoot.faceTilt = 4.0;
                interval = 1600 + Math.floor(Math.random() * 1400);
            } else if (roll < 0.58) {
                let dir = Math.random() < 0.5 ? -1 : 1;
                eyesRoot.setMood("curious");
                eyesRoot.lookAt(dir * 0.55, -0.30);
                eyesRoot.faceTilt = dir * 6.5;
                interval = 1900 + Math.floor(Math.random() * 1200);
            } else if (roll < 0.78) {
                // Mischievous scheming pose with miniature steepled hands
                eyesRoot.setMood("scheming");
                eyesRoot.lookAt(0.24, 0.08);
                eyesRoot.faceTilt = -5.5;
                interval = 2600 + Math.floor(Math.random() * 1400);
            } else if (roll < 0.88) {
                eyesRoot.setMood("neutral");
                eyesRoot.lookAt((Math.random() - 0.5) * 0.4, (Math.random() < 0.5 ? -0.45 : 0.35));
                eyesRoot.faceTilt = 0.0;
                interval = 1400 + Math.floor(Math.random() * 1000);
            } else {
                eyesRoot.setMood("neutral");
                eyesRoot.lookAt(0.0, 0.0);
                eyesRoot.faceTilt = 0.0;
                interval = 2200 + Math.floor(Math.random() * 1800);
            }
        }
    }

    // Center stage for the eye pair + miniature hands
    Item {
        id: faceStage
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -eyesRoot.height * 0.07 + eyesRoot.breatheY + eyesRoot.bounceY
        width: eyesRoot.eyeBaseW * 2 + eyesRoot.eyeSpacing
        height: eyesRoot.eyeBaseH
        rotation: eyesRoot.faceTilt + (eyesRoot.smoothLookX * 2.5)

        readonly property real gazeOffsetX: eyesRoot.smoothLookX * (eyesRoot.baseSize * 0.85)
        readonly property real gazeOffsetY: eyesRoot.smoothLookY * (eyesRoot.baseSize * 0.48)

        // Left Eye (true smooth oval via scaled circle)
        Item {
            id: leftEyeContainer
            readonly property real parallaxScale: 1.0 + Math.max(0, -eyesRoot.smoothLookX) * 0.055 - Math.max(0, eyesRoot.smoothLookX) * 0.045
            property real exprSx: eyesRoot.currentExpr.sxL
            property real exprSy: eyesRoot.currentExpr.syL
            property real exprYOff: eyesRoot.currentExpr.yOffL

            Behavior on exprSx { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on exprSy { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on exprYOff { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            readonly property real ovalW: eyesRoot.eyeBaseW * exprSx * parallaxScale
            readonly property real ovalH: eyesRoot.eyeBaseH * exprSy * parallaxScale

            width: ovalW
            height: ovalH
            x: (faceStage.width / 2 - eyesRoot.eyeSpacing / 2 - width) + faceStage.gazeOffsetX * (1.0 + (eyesRoot.smoothLookX < 0 ? 0.06 : -0.04))
            y: (faceStage.height - height) / 2 + faceStage.gazeOffsetY + exprYOff * eyesRoot.baseSize
            rotation: eyesRoot.currentExpr.rotL
            opacity: eyesRoot.blinkOpacity

            Behavior on rotation { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

            transform: Scale {
                origin.x: leftEyeContainer.width / 2
                origin.y: leftEyeContainer.height / 2
                xScale: eyesRoot.blinkScaleX
                yScale: eyesRoot.blinkScaleY
            }

            // Outer soft ambient halo
            Rectangle {
                anchors.centerIn: parent
                width: eyesRoot.baseSize * 1.18
                height: eyesRoot.baseSize * 1.18
                radius: width / 2
                color: Qt.rgba(eyesRoot.glowColor.r, eyesRoot.glowColor.g, eyesRoot.glowColor.b, eyesRoot.currentExpr.glow * 0.42)
                transform: Scale {
                    origin.x: (eyesRoot.baseSize * 1.18) / 2
                    origin.y: (eyesRoot.baseSize * 1.18) / 2
                    xScale: (leftEyeContainer.ovalW * 1.38) / (eyesRoot.baseSize * 1.18)
                    yScale: (leftEyeContainer.ovalH * 1.30) / (eyesRoot.baseSize * 1.18)
                }
            }

            // Inner luminous halo
            Rectangle {
                anchors.centerIn: parent
                width: eyesRoot.baseSize * 1.18
                height: eyesRoot.baseSize * 1.18
                radius: width / 2
                color: Qt.rgba(eyesRoot.glowColor.r, eyesRoot.glowColor.g, eyesRoot.glowColor.b, eyesRoot.currentExpr.glow)
                transform: Scale {
                    origin.x: (eyesRoot.baseSize * 1.18) / 2
                    origin.y: (eyesRoot.baseSize * 1.18) / 2
                    xScale: (leftEyeContainer.ovalW * 1.18) / (eyesRoot.baseSize * 1.18)
                    yScale: (leftEyeContainer.ovalH * 1.14) / (eyesRoot.baseSize * 1.18)
                }
            }

            // Main glowing white oval body
            Rectangle {
                anchors.centerIn: parent
                width: eyesRoot.baseSize * 1.18
                height: eyesRoot.baseSize * 1.18
                radius: width / 2
                color: eyesRoot.eyeColor
                transform: Scale {
                    origin.x: (eyesRoot.baseSize * 1.18) / 2
                    origin.y: (eyesRoot.baseSize * 1.18) / 2
                    xScale: leftEyeContainer.ovalW / (eyesRoot.baseSize * 1.18)
                    yScale: leftEyeContainer.ovalH / (eyesRoot.baseSize * 1.18)
                }
            }
        }

        // Right Eye (true smooth oval via scaled circle)
        Item {
            id: rightEyeContainer
            readonly property real parallaxScale: 1.0 + Math.max(0, eyesRoot.smoothLookX) * 0.055 - Math.max(0, -eyesRoot.smoothLookX) * 0.045
            property real exprSx: eyesRoot.currentExpr.sxR
            property real exprSy: eyesRoot.currentExpr.syR
            property real exprYOff: eyesRoot.currentExpr.yOffR

            Behavior on exprSx { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on exprSy { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on exprYOff { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            readonly property real ovalW: eyesRoot.eyeBaseW * exprSx * parallaxScale
            readonly property real ovalH: eyesRoot.eyeBaseH * exprSy * parallaxScale

            width: ovalW
            height: ovalH
            x: (faceStage.width / 2 + eyesRoot.eyeSpacing / 2) + faceStage.gazeOffsetX * (1.0 + (eyesRoot.smoothLookX > 0 ? 0.06 : -0.04))
            y: (faceStage.height - height) / 2 + faceStage.gazeOffsetY + exprYOff * eyesRoot.baseSize
            rotation: eyesRoot.currentExpr.rotR
            opacity: eyesRoot.blinkOpacity

            Behavior on rotation { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

            transform: Scale {
                origin.x: rightEyeContainer.width / 2
                origin.y: rightEyeContainer.height / 2
                xScale: eyesRoot.blinkScaleX
                yScale: eyesRoot.blinkScaleY
            }

            // Outer soft ambient halo
            Rectangle {
                anchors.centerIn: parent
                width: eyesRoot.baseSize * 1.18
                height: eyesRoot.baseSize * 1.18
                radius: width / 2
                color: Qt.rgba(eyesRoot.glowColor.r, eyesRoot.glowColor.g, eyesRoot.glowColor.b, eyesRoot.currentExpr.glow * 0.42)
                transform: Scale {
                    origin.x: (eyesRoot.baseSize * 1.18) / 2
                    origin.y: (eyesRoot.baseSize * 1.18) / 2
                    xScale: (rightEyeContainer.ovalW * 1.38) / (eyesRoot.baseSize * 1.18)
                    yScale: (rightEyeContainer.ovalH * 1.30) / (eyesRoot.baseSize * 1.18)
                }
            }

            // Inner luminous halo
            Rectangle {
                anchors.centerIn: parent
                width: eyesRoot.baseSize * 1.18
                height: eyesRoot.baseSize * 1.18
                radius: width / 2
                color: Qt.rgba(eyesRoot.glowColor.r, eyesRoot.glowColor.g, eyesRoot.glowColor.b, eyesRoot.currentExpr.glow)
                transform: Scale {
                    origin.x: (eyesRoot.baseSize * 1.18) / 2
                    origin.y: (eyesRoot.baseSize * 1.18) / 2
                    xScale: (rightEyeContainer.ovalW * 1.18) / (eyesRoot.baseSize * 1.18)
                    yScale: (rightEyeContainer.ovalH * 1.14) / (eyesRoot.baseSize * 1.18)
                }
            }

            // Main glowing white oval body
            Rectangle {
                anchors.centerIn: parent
                width: eyesRoot.baseSize * 1.18
                height: eyesRoot.baseSize * 1.18
                radius: width / 2
                color: eyesRoot.eyeColor
                transform: Scale {
                    origin.x: (eyesRoot.baseSize * 1.18) / 2
                    origin.y: (eyesRoot.baseSize * 1.18) / 2
                    xScale: rightEyeContainer.ovalW / (eyesRoot.baseSize * 1.18)
                    yScale: rightEyeContainer.ovalH / (eyesRoot.baseSize * 1.18)
                }
            }
        }

        // Miniature glowing white robot hands (scheming steepled-fingers posture)
        Item {
            id: handsRig
            readonly property real handUnit: eyesRoot.baseSize * 0.13
            anchors.horizontalCenter: parent.horizontalCenter
            y: faceStage.height + eyesRoot.baseSize * 0.24 + (eyesRoot.handsActive ? 0 : eyesRoot.baseSize * 0.35)
            width: handUnit * 9.5
            height: handUnit * 6.2
            opacity: eyesRoot.handsActive ? 1.0 : 0.0
            scale: eyesRoot.handsActive ? 1.0 : 0.65

            Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
            Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }

            // Left miniature hand (angled up-right, fingers curled inward)
            Item {
                id: leftHand
                x: handsRig.width * 0.10 + eyesRoot.handTap * handsRig.handUnit * 0.22
                y: handsRig.height * 0.12 - eyesRoot.handTap * handsRig.handUnit * 0.18
                width: handsRig.handUnit * 4.4
                height: handsRig.handUnit * 4.8
                rotation: -14 + eyesRoot.handTap * 4.5

                // Soft palm glow
                Rectangle {
                    x: -handsRig.handUnit * 0.3
                    y: handsRig.handUnit * 1.3
                    width: handsRig.handUnit * 3.1
                    height: handsRig.handUnit * 3.5
                    radius: handsRig.handUnit * 1.5
                    color: Qt.rgba(eyesRoot.glowColor.r, eyesRoot.glowColor.g, eyesRoot.glowColor.b, 0.22)
                }

                // Palm / wrist base
                Rectangle {
                    x: 0
                    y: handsRig.handUnit * 1.6
                    width: handsRig.handUnit * 2.4
                    height: handsRig.handUnit * 2.9
                    radius: handsRig.handUnit * 1.2
                    color: eyesRoot.eyeColor
                    rotation: -18
                }

                // Thumb (curled up-right)
                Rectangle {
                    x: handsRig.handUnit * 1.1
                    y: handsRig.handUnit * 0.4
                    width: handsRig.handUnit * 2.1
                    height: handsRig.handUnit * 0.92
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: -24
                }

                // Top finger
                Rectangle {
                    x: handsRig.handUnit * 1.45
                    y: handsRig.handUnit * 1.25
                    width: handsRig.handUnit * 2.35
                    height: handsRig.handUnit * 0.88
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: -8
                }

                // Middle finger
                Rectangle {
                    x: handsRig.handUnit * 1.55
                    y: handsRig.handUnit * 2.20
                    width: handsRig.handUnit * 2.40
                    height: handsRig.handUnit * 0.88
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: 6
                }

                // Bottom finger
                Rectangle {
                    x: handsRig.handUnit * 1.25
                    y: handsRig.handUnit * 3.12
                    width: handsRig.handUnit * 2.10
                    height: handsRig.handUnit * 0.84
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: 18
                }
            }

            // Right miniature hand (angled up-left, fingers interleaved/meeting left fingertips)
            Item {
                id: rightHand
                x: handsRig.width * 0.44 - eyesRoot.handTap * handsRig.handUnit * 0.22
                y: handsRig.height * 0.16 + eyesRoot.handTap * handsRig.handUnit * 0.18
                width: handsRig.handUnit * 4.4
                height: handsRig.handUnit * 4.8
                rotation: 14 - eyesRoot.handTap * 4.5

                // Soft palm glow
                Rectangle {
                    x: handsRig.handUnit * 1.5
                    y: handsRig.handUnit * 1.3
                    width: handsRig.handUnit * 3.1
                    height: handsRig.handUnit * 3.5
                    radius: handsRig.handUnit * 1.5
                    color: Qt.rgba(eyesRoot.glowColor.r, eyesRoot.glowColor.g, eyesRoot.glowColor.b, 0.22)
                }

                // Palm / wrist base
                Rectangle {
                    x: handsRig.handUnit * 1.9
                    y: handsRig.handUnit * 1.6
                    width: handsRig.handUnit * 2.4
                    height: handsRig.handUnit * 2.9
                    radius: handsRig.handUnit * 1.2
                    color: eyesRoot.eyeColor
                    rotation: 18
                }

                // Thumb (curled up-left to meet left thumb)
                Rectangle {
                    x: handsRig.handUnit * 1.15
                    y: handsRig.handUnit * 0.35
                    width: handsRig.handUnit * 2.1
                    height: handsRig.handUnit * 0.92
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: 24
                }

                // Top finger (interleaved slightly below left top finger)
                Rectangle {
                    x: handsRig.handUnit * 0.55
                    y: handsRig.handUnit * 1.55
                    width: handsRig.handUnit * 2.35
                    height: handsRig.handUnit * 0.88
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: 8
                }

                // Middle finger
                Rectangle {
                    x: handsRig.handUnit * 0.45
                    y: handsRig.handUnit * 2.52
                    width: handsRig.handUnit * 2.40
                    height: handsRig.handUnit * 0.88
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: -6
                }

                // Bottom finger
                Rectangle {
                    x: handsRig.handUnit * 0.95
                    y: handsRig.handUnit * 3.40
                    width: handsRig.handUnit * 2.10
                    height: handsRig.handUnit * 0.84
                    radius: height / 2
                    color: eyesRoot.eyeColor
                    rotation: -18
                }
            }
        }
    }
}
