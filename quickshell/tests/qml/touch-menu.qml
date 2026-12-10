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
            const menu = win.menus.itemMenu;
            check("long press opens the item menu", menu?.visible, true);
            if (menu)
                menu.close();
            wait(150);
            check("closing the menu keeps the selection", pane.selection.paths, ["/tmp/document0"]);
            check("closing the menu keeps touch selection", pane.body.touchSelection, true);
            const second = grid.itemAtIndex(1);
            const p2 = second.mapToItem(grid, second.width / 2, second.height / 2);
            touchTap(grid, p2.x, p2.y);
            check("the next tap toggles another row", pane.selection.paths.sort(), ["/tmp/document0", "/tmp/document1"]);
            check("touch selection survives the menu and the toggle", pane.body.touchSelection, true);
        }

        function cleanupTestCase() {
            if (failures === 0)
                log.info("FIXTURE PASS");
            Qt.callLater(Qt.quit);
        }
    }
}
