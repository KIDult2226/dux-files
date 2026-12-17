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
        for (let i = 0; i < 16; i++)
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

        function test_background_long_press_no_menu() {
            const v = prepare();
            let background = null;
            const candidates = [
                [v.width / 2, v.height - 16],
                [v.width - 24, v.height - 16],
                [24, v.height - 16],
                [v.width / 2, v.height * 3 / 4]
            ];
            for (const candidate of candidates) {
                if (v.indexAt(candidate[0], v.contentY + candidate[1]) < 0) {
                    background = Qt.point(candidate[0], candidate[1]);
                    break;
                }
            }
            if (background === null) {
                for (let y = v.height - 80; y > 8 && background === null; y -= 80) {
                    for (let x = 24; x < v.width - 8; x += 80) {
                        if (v.indexAt(x, v.contentY + y) < 0) {
                            background = Qt.point(x, y);
                            break;
                        }
                    }
                }
            }
            check("background point exists", background !== null, true);
            if (background === null)
                return;
            const held = visibleAt(v, v.height / 2);
            const hp = pointIn(v, held.item);
            touchLong(v, hp.x, hp.y);
            const expected = ["/home/me/" + browser.body.directory.entries.get(held.index).name];
            check("background setup selects", browser.selection.paths, expected);

            touchLong(v, background.x, background.y);
            check("background long press keeps selection", browser.selection.paths, expected);
            check("background long press keeps touch selection", browser.body.touchSelection, true);
            check("background long press opens no menu", [menuSpy.count, longSpy.count], [0, 0]);

            touchTwoFingerTap(v, background.x - 24, background.y, background.x + 24, background.y);
            wait(280);
            check("background two-finger opens selected-item menu", menuSpy.count, 1);
            check("background two-finger keeps selection", browser.selection.paths, expected);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
