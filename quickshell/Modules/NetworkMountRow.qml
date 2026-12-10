import QtQuick
import qs.Common
import qs.Services
import qs.DCommon.FileBrowser

FilePlaceRow {
    id: row

    required property var modelData
    required property var host

    property bool touchLongPressed: false

    signal menuRequested(real pointX, real pointY)

    label: modelData.name
    iconName: modelData.iconName
    preferGlyph: true
    tooltipText: modelData.kernel ? [modelData.path, modelData.source].filter(text => text).join("\n") : ""
    actionIcon: modelData.mounted ? "eject" : "play_arrow"
    actionTooltip: FilesFormat.mountAction(modelData)
    busy: NetworkService.busyIds.includes(modelData.id)
    dropPath: modelData.mounted ? modelData.path : ""
    onClicked: {
        if (touchLongPressed)
            return;
        NetworkService.open(modelData, modelData.mounted || SettingsData.mountOnClick ? host.navigateRequested : null);
    }
    onMiddleClicked: NetworkService.open(modelData, host.tabRequested)
    onDropped: drop => host.dropRequested(modelData.path, drop)
    onSpringLoaded: host.navigateRequested(modelData.path)
    onActionTriggered: NetworkService.toggle(modelData)

    TapHandler {
        acceptedButtons: Qt.RightButton
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onTapped: point => row.menuRequested(point.position.x, point.position.y)
    }

    // Touch equivalent of the right-click menu.
    TapHandler {
        acceptedDevices: PointerDevice.TouchScreen
        longPressThreshold: 0.5
        onLongPressed: {
            row.touchLongPressed = true;
            row.menuRequested(point.position.x, point.position.y);
        }
        onPressedChanged: {
            if (!pressed) {
                Qt.callLater(() => {
                    row.touchLongPressed = false;
                });
            }
        }
    }
}
