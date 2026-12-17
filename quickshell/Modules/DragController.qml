import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.FileBrowser
import qs.DCommon.Widgets

Item {
    id: controller

    required property Item anchorItem
    required property string opScope
    required property string currentPath
    property bool internalOnly: false

    signal trashRequested(var paths, string subject)

    property int dragToken: 0
    property string grabUrl: ""
    property string portalKey: ""
    property bool grabDone: false
    property bool portalDone: false
    property bool launched: false
    property int shelfNotifiedToken: 0

    function setShelfDragActive(active, token) {
        if (active) {
            if (shelfNotifiedToken === token)
                return;
            shelfNotifiedToken = token;
            shelfDragBegin.running = true;
            return;
        }
        if (shelfNotifiedToken !== token)
            return;
        shelfNotifiedToken = 0;
        shelfDragEnd.running = true;
    }

    function applyDrop(paths, dest, action) {
        if (dest === TrashService.filesPath) {
            trashDropped(paths);
            return;
        }
        switch (action) {
        case "copy":
            FileOpsService.copy(paths, dest, opScope);
            return;
        case "move":
            if (DragService.allInside(paths, dest))
                return;
            FileOpsService.move(paths, dest, opScope);
            return;
        case "ask":
            dropMenu.present(paths, dest);
            return;
        }
        if (SettingsData.dragAction !== "auto") {
            applyDrop(paths, dest, SettingsData.dragAction);
            return;
        }
        DragService.plainDrop(paths, dest, resolved => controller.applyDrop(paths, dest, resolved));
    }

    function launchDrag() {
        if (launched || !grabDone || !portalDone || dragToken !== DragService.generation)
            return;
        launched = true;
        const key = portalKey;
        const image = grabUrl;
        const token = dragToken;
        // Let the current input event/grab settle before starting the native drag.
        Qt.callLater(() => {
            if (token !== DragService.generation || token !== dragToken) {
                setShelfDragActive(false, token);
                return;
            }
            dragSource.Drag.mimeData = DragService.mimeData(key);
            dragSource.Drag.imageSource = image;
            dragSource.Drag.hotSpot = Qt.point(dragGhost.width / 2, dragGhost.height / 2);
            dragSource.Drag.active = true;
            dragSource.Drag.startDrag();
            dragSource.Drag.active = false;
            DragService.end();
            setShelfDragActive(false, token);
        });
    }

    function beginDrag(paths, entry) {
        if (paths.length === 0)
            return;
        portalFallback.stop();
        DragService.begin(paths, internalOnly);
        dragToken = DragService.generation;
        grabUrl = "";
        portalKey = "";
        grabDone = false;
        portalDone = false;
        launched = false;
        if (!internalOnly)
            setShelfDragActive(true, dragToken);
        dragGhost.count = paths.length;
        dragGhost.iconName = entry?.iconName ?? "";
        dragGhost.thumbnail = entry?.thumbnail ?? "";
        dragGhost.mime = entry?.mime ?? "";
        dragGhost.path = entry?.path ?? "";
        dragGhost.isDir = entry?.isDir ?? false;

        const grabToken = dragToken;
        const started = dragGhost.grabToImage(result => {
            if (grabToken !== DragService.generation || grabToken !== dragToken) {
                setShelfDragActive(false, grabToken);
                return;
            }
            grabUrl = result?.url ?? "";
            grabDone = true;
            launchDrag();
        });
        if (!started) {
            grabUrl = "";
            grabDone = true;
            launchDrag();
        }
        if (internalOnly) {
            portalDone = true;
            launchDrag();
            return;
        }
        // Do not let a slow/absent desktop portal block native URI-list drags.
        portalFallback.restart();
        DragService.exportPortal(paths, key => {
            if (dragToken !== DragService.generation)
                return;
            portalKey = key;
            portalDone = true;
            portalFallback.stop();
            launchDrag();
        });
    }

    function trashDropped(paths) {
        const outside = paths.filter(path => !TrashService.holds(path));
        trashRequested(outside, outside.length === 1 ? FilePaths.baseName(outside[0]) : FileFormat.count(outside.length));
    }

    DragActionChip {
        readonly property point pointer: FileDragHover.point

        x: Math.max(0, Math.min(controller.anchorItem.width - width, pointer.x + dragGhost.width + Theme.spacingXS))
        y: Math.max(0, Math.min(controller.anchorItem.height - height, pointer.y + (dragGhost.height - height) / 2))
        visible: DragService.action !== "" && ItemTree.isInside(FileDragHover.area, controller.anchorItem)
        action: DragService.action
    }

    Timer {
        id: portalFallback

        interval: 80
        repeat: false
        onTriggered: {
            if (controller.launched || controller.dragToken !== DragService.generation)
                return;
            controller.portalDone = true;
            controller.launchDrag();
        }
    }

    Process {
        id: shelfDragBegin
        command: ["dms", "ipc", "call", "transferShelf", "dragBegin"]
        onExited: running = false
    }

    Process {
        id: shelfDragEnd
        command: ["dms", "ipc", "call", "transferShelf", "dragEnd"]
        onExited: running = false
    }

    Item {
        id: dragSource

        width: 1
        height: 1
        opacity: 0
        Drag.dragType: Drag.None
        Drag.supportedActions: Qt.CopyAction | Qt.MoveAction | Qt.LinkAction
    }

    DragGhost {
        id: dragGhost

        x: -width * 2
        y: -height * 2
    }

    DMenu {
        id: dropMenu

        property var pending: []
        property string dest: ""

        anchorItem: controller.anchorItem
        x: controller.anchorItem.width / 2 - width / 2
        y: controller.anchorItem.height / 2 - height / 2

        function present(paths, target) {
            pending = paths;
            dest = target;
            open();
        }

        DMenuItem {
            text: I18n.tr("Copy", "context menu entry copying the selection")
            iconName: "content_copy"
            onClicked: {
                dropMenu.close();
                FileOpsService.copy(dropMenu.pending, dropMenu.dest, controller.opScope);
            }
        }

        DMenuItem {
            text: I18n.tr("Move", "drag label for moving files")
            iconName: "drive_file_move"
            onClicked: {
                dropMenu.close();
                FileOpsService.move(dropMenu.pending, dropMenu.dest, controller.opScope);
            }
        }

        DMenuItem {
            text: I18n.tr("Link", "drag label for creating a symlink")
            iconName: "add_link"
            onClicked: {
                dropMenu.close();
                FileOpsService.link(dropMenu.pending, dropMenu.dest, controller.opScope);
            }
        }

        DMenuItem {
            text: I18n.tr("Cancel", "dialog button to cancel")
            iconName: "close"
            onClicked: dropMenu.close()
        }
    }
}
