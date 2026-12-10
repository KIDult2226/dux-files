pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.DCommon.Widgets

ShellRoot {
    id: root

    readonly property var log: Log.scoped("fixture")
    property int failures: 0
    property int clickedRow: -1
    property int controlClicks: 0
    property int touchLongs: 0
    property int middleTaps: 0

    function check(label, actual, expected) {
        if (JSON.stringify(actual) === JSON.stringify(expected)) {
            log.info("ok " + label);
            return;
        }
        failures++;
        log.error("FAIL " + label + ": got " + JSON.stringify(actual) + " want " + JSON.stringify(expected));
    }

    FloatingWindow {
        id: win
        width: 700
        height: 760
        visible: true

        Column {
            spacing: 16
            anchors.fill: parent
            anchors.margins: 10

            DFlickable {
                id: flick
                width: parent.width
                height: 430
                contentWidth: width
                contentHeight: 40 * 60
                clip: true

                Repeater {
                    model: 40
                    StyledButton {
                        required property int index
                        y: index * 60
                        width: flick.width
                        height: 60
                        text: "Row " + index
                        StateLayer { control: parent }
                        onClicked: root.clickedRow = index
                    }
                }
            }

            StyledButton {
                id: control
                width: parent.width
                height: 56
                text: "Control"
                property bool touchLongPressed: false
                StateLayer { control: control }
                onClicked: {
                    if (touchLongPressed)
                        return;
                    root.controlClicks++;
                }

                TapHandler {
                    acceptedDevices: PointerDevice.TouchScreen
                    longPressThreshold: 0.5
                    onLongPressed: {
                        control.touchLongPressed = true;
                        root.touchLongs++;
                    }
                    onPressedChanged: {
                        if (!pressed) {
                            Qt.callLater(() => {
                                control.touchLongPressed = false;
                            });
                        }
                    }
                }

                TapHandler {
                    acceptedButtons: Qt.MiddleButton
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onTapped: root.middleTaps++
                }
            }
        }
    }

    Component.onCompleted: { DC.Style.theme = Theme; }

    TestCase {
        name: "TouchWidgets"
        when: true

        function touchTap(v, x, y) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(40);
            seq.release(0, v, x, y);
            seq.commit();
            wait(120);
        }

        function test_control_touch() {
            root.controlClicks = 0;
            root.middleTaps = 0;
            const p = control.mapToItem(win.contentItem, control.width / 2, control.height / 2);
            touchTap(win.contentItem, p.x, p.y);
            check("touch tap on a controlled button clicks it", root.controlClicks, 1);
            check("touch tap does not trigger the middle handler", root.middleTaps, 0);
        }

        function test_control_long() {
            root.touchLongs = 0;
            root.controlClicks = 0;
            const p = control.mapToItem(win.contentItem, control.width / 2, control.height / 2);
            const seq = touchEvent(win.contentItem);
            seq.press(0, win.contentItem, p.x, p.y);
            seq.commit();
            wait(650);
            seq.release(0, win.contentItem, p.x, p.y);
            seq.commit();
            wait(120);
            check("touch long press reaches a controlled button handler", root.touchLongs, 1);
            check("long press does not also click", root.controlClicks, 0);
        }

        function test_flickable_row_hit_after_scroll() {
            root.clickedRow = -1;
            flick.contentY = 160;
            wait(150);
            const y = 100;
            const expected = Math.floor((flick.contentY + y) / 60);
            const p = flick.mapToItem(win.contentItem, flick.width / 2, y);
            touchTap(win.contentItem, p.x, p.y);
            check("tap after scroll hits the row under the finger", root.clickedRow, expected);
        }

        function test_flickable_drag() {
            flick.contentY = 0;
            root.clickedRow = -1;
            wait(100);
            const seq = touchEvent(win.contentItem);
            const p = flick.mapToItem(win.contentItem, flick.width / 2, 380);
            seq.press(0, win.contentItem, p.x, p.y);
            seq.commit();
            wait(30);
            for (let step = 1; step <= 10; step++) {
                seq.move(0, win.contentItem, p.x, p.y - 25 * step);
                seq.commit();
                wait(15);
            }
            seq.release(0, win.contentItem, p.x, 130);
            seq.commit();
            wait(300);
            check("touch drag scrolls the flickable", flick.contentY > 0, true);
            check("touch drag does not click a row", root.clickedRow, -1);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
