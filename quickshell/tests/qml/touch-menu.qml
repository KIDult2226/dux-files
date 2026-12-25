pragma ComponentBehavior: Bound

import QtQuick
import QtTest
import Quickshell
import qs.Common
import qs.Services
import qs.Modules
import qs.DCommon.Common as DC
import qs.DCommon.FileBrowser

ShellRoot {
    id: root

    readonly property var log: Log.scoped("fixture")
    property int failures: 0
    property var window: null
    property bool ready: false

    function check(label, actual, expected) {
        if (JSON.stringify(actual) === JSON.stringify(expected)) {
            log.info("ok " + label);
            return;
        }
        failures++;
        log.error("FAIL " + label + ": got " + JSON.stringify(actual) + " want " + JSON.stringify(expected));
    }

    function findIn(item, type) {
        if (!item)
            return null;
        if (item instanceof type)
            return item;
        const kids = item.children ?? [];
        for (let i = 0; i < kids.length; i++) {
            const found = findIn(kids[i], type);
            if (found)
                return found;
        }
        return null;
    }

    function findObject(item, name) {
        if (!item)
            return null;
        if (item.objectName === name)
            return item;
        const kids = item.children ?? [];
        for (let i = 0; i < kids.length; i++) {
            const found = findObject(kids[i], name);
            if (found)
                return found;
        }
        return null;
    }

    function fill(directory) {
        directory.entries.clear();
        directory.error = "";
        directory.loading = false;
        for (let i = 0; i < 30; i++)
            directory.entries.append({
                name: "Document " + i + ".txt",
                path: "/tmp/document" + i,
                isDir: false,
                isSymlink: false,
                symlinkBroken: false,
                size: 1024,
                mtimeMs: 1000,
                ctimeMs: 1000,
                mode: "-rw-r--r--",
                owner: "u",
                group: "u",
                iconName: "text-plain",
                thumbnail: "",
                mime: "text/plain",
                extension: "txt",
                displayName: "",
                untrusted: false,
                unreadable: false,
                hidden: false
            });
    }

    Component {
        id: mainWindow
        MainWindow {
            windowId: 990
        }
    }

    Component.onCompleted: {
        DC.Style.theme = Theme;
        DC.Style.settings = SettingsData;
        DC.I18n.backend = I18n;
        DC.Paths.backend = Paths;
        DC.Log.backend = Log;
        DC.Host.session = SessionService;
        DC.Host.cache = CacheData;
        DC.Host.files = DirectoryService;
        window = mainWindow.createObject(root);
        ready = true;
    }

    TestCase {
        name: "TouchMenu"
        when: root.ready

        SignalSpy { id: clickedSpy; signalName: "itemClicked" }
        SignalSpy { id: longSpy; signalName: "itemLongPressed" }
        SignalSpy { id: touchSpy; signalName: "itemTouchTapped" }

        function touchLong(v, x, y) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(650);
            seq.release(0, v, x, y);
            seq.commit();
            wait(200);
        }

        function touchTap(v, x, y) {
            const seq = touchEvent(v);
            seq.press(0, v, x, y);
            seq.commit();
            wait(40);
            seq.release(0, v, x, y);
            seq.commit();
            wait(150);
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

        function test_long_press_menu_keeps_selection() {
            const win = root.window;
            const surface = win.contentItem.children.find(child => child.isFloatingWindowSurface === true);
            SettingsData.motionDuration = -1;
            win.minimumSize = Qt.size(1100, 760);
            win.implicitWidth = 1100;
            win.implicitHeight = 760;
            tryCompare(surface, "width", 1100);
            const pane = win.activePane;
            pane.menusEnabled = true;
            pane.navigate("/tmp");
            pane.setViewMode("grid");
            root.fill(pane.body.directory);
            pane.selection.clear();
            pane.body.touchSelection = false;
            tryVerify(() => pane.body.view?.itemAtIndex(0) !== null);
            const grid = pane.body.view;
            grid.positionViewAtBeginning();
            const tile = grid.itemAtIndex(0);
            const p = tile.mapToItem(grid, tile.width / 2, tile.height / 2);
            touchLong(grid, p.x, p.y);
            check("long press selects the row", pane.selection.paths, ["/tmp/document0"]);
            check("long press enters touch selection", pane.body.touchSelection, true);
            check("single touch selection shows the selection actions", [win.selectionBarShown, pane.body.touchSelection, pane.selection.count], [true, true, 1]);
            const menu = win.menus.itemMenu;
            check("long press opens no item menu", menu?.visible, false);
            check("long press emits no long-press menu signal", longSpy.count, 0);

            // A two-finger tap anywhere in the file view opens the selected
            // item's context menu without changing selection.
            const tx = grid.width / 2;
            const ty = grid.height - 28;
            touchTwoFingerTap(grid, tx - 32, ty, tx + 32, ty);
            wait(320);
            check("two-finger tap opens the item menu", menu?.visible, true);
            check("two-finger menu keeps the selection", pane.selection.paths, ["/tmp/document0"]);
            check("two-finger menu keeps touch selection", pane.body.touchSelection, true);
            if (menu)
                menu.close();
            wait(150);
            check("closing the menu keeps the selection", pane.selection.paths, ["/tmp/document0"]);
            check("closing the menu keeps touch selection", pane.body.touchSelection, true);

            // Two rapid two-finger taps also open the selected item menu.
            touchTwoFingerTap(grid, tx - 32, ty, tx + 32, ty);
            wait(40);
            touchTwoFingerTap(grid, tx - 32, ty, tx + 32, ty);
            wait(80);
            check("two-finger double tap opens the item menu", menu?.visible, true);
            check("two-finger double tap keeps the selection", pane.selection.paths, ["/tmp/document0"]);
            if (menu)
                menu.close();
            wait(150);

            const second = grid.itemAtIndex(1);
            const p2 = second.mapToItem(grid, second.width / 2, second.height / 2);
            touchTap(grid, p2.x, p2.y);
            check("the next tap toggles another row", pane.selection.paths.sort(), ["/tmp/document0", "/tmp/document1"]);
            check("touch selection survives the menu and the toggle", pane.body.touchSelection, true);
            check("multi selection keeps the selection actions", [win.selectionBarShown, pane.selection.count], [true, 2]);
            pane.selection.clear();
            wait(120);
            check("clearing selection hides the selection actions", [win.selectionBarShown, pane.body.touchSelection, pane.selection.count], [false, false, 0]);
            check("clearing selection leaves touch selection", pane.body.touchSelection, false);
        }

        function test_selection_menu_button() {
            const win = root.window;
            const surface = win.contentItem.children.find(child => child.isFloatingWindowSurface === true);
            SettingsData.motionDuration = -1;
            win.minimumSize = Qt.size(1100, 760);
            win.implicitWidth = 1100;
            win.implicitHeight = 760;
            tryCompare(surface, "width", 1100);
            const pane = win.activePane;
            pane.menusEnabled = true;
            pane.navigate("/tmp");
            pane.setViewMode("grid");
            root.fill(pane.body.directory);
            pane.selection.clear();
            pane.body.touchSelection = false;
            tryVerify(() => pane.body.view?.itemAtIndex(0) !== null);
            const grid = pane.body.view;
            grid.positionViewAtBeginning();
            const tile = grid.itemAtIndex(0);
            const tileCenter = tile.mapToItem(surface, tile.width / 2, tile.height / 2);
            const p = tile.mapToItem(grid, tile.width / 2, tile.height / 2);
            touchLong(grid, p.x, p.y);
            tryVerify(() => findIn(surface, SelectionToolbar) !== null);
            const toolbar = findIn(surface, SelectionToolbar);
            const button = findObject(toolbar, "selectionMenuButton");
            check("selection bar has a context menu button", button !== null, true);
            const menu = win.menus.itemMenu;
            check("context menu is closed before using the button", menu.visible, false);

            const buttonTop = button.mapToItem(surface, button.width / 2, 0);
            touchTap(button, button.width / 2, button.height / 2);
            tryVerify(() => menu.visible);
            const menuPoint = win.menus.mapToItem(surface, menu.x, menu.y);
            const menuCenterX = menuPoint.x + menu.width / 2;
            check("context menu button opens the item context menu", menu.visible, true);
            check("context menu keeps the selection", pane.selection.paths, ["/tmp/document0"]);
            check("context menu keeps touch selection", pane.body.touchSelection, true);
            check("context menu has the right-click rows", menu.entries.some(row => row.id === "copy") && menu.entries.some(row => row.id === "trash"), true);
            check("context menu opens above the button", Math.abs(menuPoint.y + menu.height + Theme.spacingS - buttonTop.y) <= 2, true);
            check("context menu is centered on the button", Math.abs(menuCenterX - buttonTop.x) <= 2, true);
            check("context menu is not anchored to the selected row", Math.abs(menuCenterX - tileCenter.x) > 2, true);
            if (menu)
                menu.close();
            wait(150);
            check("closing the button menu keeps the selection", pane.selection.paths, ["/tmp/document0"]);
            check("closing the button menu keeps touch selection", pane.body.touchSelection, true);
            check("closing the button menu restores file focus", pane.body.activeFocus, true);
        }

        function test_mixed_mouse_touch_keyboard() {
            const win = root.window;
            const surface = win.contentItem.children.find(child => child.isFloatingWindowSurface === true);
            SettingsData.motionDuration = -1;
            win.minimumSize = Qt.size(1100, 760);
            win.implicitWidth = 1100;
            win.implicitHeight = 760;
            tryCompare(surface, "width", 1100);
            const pane = win.activePane;
            pane.menusEnabled = true;
            pane.navigate("/tmp");
            pane.setViewMode("grid");
            root.fill(pane.body.directory);
            pane.selection.clear();
            pane.body.touchSelection = false;
            tryVerify(() => pane.body.view?.itemAtIndex(0) !== null);
            const grid = pane.body.view;
            grid.positionViewAtBeginning();
            pane.focusBody();
            tryVerify(() => pane.body.activeFocus);
            clickedSpy.target = grid;
            clickedSpy.clear();
            longSpy.target = grid;
            longSpy.clear();
            touchSpy.target = grid;
            touchSpy.clear();

            const first = grid.itemAtIndex(1);
            const p1 = first.mapToItem(grid, first.width / 2, first.height / 2);
            mouseClick(grid, p1.x, p1.y, Qt.LeftButton, Qt.NoModifier);
            wait(150);
            check("mixed mouse click selects", pane.selection.paths, ["/tmp/document1"]);
            check("mixed mouse click uses single selection actions", [pane.body.touchSelection, win.selectionBarShown, pane.selection.count], [false, true, 1]);
            check("mixed mouse click is one click", clickedSpy.count, 1);
            check("mixed mouse click does not emit touch", touchSpy.count, 0);
            check("mixed mouse click keeps focus", pane.body.activeFocus, true);

            keyClick(Qt.Key_Right, Qt.NoModifier);
            wait(150);
            check("mixed keyboard continues after mouse", pane.selection.paths, ["/tmp/document2"]);
            check("mixed keyboard after mouse keeps focus", pane.body.activeFocus, true);

            const held = grid.itemAtIndex(5);
            const hp = held.mapToItem(grid, held.width / 2, held.height / 2);
            touchLong(grid, hp.x, hp.y);
            check("mixed touch long selects", pane.selection.paths, ["/tmp/document5"]);
            check("mixed touch long enters mode", pane.body.touchSelection, true);
            check("mixed touch long opens no menu", win.menus.itemMenu.visible, false);
            check("mixed touch long fires no menu signal", [longSpy.count, clickedSpy.count, touchSpy.count], [0, 1, 0]);

            const tx = grid.width / 2;
            const ty = grid.height - 28;
            touchTwoFingerTap(grid, tx - 32, ty, tx + 32, ty);
            wait(320);
            check("mixed two-finger tap opens the item menu", win.menus.itemMenu.visible, true);
            win.menus.itemMenu.close();
            wait(150);
            check("mixed menu close keeps selection", pane.selection.paths, ["/tmp/document5"]);
            check("mixed menu close keeps touch mode", pane.body.touchSelection, true);
            check("mixed menu close keeps focus", pane.body.activeFocus, true);

            keyClick(Qt.Key_Right, Qt.NoModifier);
            wait(150);
            check("mixed keyboard continues after menu", pane.selection.paths, ["/tmp/document6"]);
            check("mixed keyboard after menu keeps focus", pane.body.activeFocus, true);

            const seventh = grid.itemAtIndex(7);
            const sp = seventh.mapToItem(grid, seventh.width / 2, seventh.height / 2);
            touchTap(grid, sp.x, sp.y);
            check("mixed touch tap toggles after keyboard", pane.selection.paths.slice().sort(), ["/tmp/document6", "/tmp/document7"]);
            check("mixed touch tap in mode is one click", clickedSpy.count, 2);
            check("mixed touch tap in mode emits no touch signal", touchSpy.count, 0);
            check("mixed touch tap in mode keeps focus", pane.body.activeFocus, true);

            const second = grid.itemAtIndex(2);
            const p2 = second.mapToItem(grid, second.width / 2, second.height / 2);
            mouseClick(grid, p2.x, p2.y, Qt.LeftButton, Qt.NoModifier);
            wait(150);
            check("mixed plain mouse click after touch selects only it", pane.selection.paths, ["/tmp/document2"]);
            check("mixed plain mouse click after touch leaves mode", pane.body.touchSelection, false);
            check("mixed plain mouse click after touch is one click", clickedSpy.count, 3);
            check("mixed plain mouse click after touch keeps focus", pane.body.activeFocus, true);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
