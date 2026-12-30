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
    property string lastMode: ""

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
        name: "TouchMixed"
        when: true

        SignalSpy { id: menuSpy; signalName: "itemMenuRequested" }
        SignalSpy { id: clickedSpy; signalName: "itemClicked" }
        SignalSpy { id: longSpy; signalName: "itemLongPressed" }
        SignalSpy { id: touchSpy; signalName: "itemTouchTapped" }
        SignalSpy { id: activateSpy; signalName: "activateRequested" }

        function settle(v) {
            for (let i = 0; i < 60; i++) {
                if (!v.moving && !v.flicking && !(v.isMomentumActive === true))
                    return;
                wait(40);
            }
        }

        function clickPoint(v, item) {
            return item.mapToItem(v, item.width / 2, item.height / 2);
        }

        function visibleAt(v, y) {
            const contentY = v.contentY + y;
            return {
                "index": v.indexAt(v.width / 2, contentY),
                "item": v.itemAt(v.width / 2, contentY)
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
            tryVerify(() => modeViewReady(mode) && (mode === "columns" ? browser.body.view.activeList.count : browser.body.view.count) > 0);
            // The columns view is an overlay-heavy loader item; give it one
            // frame more to drop before driving touch at the next view.
            if (root.lastMode === "columns" && mode !== "columns")
                wait(300);
            else
                wait(60);
            root.lastMode = mode;
            tryVerify(() => modeViewReady(mode));
            const v = mode === "columns" ? browser.body.view.activeList : browser.body.view;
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
            activateSpy.target = browser.body;
            activateSpy.clear();
            return v;
        }

        function touchLong(v, x, y) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(30);
            seq.move(0, v, x + 2, y);
            seq.commit();
            wait(30);
            seq.move(0, v, x, y - 2);
            seq.commit();
            wait(560);
            seq.release(0, v, x, y - 2);
            seq.commit();
            wait(120);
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

        function touchScroll(v, x, y, dy) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(30);
            for (let step = 1; step <= 10; step++) {
                seq.move(0, v, x, y - dy * step / 10);
                seq.commit();
                wait(12);
            }
            seq.release(0, v, x, y - dy);
            seq.commit();
            wait(180);
            settle(v);
        }

        function mouseClickItem(v, item, modifiers) {
            const p = clickPoint(v, item);
            mouseClick(v, p.x, p.y, Qt.LeftButton, modifiers);
            wait(150);
        }

        function itemNear(v, index, step) {
            const item = v.itemAtIndex(index + step);
            if (!item)
                return null;
            const p = item.mapToItem(v, item.width / 2, item.height / 2);
            if (p.y < 8 || p.y > v.height - 8)
                return null;
            return item;
        }

        function pathAt(index) {
            return "/home/me/" + browser.body.directory.entries.get(index).name;
        }

        function mixed(mode) {
            const v = prepare(mode);
            const held = visibleAt(v, v.height / 2);
            check(mode + " mixed starts with a visible row", held.item !== null, true);
            const heldPath = pathAt(held.index);
            const hp = clickPoint(v, held.item);
            touchLong(v, hp.x, hp.y);
            check(mode + " mixed touch long selects", browser.selection.paths, [heldPath]);
            check(mode + " mixed touch long enters mode", browser.body.touchSelection, true);
            check(mode + " mixed touch long opens no menu", [longSpy.count, clickedSpy.count, touchSpy.count, menuSpy.count], [0, 0, 0, 0]);
            check(mode + " mixed touch long keeps focus", browser.body.activeFocus, true);

            const ctrlItem = itemNear(v, held.index, 1);
            check(mode + " mixed has a second visible row", ctrlItem !== null, true);
            const ctrlIndex = held.index + 1;
            mouseClickItem(v, ctrlItem, Qt.ControlModifier);
            check(mode + " mixed ctrl click toggles", browser.selection.paths.slice().sort(), [heldPath, pathAt(ctrlIndex)].sort());
            check(mode + " mixed ctrl click is one mouse click", clickedSpy.count, 1);
            check(mode + " mixed ctrl click does not emit touch", touchSpy.count, 0);
            check(mode + " mixed ctrl click keeps touch mode", browser.body.touchSelection, true);
            check(mode + " mixed ctrl click keeps focus", browser.body.activeFocus, true);

            const plainItem = itemNear(v, held.index, 2);
            check(mode + " mixed has a third visible row", plainItem !== null, true);
            const plainIndex = held.index + 2;
            mouseClickItem(v, plainItem, Qt.NoModifier);
            check(mode + " mixed plain mouse click selects only it", browser.selection.paths, [pathAt(plainIndex)]);
            check(mode + " mixed plain mouse click leaves touch mode", browser.body.touchSelection, false);
            check(mode + " mixed plain mouse click is one mouse click", clickedSpy.count, 2);
            check(mode + " mixed plain mouse click keeps focus", browser.body.activeFocus, true);

            keyClick(mode === "grid" ? Qt.Key_Right : Qt.Key_Down, Qt.NoModifier);
            wait(150);
            check(mode + " mixed keyboard continues after mouse", browser.selection.paths, [pathAt(plainIndex + 1)]);
            check(mode + " mixed keyboard keeps focus", browser.body.activeFocus, true);

            const tapItem = itemNear(v, held.index, 3);
            check(mode + " mixed has a touch target", tapItem !== null, true);
            const tapIndex = held.index + 3;
            const clickedBefore = clickedSpy.count;
            const touchBefore = touchSpy.count;
            const ap = clickPoint(v, tapItem);
            touchTap(v, ap.x, ap.y);
            check(mode + " mixed touch tap opens once", activateSpy.count, 1);
            check(mode + " mixed touch tap emits one touch signal", touchSpy.count, touchBefore + 1);
            check(mode + " mixed touch tap emits no mouse click", clickedSpy.count, clickedBefore);
            check(mode + " mixed touch tap selects the opened row", browser.selection.paths, [pathAt(tapIndex)]);

            const scrollBefore = v.contentY;
            const menuBefore = menuSpy.count;
            touchScroll(v, v.width / 2, v.height - 30, 220);
            check(mode + " mixed touch scroll moves", v.contentY > scrollBefore, true);
            const afterDrag = { "clicked": clickedSpy.count, "touch": touchSpy.count, "menu": menuSpy.count };
            check(mode + " mixed touch scroll does not click", afterDrag, { "clicked": clickedBefore, "touch": touchBefore + 1, "menu": menuBefore });
            const after = visibleAt(v, v.height / 2);
            if (after.item !== null && after.index >= 0) {
                const pp = clickPoint(v, after.item);
                touchTap(v, pp.x, pp.y);
                check(mode + " mixed touch tap after scroll opens", activateSpy.count, 2);
                check(mode + " mixed touch tap after scroll is one touch", touchSpy.count, touchBefore + 2);
                check(mode + " mixed touch tap after scroll keeps mouse count", clickedSpy.count, clickedBefore);
                check(mode + " mixed touch tap after scroll has focus", browser.body.activeFocus, true);
            }
        }

        function test_mixed_grid() {
            mixed("grid");
        }

        function test_mixed_list() {
            mixed("list");
        }

        function test_mixed_columns() {
            mixed("columns");
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
