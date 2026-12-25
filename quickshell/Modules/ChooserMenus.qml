pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Common as DC

Item {
    id: menus

    required property var chooser
    required property var pane
    required property PaneActions actions

    function showItemMenu(pointX, pointY) {
        if (pane.virtualActive)
            return;
        openItemMenuAt(pane.mapToItem(menus, pointX, pointY));
    }

    function openItemMenuAt(point) {
        backgroundMenu.close();
        itemMenu.live = true;
        itemMenu.openAt(point.x, point.y);
    }

    property bool _selectionMenuAnchored: false
    property point _selectionMenuAnchor: Qt.point(0, 0)

    function placeSelectionMenu() {
        if (!_selectionMenuAnchored)
            return;
        const margin = DC.Style.menuScreenMargin;
        const width = itemMenu.width;
        const height = itemMenu.height;
        itemMenu.x = Math.max(margin, Math.min(menus.width - width - margin, _selectionMenuAnchor.x - width / 2));
        itemMenu.y = Math.max(margin, _selectionMenuAnchor.y - height - Theme.spacingS);
    }

    function showSelectionMenu(source) {
        if (pane.virtualActive)
            return;
        _selectionMenuAnchor = source.mapToItem(menus, source.width / 2, 0);
        _selectionMenuAnchored = true;
        backgroundMenu.close();
        itemMenu.live = true;
        itemMenu.openAt(_selectionMenuAnchor.x, _selectionMenuAnchor.y);
        placeSelectionMenu();
        Qt.callLater(placeSelectionMenu);
    }

    function showBackgroundMenu(pointX, pointY) {
        if (pane.virtualActive)
            return;
        itemMenu.close();
        const point = pane.mapToItem(menus, pointX, pointY);
        backgroundMenu.openAt(point.x, point.y);
    }

    function showNewDocumentSubmenu(parentMenu, row) {
        newDocumentMenu.presentBeside(parentMenu, row);
    }

    function runAction(id) {
        if (!FileActions.available(id, "picker"))
            return;
        const entries = pane.selectedEntries;
        const paths = entries.map(entry => entry.path);
        switch (id) {
        case "open":
            chooser.openEntries(entries);
            return;
        case "rename":
            if (entries.length === 1)
                pane.beginRename(entries[0].path);
            return;
        case "cut":
            ClipboardService.cutPaths(paths);
            return;
        case "copy":
            ClipboardService.copy(paths);
            return;
        case "paste":
            actions.pasteInto(pane.path, false);
            return;
        case "pasteInto":
            actions.pasteInto(entries[0]?.path ?? pane.path, false);
            return;
        case "trash":
            actions.trashPaths(paths);
            return;
        case "copyPath":
            actions.copyText((paths.length > 0 ? paths : [pane.path]).join("\n"));
            return;
        case "copyUri": {
            const targets = paths.length > 0 ? paths : [pane.path];
            const uris = targets.map(p => NetworkService.uriForPath(p)).filter(u => u !== "");
            actions.copyText(uris.join("\n"));
            return;
        }
        case "newFolder":
            actions.newFolder(pane.virtualActive ? "" : pane.path);
            return;
        case "newDocument":
            if (backgroundMenu.visible)
                newDocumentMenu.presentBeside(backgroundMenu);
            else
                newDocumentMenu.present(backgroundMenu.x, backgroundMenu.y);
            return;
        case "showHidden":
            chooser.setShowHidden(!chooser.showHidden);
            return;
        case "reload":
            pane.refresh();
            return;
        case "selectAll":
            pane.selection.selectAll(pane.body.directory.entries);
            return;
        case "editPath":
            pane.editPath();
            return;
        case "jump":
            pane.startJump();
            return;
        case "search":
            chooser.focusSearch();
            return;
        case "back":
            pane.back();
            return;
        case "forward":
            pane.forward();
            return;
        case "togglePreview":
            chooser.setPreviewOpen(!chooser.previewOpen);
            return;
        case "toggleSidebar":
            chooser.setSidebarShown(!chooser.sidebarShown);
            return;
        }
    }

    Connections {
        target: itemMenu

        function onWidthChanged() {
            menus.placeSelectionMenu();
        }
        function onHeightChanged() {
            menus.placeSelectionMenu();
        }
        function onClosed() {
            menus._selectionMenuAnchored = false;
        }
    }

    FileContextMenu {
        id: itemMenu

        property bool live: false

        anchorItem: menus
        lazy: true
        forPicker: true
        selectionCount: live ? menus.pane.selectedEntries.length : 0
        hasDirectory: live && menus.pane.selectedEntries.length > 0 && menus.pane.selectedEntries.every(entry => entry.isDir)
        hasClipboard: live && ClipboardService.hasFiles
        copyUriAvailable: live ? NetworkService.uriForPath(menus.pane.selectedEntries.length > 0 ? menus.pane.selectedEntries[0].path : menus.pane.path) !== "" : false
        onActionTriggered: id => menus.runAction(id)
        onClosed: live = false
    }

    FileContextMenu {
        id: backgroundMenu

        anchorItem: menus
        forPicker: true
        forFolder: true
        hasClipboard: ClipboardService.hasFiles
        onActionTriggered: id => menus.runAction(id)
    }

    NewDocumentMenu {
        id: newDocumentMenu

        anchorItem: menus
        folder: menus.pane.path
        opScope: menus.chooser.opScope
    }
}
