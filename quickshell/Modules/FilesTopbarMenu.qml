pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.DCommon.FileBrowser

DMenu {
    id: menu

    property var topbar: null
    property Item anchor: null
    property string section: "more"

    readonly property bool viewOnly: section === "view"
    readonly property bool moreRows: section === "more"
    readonly property bool foldedView: moreRows && (topbar.compact || !topbar.showViewControls)
    readonly property bool modeRows: viewOnly || (foldedView && topbar.showViewControls)
    readonly property bool viewRows: viewOnly || foldedView
    readonly property bool folderRows: viewRows && topbar.folderRemembered

    x: anchor ? anchor.parent.x + anchor.x + anchor.width - width : 0
    y: anchor ? anchor.parent.y + anchor.y + anchor.height + Theme.spacingXS : 0

    function toggle(button, which) {
        if (visible && section === which) {
            close();
            return;
        }
        anchor = button;
        section = which;
        open();
    }

    function pick(action) {
        close();
        action();
    }

    Repeater {
        model: topbar.viewModes

        DMenuItem {
            required property var modelData

            visible: menu.modeRows
            text: modelData.label
            iconName: modelData.icon
            checked: topbar.viewMode === modelData.value
            onClicked: menu.pick(() => topbar.viewModeSelected(modelData.value))
        }
    }

    DMenuDivider {
        visible: menu.viewOnly
    }

    DMenuItem {
        visible: menu.viewRows
        text: I18n.tr("Zoom in", "menu entry making the file view bigger")
        iconName: "zoom_in"
        onClicked: topbar.zoomRequested(1)
    }

    DMenuItem {
        visible: menu.viewRows
        text: I18n.tr("Zoom out", "menu entry making the file view smaller")
        iconName: "zoom_out"
        onClicked: topbar.zoomRequested(-1)
    }

    DMenuDivider {
        visible: menu.viewOnly
    }

    DMenuItem {
        visible: menu.modeRows
        text: topbar.previewLabel
        iconName: "view_sidebar"
        checked: topbar.previewOpen
        onClicked: menu.pick(() => topbar.previewToggled())
    }

    DMenuItem {
        visible: menu.viewRows && topbar.previewExpandable
        text: topbar.previewExpandLabel
        iconName: "open_in_full"
        onClicked: menu.pick(() => topbar.previewExpandRequested())
    }

    DMenuItem {
        visible: menu.foldedView && topbar.showSplit
        text: I18n.tr("Split view", "tooltip on the button showing a second pane")
        iconName: "splitscreen_vertical_add"
        checked: topbar.splitView
        onClicked: menu.pick(() => topbar.splitToggled())
    }

    DMenuItem {
        id: columnsRow

        visible: menu.viewRows && topbar.allowColumns && topbar.viewMode === "list" && !topbar.virtualActive && !topbar.resultsActive
        text: I18n.tr("Columns", "view menu entry choosing which list columns are shown")
        iconName: "view_column"
        submenu: true
        onClicked: topbar.columnsMenuRequested(menu, columnsRow)
    }

    DMenuDivider {
        visible: menu.viewOnly && topbar.folderRemembered
    }

    DMenuItem {
        visible: menu.folderRows
        text: topbar.useForAllLabel
        iconName: "done_all"
        onClicked: menu.pick(() => topbar.useForAllFoldersRequested())
    }

    DMenuItem {
        visible: menu.folderRows
        enabled: topbar.folderHasSettings
        text: topbar.resetFolderLabel
        iconName: "restart_alt"
        onClicked: menu.pick(() => topbar.resetFolderRequested())
    }

    DMenuDivider {
        visible: menu.foldedView
    }

    DMenuItem {
        visible: menu.moreRows && !topbar.creationBlocked
        text: FileActions.label("newFolder")
        iconName: FileActions.icon("newFolder")
        onClicked: menu.pick(() => topbar.newFolderRequested())
    }

    DMenuItem {
        id: newDocumentRow

        visible: menu.moreRows && !topbar.creationBlocked
        text: FileActions.label("newDocument")
        iconName: FileActions.icon("newDocument")
        submenu: true
        onClicked: topbar.newDocumentRequested(menu, newDocumentRow)
    }

    DMenuDivider {
        visible: menu.moreRows && !topbar.creationBlocked
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("newWindow")
        iconName: FileActions.icon("newWindow")
        onClicked: menu.pick(() => topbar.newWindowRequested())
    }

    DMenuItem {
        visible: menu.moreRows && !topbar.creationBlocked
        text: FileActions.label("properties")
        iconName: FileActions.icon("properties")
        onClicked: menu.pick(() => topbar.propertiesRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        enabled: !topbar.virtualActive
        text: FileActions.label("copyPath")
        iconName: FileActions.icon("copyPath")
        onClicked: menu.pick(() => topbar.copyPathRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("reload")
        iconName: FileActions.icon("reload")
        onClicked: menu.pick(() => topbar.reloadRequested())
    }

    DMenuItem {
        visible: menu.moreRows && SandboxService.available("terminal")
        enabled: !topbar.creationBlocked
        text: FileActions.label("openTerminal")
        iconName: FileActions.icon("openTerminal")
        onClicked: menu.pick(() => topbar.terminalRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("shortcuts")
        iconName: FileActions.icon("shortcuts")
        onClicked: menu.pick(() => topbar.shortcutsRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("settings")
        iconName: FileActions.icon("settings")
        onClicked: menu.pick(() => topbar.settingsRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("closeWindow")
        iconName: FileActions.icon("closeWindow")
        onClicked: menu.pick(() => topbar.closeWindowRequested())
    }
}
