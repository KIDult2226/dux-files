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
        name: "TouchGestures"
        when: true

        SignalSpy { id: menuSpy; signalName: "itemMenuRequested" }
        SignalSpy { id: dragSpy; signalName: "itemDragStarted" }
        SignalSpy { id: longSpy; signalName: "itemLongPressed" }

        function settle(v) {
            for (let i = 0; i < 40; i++) {
                if (!v.moving && !v.flicking)
                    return;
                wait(40);
            }
        }

        function visibleAt(v, y) {
            const contentY = v.contentY + y;
            return {
                "index": v.indexAt(v.width / 2, contentY),
                "item": v.itemAt(v.width / 2, contentY)
            };
        }

        function pointIn(v, item) {
            return item.mapToItem(v, item.width / 2, item.height / 2);
        }

        function prepare() {
            browser.viewMode = "grid";
            browser.navigate("/home/me");
            browser.selection.clear();
            browser.body.touchSelection = false;
            browser.body.suppressTouchTap = false;
            browser.body._lastTouchActivationPath = "";
            browser.body._lastTouchActivationTime = 0;
            root.activated = [];
            tryVerify(() => browser.body.view?.minimumCellWidth !== undefined && browser.body.view.count > 0);
            const v = browser.body.view;
            v.positionViewAtBeginning();
            tryVerify(() => visibleAt(v, v.height / 2).item !== null);
            settle(v);
            menuSpy.target = browser.body;
            menuSpy.clear();
            dragSpy.target = v;
            dragSpy.clear();
            longSpy.target = v;
            longSpy.clear();
            return v;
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
            wait(540);
            seq.release(0, v, x, y);
            seq.commit();
            wait(80);
        }

        function touchTwoFingerTap(v, x1, y1, x2, y2) {
            const seq = touchEvent(v);
            seq.press(0, v, x1, y1);
            seq.press(1, v, x2, y2);
            seq.commit();
            wait(20);
            seq.move(0, v, x1 + 2, y1);
            seq.move(1, v, x2 - 2, y2);
            seq.commit();
            wait(20);
            seq.release(0, v, x1 + 2, y1);
            seq.release(1, v, x2 - 2, y2);
            seq.commit();
            wait(35);
        }

        function test_long_press_release_and_small_move() {
            let v = prepare();
            let target = visibleAt(v, v.height / 2);
            let p = pointIn(v, target.item);
            const expected = ["/home/me/" + browser.body.directory.entries.get(target.index).name];

            let seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(540);
            check("long press release shows preview", target.item.touchGhostVisible, true);
            check("long press release selects", browser.selection.paths, expected);
            check("long press release enters touch selection", browser.body.touchSelection, true);
            seq.release(0, v, p.x, p.y);
            seq.commit();
            wait(80);
            check("long press release keeps selection", browser.selection.paths, expected);
            check("long press release keeps touch selection", browser.body.touchSelection, true);
            check("long press release hides preview", target.item.touchGhostVisible, false);
            check("long press release opens no menu", [menuSpy.count, longSpy.count], [0, 0]);
            check("long press release starts no drag or activation", [dragSpy.count, root.activated], [0, []]);

            seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(540);
            seq.move(0, v, p.x + 2, p.y + 1);
            seq.commit();
            wait(40);
            check("small move preview stays armed", target.item.touchGhostVisible, true);
            seq.release(0, v, p.x + 2, p.y + 1);
            seq.commit();
            wait(80);
            check("small move keeps selection", browser.selection.paths, expected);
            check("small move keeps touch selection", browser.body.touchSelection, true);
            check("small move hides preview", target.item.touchGhostVisible, false);
            check("small move opens no menu", [menuSpy.count, longSpy.count], [0, 0]);
            check("small move starts no drag or activation", [dragSpy.count, root.activated], [0, []]);
        }

        function test_slow_armed_drag_beats_flickable_and_recovers() {
            const v = prepare();

            // Unarmed slow movement must still scroll the Flickable, not drag.
            const scrollStart = v.contentY;
            let seq = touchEvent(v);
            seq.press(0, v, v.width / 2, v.height - 60);
            seq.commit();
            wait(20);
            for (let step = 1; step <= 20; step++) {
                seq.move(0, v, v.width / 2, v.height - 60 - 3 * step);
                seq.commit();
                wait(10);
            }
            seq.release(0, v, v.width / 2, v.height - 120);
            seq.commit();
            wait(140);
            settle(v);
            check("unarmed slow move scrolls the view", v.contentY > scrollStart, true);
            check("unarmed slow move starts no item drag", dragSpy.count, 0);

            // Armed slow movement (3 logical px steps) must win over Flickable.
            let target = visibleAt(v, v.height / 2);
            let p = pointIn(v, target.item);
            const expected = ["/home/me/" + browser.body.directory.entries.get(target.index).name];
            let scrollBefore = v.contentY;
            seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(540);
            check("slow armed press shows preview", target.item.touchGhostVisible, true);
            check("slow armed press selects", browser.selection.paths, expected);
            for (let step = 1; step <= 20; step++) {
                seq.move(0, v, p.x, p.y - 3 * step);
                seq.commit();
                wait(10);
            }
            check("slow armed move starts item drag", dragSpy.count, 1);
            check("slow armed move opens no menu", [menuSpy.count, longSpy.count], [0, 0]);
            check("slow armed move hides local preview", target.item.touchGhostVisible, false);
            check("slow armed move leaves the view unscrolled", Math.abs(v.contentY - scrollBefore) < 1, true);
            seq.release(0, v, p.x, p.y - 60);
            seq.commit();
            wait(100);
            settle(v);

            // A second long-press drag in the same window must still recover.
            target = visibleAt(v, v.height / 2);
            p = pointIn(v, target.item);
            seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(540);
            check("second slow armed press shows preview", target.item.touchGhostVisible, true);
            for (let step = 1; step <= 20; step++) {
                seq.move(0, v, p.x, p.y - 3 * step);
                seq.commit();
                wait(10);
            }
            check("second slow armed move starts another drag", dragSpy.count, 2);
            check("second slow armed move opens no menu", menuSpy.count, 0);
            seq.release(0, v, p.x, p.y - 60);
            seq.commit();
            wait(100);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
