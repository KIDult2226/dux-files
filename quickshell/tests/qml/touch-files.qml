pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import Quickshell
import qs.Services
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.FileBrowser
import qs.DCommon.Widgets

ShellRoot {
    id: root

    readonly property var log: Log.scoped("fixture")
    property int failures: 0
    property var activated: []
    property int fakeWatches: 0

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
        width: 1100
        height: 760
        visible: true

        FileBrowserView {
            id: browser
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
        browser.navigate("/home/me");
    }

    TestCase {
        name: "TouchFiles"
        when: true

        SignalSpy { id: menuSpy; signalName: "itemMenuRequested" }
        SignalSpy { id: activatedSpy; signalName: "itemTouchTapped" }
        SignalSpy { id: dragSpy; signalName: "itemDragStarted" }
        SignalSpy { id: longSpy; signalName: "itemLongPressed" }

        function viewFor(mode) {
            return mode === "columns" ? (browser.body.view?.activeList ?? null) : browser.body.view;
        }

        function settle(v) {
            let last = null;
            for (let i = 0; i < 50; i++) {
                if (last !== null && Math.abs(v.contentY - last) < 0.01 && !v.moving && !v.flicking)
                    return;
                last = v.contentY;
                wait(50);
            }
        }

        function touchTap(v, x, y) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(40);
            seq.release(0, v, x, y);
            seq.commit();
            wait(120);
        }

        function touchLong(v, x, y) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(40);
            // A finger is never perfectly still; stay below the drag threshold.
            seq.move(0, v, x + 2, y);
            seq.commit();
            wait(40);
            seq.move(0, v, x, y - 2);
            seq.commit();
            wait(600);
            seq.release(0, v, x, y - 2);
            seq.commit();
            wait(120);
        }

        function touchScroll(v, x, y, dy) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(30);
            for (let step = 1; step <= 12; step++) {
                seq.move(0, v, x, y - dy * step / 12);
                seq.commit();
                wait(15);
            }
            seq.release(0, v, x, y - dy);
            seq.commit();
            wait(200);
            settle(v);
        }

        function pointIn(v, item) {
            return item.mapToItem(v, item.width / 2, item.height / 2);
        }

        function visibleAt(v, y) {
            const contentY = v.contentY + y;
            const index = v.indexAt(v.width / 2, contentY);
            const item = v.itemAt(v.width / 2, contentY);
            return {
                "index": index,
                "item": item
            };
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

        function prepare(mode) {
            browser.viewMode = mode;
            browser.navigate("/home/me");
            browser.selection.clear();
            browser.body.touchSelection = false;
            browser.body._lastTouchActivationPath = "";
            browser.body._lastTouchActivationTime = 0;
            root.activated = [];
            tryVerify(() => modeViewReady(mode) && viewFor(mode).count > 0);
            const v = viewFor(mode);
            v.positionViewAtBeginning();
            tryVerify(() => visibleAt(v, v.height / 2).item !== null);
            settle(v);
            menuSpy.target = browser.body;
            menuSpy.clear();
            activatedSpy.target = v;
            activatedSpy.clear();
            dragSpy.target = v;
            dragSpy.clear();
            longSpy.target = v;
            longSpy.clear();
            return v;
        }

        function test_grid_list_columns() {
            for (const mode of ["grid", "list", "columns"]) {
                let v = prepare(mode);
                const target = visibleAt(v, v.height / 2);
                check(mode + " has a visible row", target.item !== null, true);
                const p = pointIn(v, target.item);
                touchTap(v, p.x, p.y);
                check(mode + " tap opens the row under the finger", root.activated, ["/home/me/" + browser.body.directory.entries.get(target.index).name]);
                check(mode + " tap fires the view signal", activatedSpy.count, 1);

                v = prepare(mode);
                const held = visibleAt(v, v.height / 2);
                const hp = pointIn(v, held.item);
                touchLong(v, hp.x, hp.y);
                check(mode + " long press selects the held row", browser.selection.paths, ["/home/me/" + browser.body.directory.entries.get(held.index).name]);
                check(mode + " long press enters touch selection", browser.body.touchSelection, true);
                check(mode + " long press opens no menu", [menuSpy.count, longSpy.count], [0, 0]);

                const next = visibleAt(v, v.height / 2 + (v.cellHeight ?? v.rowHeight ?? 60));
                if (next.item !== null && next.index !== held.index) {
                    const np = pointIn(v, next.item);
                    touchTap(v, np.x, np.y);
                    check(mode + " second touch tap toggles", browser.selection.paths.length, 2);
                    check(mode + " touch selection survives the toggle", browser.body.touchSelection, true);
                    check(mode + " no activation while selecting", root.activated, []);
                }

                v = prepare(mode);
                const before = v.contentY;
                touchScroll(v, v.width / 2, v.height - 30, 220);
                check(mode + " touch drag scrolls", v.contentY > before, true);
                check(mode + " drag does not open or activate", [root.activated, menuSpy.count], [[], 0]);
                const after = visibleAt(v, v.height / 2);
                if (after.item !== null && after.index >= 0) {
                    const ap = pointIn(v, after.item);
                    touchTap(v, ap.x, ap.y);
                    check(mode + " tap after scroll opens the visible row", root.activated, ["/home/me/" + browser.body.directory.entries.get(after.index).name]);
                }
            }
        }

        function test_long_press_drag_modes() {
            for (const mode of ["list", "columns"]) {
                const v = prepare(mode);
                const target = visibleAt(v, v.height / 2);
                const p = pointIn(v, target.item);
                const seq = touchEvent(v);
                seq.press(0, v, p.x, p.y);
                seq.commit();
                wait(560);
                check(mode + " long press drag selects the held row", browser.selection.paths, ["/home/me/" + browser.body.directory.entries.get(target.index).name]);
                check(mode + " long press drag shows the draggable ghost preview", target.item.touchGhostVisible, true);
                check(mode + " long press drag opens no menu yet", [menuSpy.count, longSpy.count], [0, 0]);
                for (let step = 1; step <= 4; step++) {
                    seq.move(0, v, p.x, p.y - 15 * step);
                    seq.commit();
                    wait(10);
                }
                seq.release(0, v, p.x, p.y - 60);
                seq.commit();
                wait(120);
                check(mode + " long press drag starts file drag", dragSpy.count, 1);
                check(mode + " long press drag hides preview once native drag starts", target.item.touchGhostVisible, false);
                check(mode + " long press drag opens no menu", [menuSpy.count, longSpy.count], [0, 0]);
                check(mode + " long press drag activates nothing", root.activated, []);
            }
        }

        function test_double_tap_opens_once() {
            const v = prepare("grid");
            const target = visibleAt(v, v.height / 2);
            const p = pointIn(v, target.item);
            const seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(20);
            seq.release(0, v, p.x, p.y);
            seq.commit();
            wait(30);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(20);
            seq.release(0, v, p.x, p.y);
            seq.commit();
            wait(150);
            check("two quick taps open the entry once", root.activated.length, 1);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
