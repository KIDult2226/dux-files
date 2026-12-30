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
    property int flickClicked: -1
    property int listClicked: -1
    property int gridClicked: -1
    property bool ready: false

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
        height: 1020
        visible: true

        Column {
            spacing: 12
            anchors.fill: parent
            anchors.margins: 10

            DFlickable {
                id: flick
                width: parent.width
                height: 300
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
                        text: "Flick " + index
                        StateLayer { control: parent }
                        onClicked: root.flickClicked = index
                    }
                }
            }

            DListView {
                id: list
                width: parent.width
                height: 300
                clip: true
                model: 40
                delegate: StyledButton {
                    required property int index
                    width: list.width
                    height: 60
                    text: "List " + index
                    StateLayer { control: parent }
                    onClicked: root.listClicked = index
                }
            }

            DGridView {
                id: grid
                width: parent.width
                height: 300
                clip: true
                model: 80
                cellWidth: 200
                cellHeight: 80
                delegate: StyledButton {
                    required property int index
                    width: grid.cellWidth - 4
                    height: 60
                    text: "Grid " + index
                    StateLayer { control: parent }
                    onClicked: root.gridClicked = index
                }
            }
        }
    }

    Component.onCompleted: { DC.Style.theme = Theme; root.ready = true; }

    TestCase {
        name: "TouchScrollStop"
        when: root.ready

        function touchTap(v, x, y) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(30);
            seq.release(0, v, x, y);
            seq.commit();
            wait(200);
        }

        function swipeUp(view, x, startY) {
            const v = win.contentItem;
            const p = view.mapToItem(v, x, startY);
            const seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(10);
            for (let step = 1; step <= 5; step++) {
                seq.move(0, v, p.x, p.y - 30 * step);
                seq.commit();
                wait(8);
            }
            seq.release(0, v, p.x, p.y - 150);
            seq.commit();
            wait(40);
        }

        function waitUntilRest(view) {
            let last = -1;
            for (let i = 0; i < 20; i++) {
                if (Math.abs(view.contentY - last) < 0.5 && !view.moving)
                    return;
                last = view.contentY;
                wait(100);
            }
        }

        function test_flickable_swipe_and_stop_tap_do_not_click() {
            flick.contentY = 0;
            root.flickClicked = -1;
            wait(100);
            swipeUp(flick, flick.width / 2, 240);
            check("flickable swipe does not click", root.flickClicked, -1);
            const v = win.contentItem;
            const q = flick.mapToItem(v, flick.width / 2, 100);
            touchTap(v, q.x, q.y);
            log.info("flickable contentY=" + flick.contentY + " clicked=" + root.flickClicked);
            check("flickable stop tap during fling does not click", root.flickClicked, -1);
            waitUntilRest(flick);
            const r = flick.mapToItem(v, flick.width / 2, 100);
            touchTap(v, r.x, r.y);
            log.info("flickable after rest clicked=" + root.flickClicked);
            check("flickable tap after rest clicks", root.flickClicked >= 0, true);
        }

        function test_list_swipe_and_stop_tap_do_not_click() {
            list.contentY = 0;
            root.listClicked = -1;
            wait(100);
            swipeUp(list, list.width / 2, 240);
            check("list swipe does not click", root.listClicked, -1);
            const v = win.contentItem;
            const q = list.mapToItem(v, list.width / 2, 100);
            touchTap(v, q.x, q.y);
            log.info("list contentY=" + list.contentY + " clicked=" + root.listClicked);
            check("list stop tap during fling does not click", root.listClicked, -1);
            waitUntilRest(list);
            const r = list.mapToItem(v, list.width / 2, 100);
            touchTap(v, r.x, r.y);
            log.info("list after rest clicked=" + root.listClicked);
            check("list tap after rest clicks", root.listClicked >= 0, true);
        }

        function test_grid_swipe_and_stop_tap_do_not_click() {
            grid.contentY = 0;
            root.gridClicked = -1;
            wait(100);
            swipeUp(grid, grid.width / 2, 240);
            check("grid swipe does not click", root.gridClicked, -1);
            const v = win.contentItem;
            const q = grid.mapToItem(v, grid.width / 2, 100);
            touchTap(v, q.x, q.y);
            log.info("grid contentY=" + grid.contentY + " clicked=" + root.gridClicked);
            check("grid stop tap during fling does not click", root.gridClicked, -1);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
