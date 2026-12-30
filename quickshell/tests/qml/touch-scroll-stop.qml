pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import Quickshell
import qs.Common
import qs.Services
import qs.DCommon.Common as DC
import qs.DCommon.FileBrowser
import qs.DCommon.Widgets

ShellRoot {
    id: root

    readonly property var log: Log.scoped("fixture")
    property int failures: 0
    property int flickClicked: -1
    property int listClicked: -1
    property int gridClicked: -1
    property int horizClicked: -1
    property bool showBrowser: false
    property var activated: []
    property int fakeWatches: 0
    property bool ready: false

    function check(label, actual, expected) {
        if (JSON.stringify(actual) === JSON.stringify(expected)) {
            log.info("ok " + label);
            return;
        }
        failures++;
        log.error("FAIL " + label + ": got " + JSON.stringify(actual) + " want " + JSON.stringify(expected));
    }

    function entry(dir, name) {
        return {
            "name": name,
            "displayName": "",
            "path": dir + "/" + name,
            "isDir": true,
            "untrusted": false,
            "isSymlink": false,
            "symlinkTarget": "",
            "symlinkBroken": false,
            "size": 0,
            "mtimeMs": 1000,
            "ctimeMs": 1000,
            "mode": "drwxr-xr-x",
            "owner": "me",
            "group": "me",
            "hidden": false,
            "isExecutable": false,
            "extension": "",
            "mime": "inode/directory",
            "iconName": "folder",
            "thumbnail": "",
            "thumbnailable": false,
            "unreadable": false
        };
    }

    readonly property var tree: {
        const out = {};
        out["/home/me"] = [];
        for (let i = 0; i < 80; i++)
            out["/home/me"].push(entry("/home/me", "folder" + i));
        return out;
    }

    readonly property QtObject fakeService: QtObject {
        property bool connected: true
        property var userDirs: [{
            "key": "home",
            "path": "/home/me",
            "name": "Home",
            "iconName": "user-home"
        }]

        signal watchEvent(var data)

        function watch(path, options, callback) {
            root.fakeWatches++;
            const entries = root.tree[path] ?? [];
            callback({
                "watchId": "w" + root.fakeWatches,
                "topic": "files:w" + root.fakeWatches,
                "watching": true,
                "pollOnFocus": false,
                "path": path,
                "total": entries.length,
                "cursor": "",
                "entries": entries
            });
        }
        function page(watchId, options, callback) { callback({}); }
        function unwatch(watchId) {}
        function thumbnails(paths, size, watchId, callback) { callback({ "results": [] }); }
        function icons(paths, callback) { callback({}); }
        function stat(path, callback) { callback({ "entry": entry("/home/me", "folder0") }); }
        function count(paths, includeHidden, callback) { callback({ "counts": {} }); }
        function preview(path, maxBytes, callback) { callback({ "text": "", "binary": false, "truncated": false, "size": 0 }); }
    }

    FloatingWindow {
        id: win
        width: 720
        height: 1020
        visible: true

        Column {
            visible: !root.showBrowser
            spacing: 12
            anchors.fill: parent
            anchors.margins: 10

            DFlickable {
                id: flick
                width: parent.width
                height: 240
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
                height: 240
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
                height: 240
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

            DHorizontalList {
                id: horiz
                width: parent.width
                height: 120
                model: 40
                spacing: 8
                delegate: StyledButton {
                    required property int index
                    width: 140
                    height: 100
                    text: "Horiz " + index
                    StateLayer { control: parent }
                    onClicked: root.horizClicked = index
                }
            }
        }

        FileBrowserView {
            id: browser
            visible: root.showBrowser
            anchors.fill: parent
            backend: root.fakeService
            showSidebar: false
            showNavigation: false
            viewMode: "grid"
            dragEnabled: true
            onActivateRequested: entry => root.activated.push(entry.path)
        }
    }

    Component.onCompleted: {
        DC.Style.theme = Theme;
        DC.I18n.backend = I18n;
        DC.Paths.backend = Paths;
        DC.Log.backend = Log;
        root.ready = true;
    }

    TestCase {
        name: "TouchScrollStop"
        when: root.ready

        function touchTap(v, x, y, waitAfter = 140) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(30);
            seq.release(0, v, x, y);
            seq.commit();
            wait(waitAfter);
        }

        function swipeUp(view, x, startY, dist = 160, steps = 5, stepWait = 8, afterWait = 24) {
            const v = win.contentItem;
            const p = view.mapToItem(v, x, startY);
            const seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(10);
            for (let step = 1; step <= steps; step++) {
                seq.move(0, v, p.x, p.y - dist * step / steps);
                seq.commit();
                wait(stepWait);
            }
            seq.release(0, v, p.x, p.y - dist);
            seq.commit();
            wait(afterWait);
        }

        function swipeLeft(view, startX, y, dist = 200, steps = 5, stepWait = 8, afterWait = 24) {
            const v = win.contentItem;
            const p = view.mapToItem(v, startX, y);
            const seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(10);
            for (let step = 1; step <= steps; step++) {
                seq.move(0, v, p.x - dist * step / steps, p.y);
                seq.commit();
                wait(stepWait);
            }
            seq.release(0, v, p.x - dist, p.y);
            seq.commit();
            wait(afterWait);
        }

        function catchAndDragUp(view, x, startY, dist = 140) {
            const v = win.contentItem;
            const p = view.mapToItem(v, x, startY);
            const seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(10);
            for (let step = 1; step <= 5; step++) {
                seq.move(0, v, p.x, p.y - dist * step / 5);
                seq.commit();
                wait(10);
            }
            seq.release(0, v, p.x, p.y - dist);
            seq.commit();
            wait(140);
        }

        function waitUntilRest(view) {
            let last = null;
            for (let i = 0; i < 25; i++) {
                if (last !== null && Math.abs(view.contentY - last) < 0.5 && !view.moving && !view.flicking && !(view.isMomentumActive === true))
                    return;
                last = view.contentY;
                wait(50);
            }
        }

        function waitUntilRestX(view) {
            let last = null;
            for (let i = 0; i < 25; i++) {
                if (last !== null && Math.abs(view.contentX - last) < 0.5 && !view.moving && !view.flicking && !(view.isMomentumActive === true))
                    return;
                last = view.contentX;
                wait(50);
            }
        }

        function test_flickable_swipe_and_stop_tap_do_not_click() {
            root.showBrowser = false;
            flick.contentY = 0;
            root.flickClicked = -1;
            wait(60);
            swipeUp(flick, flick.width / 2, 200);
            check("flickable swipe moves", flick.contentY > 0, true);
            check("flickable swipe does not click", root.flickClicked, -1);
            const v = win.contentItem;
            const q = flick.mapToItem(v, flick.width / 2, 100);
            touchTap(v, q.x, q.y);
            log.info("flickable contentY=" + flick.contentY + " clicked=" + root.flickClicked);
            check("flickable stop tap during fling does not click", root.flickClicked, -1);
            waitUntilRest(flick);
            const r = flick.mapToItem(v, flick.width / 2, 100);
            touchTap(v, r.x, r.y);
            check("flickable tap after rest clicks", root.flickClicked >= 0, true);
        }

        function test_list_swipe_stop_and_catch_drag() {
            root.showBrowser = false;
            list.contentY = 0;
            root.listClicked = -1;
            wait(60);
            swipeUp(list, list.width / 2, 200);
            check("list swipe moves", list.contentY > 0, true);
            check("list swipe does not click", root.listClicked, -1);
            const v = win.contentItem;
            const q = list.mapToItem(v, list.width / 2, 100);
            touchTap(v, q.x, q.y);
            check("list stop tap during fling does not click", root.listClicked, -1);
            waitUntilRest(list);
            const r = list.mapToItem(v, list.width / 2, 100);
            touchTap(v, r.x, r.y);
            check("list tap after rest clicks", root.listClicked >= 0, true);

            // Catch inertia and immediately drag further without lifting.
            list.contentY = 0;
            root.listClicked = -1;
            wait(40);
            swipeUp(list, list.width / 2, 200, 160, 5, 8, 20);
            const beforeCatch = list.contentY;
            catchAndDragUp(list, list.width / 2, 190, 140);
            check("list catch-and-drag advances contentY", list.contentY > beforeCatch, true);
            check("list catch-and-drag does not click", root.listClicked, -1);
        }

        function test_grid_swipe_stop_and_catch_drag() {
            root.showBrowser = false;
            grid.contentY = 0;
            root.gridClicked = -1;
            wait(60);
            swipeUp(grid, grid.width / 2, 200);
            check("grid swipe moves", grid.contentY > 0, true);
            check("grid swipe does not click", root.gridClicked, -1);
            const v = win.contentItem;
            const q = grid.mapToItem(v, 100, 100);
            touchTap(v, q.x, q.y);
            check("grid stop tap during fling does not click", root.gridClicked, -1);
            waitUntilRest(grid);
            const r = grid.mapToItem(v, 100, 100);
            touchTap(v, r.x, r.y);
            check("grid tap after rest clicks", root.gridClicked >= 0, true);

            // Catch inertia and immediately drag further without lifting.
            grid.contentY = 0;
            root.gridClicked = -1;
            wait(40);
            swipeUp(grid, 100, 200, 160, 5, 8, 20);
            const beforeCatch = grid.contentY;
            catchAndDragUp(grid, 100, 190, 140);
            check("grid catch-and-drag advances contentY", grid.contentY > beforeCatch, true);
            check("grid catch-and-drag does not click", root.gridClicked, -1);
        }

        function test_horizontal_list_swipe_and_stop_tap() {
            root.showBrowser = false;
            horiz.contentX = 0;
            root.horizClicked = -1;
            wait(60);
            swipeLeft(horiz, horiz.width - 80, horiz.height / 2);
            check("horiz swipe moves", horiz.contentX > 0, true);
            check("horiz swipe does not click", root.horizClicked, -1);
            const v = win.contentItem;
            const q = horiz.mapToItem(v, horiz.width / 2, horiz.height / 2);
            touchTap(v, q.x, q.y);
            check("horiz stop tap during fling does not click", root.horizClicked, -1);
            waitUntilRestX(horiz);
            const r = horiz.mapToItem(v, 100, horiz.height / 2);
            touchTap(v, r.x, r.y);
            check("horiz tap after rest clicks", root.horizClicked >= 0, true);
        }

        function viewFor(mode) {
            return mode === "columns" ? (browser.body.view?.activeList ?? null) : browser.body.view;
        }

        function modeViewReady(mode) {
            const v = browser.body.view;
            if (!v)
                return false;
            if (mode === "grid")
                return v.minimumCellWidth !== undefined;
            if (mode === "list")
                return v.rowPitch !== undefined && v.minimumCellWidth === undefined;
            return v.activeList !== undefined && v.activeList !== null;
        }

        function visibleAt(view, y) {
            for (const offset of [0, 12, -12, 24, -24]) {
                const probeY = y + offset;
                const contentY = view.contentY + probeY;
                const index = view.indexAt(view.width / 2, contentY);
                const item = view.itemAt(view.width / 2, contentY);
                if (item !== null && index >= 0)
                    return { "index": index, "item": item };
            }
            log.info("visibleAt miss contentY=" + view.contentY + " moving=" + view.moving + " flicking=" + view.flicking + " momentum=" + view.isMomentumActive);
            return { "index": -1, "item": null };
        }

        function test_file_browser_scroll_stop_all_modes() {
            root.showBrowser = true;
            for (const mode of ["grid", "list", "columns"]) {
                browser.viewMode = mode;
                browser.navigate("/home/me");
                browser.selection.clear();
                browser.body.touchSelection = false;
                browser.body._lastTouchActivationPath = "";
                browser.body._lastTouchActivationTime = 0;
                root.activated = [];
                tryVerify(() => modeViewReady(mode) && viewFor(mode).count > 0);
                const view = viewFor(mode);
                view.positionViewAtBeginning();
                tryVerify(() => visibleAt(view, view.height / 2).item !== null);
                waitUntilRest(view);

                const before = view.contentY;
                swipeUp(view, view.width / 2, view.height - 60, 260, 8, 8, 20);
                check("browser " + mode + " swipe moves", view.contentY > before, true);
                check("browser " + mode + " swipe does not activate", [root.activated, browser.selection.paths], [[], []]);

                const mid = view.mapToItem(win.contentItem, view.width / 2, view.height / 2);
                touchTap(win.contentItem, mid.x, mid.y, 120);
                check("browser " + mode + " stop tap does not activate or select", [root.activated, browser.selection.paths], [[], []]);

                waitUntilRest(view);
                const after = visibleAt(view, view.height / 2);
                check("browser " + mode + " has visible row after stop", after.item !== null, true);
                if (after.item !== null) {
                    const ap = after.item.mapToItem(win.contentItem, after.item.width / 2, after.item.height / 2);
                    touchTap(win.contentItem, ap.x, ap.y, 140);
                    check("browser " + mode + " tap after rest activates once", root.activated.length, 1);
                }
            }
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
