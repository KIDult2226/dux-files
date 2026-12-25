pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.Widgets

DMenu {
    id: menu

    property var topbar: null
    property Item anchor: null
    property string section: "more"

    readonly property bool viewOnly: section === "view"
    readonly property bool moreRows: section === "more"
    readonly property bool foldedView: moreRows && (menu.topbar.compact || !menu.topbar.showViewControls)
    readonly property bool modeRows: viewOnly || (foldedView && menu.topbar.showViewControls)
    readonly property bool viewRows: viewOnly || foldedView
    readonly property bool folderRows: viewRows && menu.topbar.folderRemembered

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
        model: menu.topbar.viewModes

        DMenuItem {
            required property var modelData

            visible: menu.modeRows
            text: modelData.label
            iconName: modelData.icon
            checked: menu.topbar.viewMode === modelData.value
            onClicked: menu.pick(() => menu.topbar.viewModeSelected(modelData.value))
        }
    }

    DMenuDivider {
        visible: menu.viewOnly
    }

    DMenuItem {
        visible: menu.viewRows
        text: I18n.tr("Zoom in", "menu entry making the file view bigger")
        iconName: "zoom_in"
        onClicked: menu.topbar.zoomRequested(1)
    }

    DMenuItem {
        visible: menu.viewRows
        text: I18n.tr("Zoom out", "menu entry making the file view smaller")
        iconName: "zoom_out"
        onClicked: menu.topbar.zoomRequested(-1)
    }

    DMenuDivider {
        visible: menu.viewOnly
    }

    DMenuItem {
        visible: menu.modeRows
        text: menu.topbar.previewLabel
        iconName: "view_sidebar"
        checked: menu.topbar.previewOpen
        onClicked: menu.pick(() => menu.topbar.previewToggled())
    }

    DMenuItem {
        visible: menu.viewRows && menu.topbar.previewExpandable
        text: menu.topbar.previewExpandLabel
        iconName: "open_in_full"
        onClicked: menu.pick(() => menu.topbar.previewExpandRequested())
    }

    DMenuItem {
        visible: menu.foldedView && menu.topbar.showSplit
        text: I18n.tr("Split view", "tooltip on the button showing a second pane")
        iconName: "splitscreen_vertical_add"
        checked: menu.topbar.splitView
        onClicked: menu.pick(() => menu.topbar.splitToggled())
    }

    DMenuItem {
        id: columnsRow

        visible: menu.viewRows && menu.topbar.allowColumns && menu.topbar.viewMode === "list" && !menu.topbar.virtualActive && !menu.topbar.resultsActive
        text: I18n.tr("Columns", "view menu entry choosing which list columns are shown")
        iconName: "view_column"
        submenu: true
        onClicked: menu.topbar.columnsMenuRequested(menu, columnsRow)
    }

    DMenuDivider {
        visible: menu.viewOnly && menu.topbar.folderRemembered
    }

    DMenuItem {
        visible: menu.folderRows
        text: menu.topbar.useForAllLabel
        iconName: "done_all"
        onClicked: menu.pick(() => menu.topbar.useForAllFoldersRequested())
    }

    DMenuItem {
        visible: menu.folderRows
        enabled: menu.topbar.folderHasSettings
        text: menu.topbar.resetFolderLabel
        iconName: "restart_alt"
        onClicked: menu.pick(() => menu.topbar.resetFolderRequested())
    }

    DMenuDivider {
        visible: menu.foldedView
    }

    DMenuItem {
        visible: menu.moreRows && !menu.topbar.creationBlocked
        text: FileActions.label("newFolder")
        iconName: FileActions.icon("newFolder")
        onClicked: menu.pick(() => menu.topbar.newFolderRequested())
    }

    DMenuItem {
        id: newDocumentRow

        visible: menu.moreRows && !menu.topbar.creationBlocked
        text: FileActions.label("newDocument")
        iconName: FileActions.icon("newDocument")
        submenu: true
        onClicked: menu.topbar.newDocumentRequested(menu, newDocumentRow)
    }

    DMenuDivider {
        visible: menu.moreRows && !menu.topbar.creationBlocked
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("newWindow")
        iconName: FileActions.icon("newWindow")
        onClicked: menu.pick(() => menu.topbar.newWindowRequested())
    }

    DMenuItem {
        visible: menu.moreRows && !menu.topbar.creationBlocked
        text: FileActions.label("properties")
        iconName: FileActions.icon("properties")
        onClicked: menu.pick(() => menu.topbar.propertiesRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        enabled: !menu.topbar.virtualActive
        text: FileActions.label("copyPath")
        iconName: FileActions.icon("copyPath")
        onClicked: menu.pick(() => menu.topbar.copyPathRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("reload")
        iconName: FileActions.icon("reload")
        onClicked: menu.pick(() => menu.topbar.reloadRequested())
    }

    DMenuItem {
        visible: menu.moreRows && SandboxService.available("terminal")
        enabled: !menu.topbar.creationBlocked
        text: FileActions.label("openTerminal")
        iconName: FileActions.icon("openTerminal")
        onClicked: menu.pick(() => menu.topbar.terminalRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("shortcuts")
        iconName: FileActions.icon("shortcuts")
        onClicked: menu.pick(() => menu.topbar.shortcutsRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("settings")
        iconName: FileActions.icon("settings")
        onClicked: menu.pick(() => menu.topbar.settingsRequested())
    }

    DMenuItem {
        visible: menu.moreRows
        text: FileActions.label("closeWindow")
        iconName: FileActions.icon("closeWindow")
        onClicked: menu.pick(() => menu.topbar.closeWindowRequested())
    }
}
