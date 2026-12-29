import QtQuick
import qs.Services
import qs.Modules.Plugins
import "."

PluginComponent {
    id: root
    pluginId: "niriDS"
    pluginService: PluginService

    // Control Center Integration
    ccWidgetIcon: "computer"
    ccWidgetPrimaryText: "Display Settings"
    ccWidgetSecondaryText: {
        const displays = NiriDS.displays || [];
        const enabledCount = displays.filter(d => !d.disabled).length;
        return enabledCount + " active display" + (enabledCount === 1 ? "" : "s");
    }
    ccWidgetIsActive: NiriDS.modalVisible

    onCcWidgetToggled: {
        root.toggleMenu();
    }

    function toggleMenu() {
        NiriDS.toggleModal();
    }
}
