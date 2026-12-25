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
            onActivateRequested: entry => {}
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
        name: "TouchCancel"
        when: true

        SignalSpy { id: menuSpy; signalName: "itemMenuRequested" }
        SignalSpy { id: clickedSpy; signalName: "itemClicked" }
        SignalSpy { id: longSpy; signalName: "itemLongPressed" }
        SignalSpy { id: touchSpy; signalName: "itemTouchTapped" }
        SignalSpy { id: dragSpy; signalName: "itemDragStarted" }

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

        function prepare() {
            browser.viewMode = "grid";
            browser.navigate("/home/me");
            browser.selection.clear();
            browser.body.touchSelection = false;
            browser.body._lastTouchActivationPath = "";
            browser.body._lastTouchActivationTime = 0;
            tryVerify(() => browser.body.view?.minimumCellWidth !== undefined && browser.body.view.count > 0);
            const v = browser.body.view;
            v.positionViewAtBeginning();
            tryVerify(() => visibleAt(v, v.height / 2).item !== null);
            settle(v);
            browser.body.forceActiveFocus();
            tryVerify(() => browser.body.activeFocus);
            menuSpy.target = browser.body;
            menuSpy.clear();
            clickedSpy.target = v;
            clickedSpy.clear();
            longSpy.target = v;
            longSpy.clear();
            touchSpy.target = v;
            touchSpy.clear();
            dragSpy.target = v;
            dragSpy.clear();
            return v;
        }

        function pathAt(index) {
            return "/home/me/" + browser.body.directory.entries.get(index).name;
        }

        function pressMoveRelease(v, x, y, dy) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(20);
            for (let step = 1; step <= 10; step++) {
                seq.move(0, v, x, y - dy * step / 10);
                seq.commit();
                wait(12);
            }
            seq.release(0, v, x, y - dy);
            seq.commit();
            wait(180);
            settle(v);
            // Past the long-press threshold: a queued tap or long press must not
            // be delivered after the move/release.
            wait(650);
        }

        function mouseClickItem(v, item, modifiers) {
            const p = item.mapToItem(v, item.width / 2, item.height / 2);
            mouseClick(v, p.x, p.y, Qt.LeftButton, modifiers);
            wait(120);
        }

        // QtTest's TouchEventSequence exposes press/move/stationary/release/
        // commit, but no cancel. This exercises the real Flickable grab
        // takeover path, not a fabricated QEvent::TouchCancel.
        function test_flickable_takeover_no_tap_then_mouse_keyboard() {
            const v = prepare();
            const target = visibleAt(v, v.height / 2);
            const p = target.item.mapToItem(v, target.item.width / 2, target.item.height / 2);
            const before = v.contentY;
            pressMoveRelease(v, p.x, p.y, 120);
            check("takeover moves the view", v.contentY > before, true);
            check("takeover emits no tap, long press or menu", [touchSpy.count, longSpy.count, clickedSpy.count, menuSpy.count], [0, 0, 0, 0]);
            check("takeover leaves touch selection off", browser.body.touchSelection, false);
            check("takeover leaves selection empty", browser.selection.paths, []);

            const after = visibleAt(v, v.height / 2);
            check("takeover leaves a visible row", after.item !== null, true);
            mouseClickItem(v, after.item, Qt.NoModifier);
            check("mouse after takeover selects", browser.selection.paths, [pathAt(after.index)]);
            check("mouse after takeover clicks once", clickedSpy.count, 1);
            check("mouse after takeover emits no touch", touchSpy.count, 0);
            check("mouse after takeover keeps focus", browser.body.activeFocus, true);
            keyClick(Qt.Key_Right, Qt.NoModifier);
            wait(120);
            check("keyboard after takeover continues", browser.selection.paths, [pathAt(after.index + 1)]);
            check("keyboard after takeover keeps focus", browser.body.activeFocus, true);
        }

        function test_long_press_then_drag_no_retap_then_mouse_keyboard() {
            const v = prepare();
            const target = visibleAt(v, v.height / 2);
            const p = target.item.mapToItem(v, target.item.width / 2, target.item.height / 2);
            const seq = touchEvent(v);
            seq.press(0, v, p.x, p.y);
            seq.commit();
            wait(620);
            check("long press before drag selects", browser.selection.paths, [pathAt(target.index)]);
            check("long press before drag stays in touch mode", browser.body.touchSelection, true);
            check("long press before drag waits for release before opening a menu", [menuSpy.count, longSpy.count], [0, 0]);
            for (let step = 1; step <= 8; step++) {
                seq.move(0, v, p.x, p.y - 15 * step);
                seq.commit();
                wait(12);
            }
            seq.release(0, v, p.x, p.y - 120);
            seq.commit();
            wait(180);
            settle(v);
            wait(650);
            check("long press drag starts one file drag", dragSpy.count, 1);
            check("long press drag does not fire long-press menu", longSpy.count, 0);
            check("long press drag does not tap", [touchSpy.count, clickedSpy.count], [0, 0]);
            check("long press drag opens no menu", menuSpy.count, 0);
            check("long press drag keeps selection", browser.selection.paths, [pathAt(target.index)]);
            check("long press drag keeps touch mode", browser.body.touchSelection, true);

            const after = visibleAt(v, v.height / 2);
            check("long drag leaves a visible row", after.item !== null, true);
            mouseClickItem(v, after.item, Qt.NoModifier);
            check("mouse after long drag selects", browser.selection.paths, [pathAt(after.index)]);
            check("mouse after long drag leaves touch mode", browser.body.touchSelection, false);
            check("mouse after long drag clicks once", clickedSpy.count, 1);
            check("mouse after long drag emits no touch", touchSpy.count, 0);
            check("mouse after long drag keeps focus", browser.body.activeFocus, true);
            keyClick(Qt.Key_Right, Qt.NoModifier);
            wait(120);
            check("keyboard after long drag continues", browser.selection.paths, [pathAt(after.index + 1)]);
            check("keyboard after long drag keeps focus", browser.body.activeFocus, true);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
