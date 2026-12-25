import QtQuick
import qs.Common
import qs.Services

MenuPlaceRow {
    id: row

    required property var modelData
    required property var host

    property bool touchLongPressed: false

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
