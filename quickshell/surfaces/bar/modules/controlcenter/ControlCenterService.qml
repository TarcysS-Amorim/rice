pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services

Singleton {
    id: root
    property bool isLoading: false

    // Static module definitions
    readonly property var moduleDefs: [
        {
            id: "network",
            name: "Network",
            priority: 13,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "android_wifi_4_bar"
        },
        {
            id: "bluetooth",
            name: "Bluetooth",
            priority: 12,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "bluetooth"
        },
        {
            id: "audioOutput",
            name: "Audio",
            priority: 11,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "volume_up"
        },
        {
            id: "audioInput",
            name: "Microphone",
            priority: 10,
            interactive: true,
            hasPage: true,
            isAlias: true,
            aliasOf: "audioOutput",
            expandedIcon: "mic"
        },
        {
            id: "notifications",
            name: "Notifications",
            priority: 9,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "notifications"
        },
        {
            id: "screen",
            name: "Screen",
            priority: 8,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "wb_sunny"
        },
        {
            id: "update",
            name: "Update",
            priority: 7,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "deployed_code_update"
        },
        {
            id: "systray",
            name: "Systray",
            priority: 6,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "widgets"
        },
        {
            id: "colorPicker",
            name: "Color Picker",
            priority: 5,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "colorize"
        },
        {
            id: "clock",
            name: "Clock",
            priority: 4,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "schedule"
        },
        {
            id: "inhibitor",
            name: "Inhibitor",
            priority: 3,
            interactive: true,
            hasPage: true,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "moon_stars"
        },
        {
            id: "recording",
            name: "Recording",
            priority: 2,
            interactive: GlobalData.isRecording,
            hasPage: false,
            isAlias: false,
            aliasOf: "",
            expandedIcon: "videocam"
        },
        {
            id: "power",
            name: "Power",
            priority: 1,
            interactive: false,
            hasPage: false,
            isAlias: false,
            aliasOf: "",
            expandedIcon: PowerProfilesService.materialSymbol
        }
    ]

    // Page map
    readonly property var pageMap: ({
            "network": networkComponent,
            "bluetooth": bluetoothComponent,
            "audioOutput": audioComponent,
            "audioInput": audioComponent,
            "screen": screenComponent,
            "notifications": notificationsComponent,
            "update": updatesComponent,
            "systray": systrayComponent,
            "colorPicker": colorPickerComponent,
            "clock": clockComponent,
            "inhibitor": inhibitorComponent
        })

    // Page components
    Component {
        id: networkComponent
        NetworkPage {}
    }
    Component {
        id: bluetoothComponent
        BluetoothPage {}
    }
    Component {
        id: audioComponent
        AudioPage {}
    }
    Component {
        id: screenComponent
        ScreenPage {}
    }
    Component {
        id: notificationsComponent
        NotificationsPage {}
    }
    Component {
        id: systrayComponent
        SystrayPage {}
    }
    Component {
        id: colorPickerComponent
        ColorPickerPage {}
    }
    Component {
        id: updatesComponent
        UpdatesPage {}
    }
    Component {
        id: clockComponent
        ClockPage {}
    }
    Component {
        id: inhibitorComponent
        InhibitorPage {}
    }

    // Expandable modules (mirrors current bar order)
    property var expandableModules: []

    // Current expanded page index
    property int currentExpandableIndex: GlobalCache.controlCenterExpandableIndex
    property int currentBarIndex: GlobalCache.controlCenterBarIndex

    onCurrentExpandableIndexChanged: {
        GlobalCache.controlCenterExpandableIndex = currentExpandableIndex;
        _updateCurrentBarIndex();
    }

    onCurrentBarIndexChanged: GlobalCache.controlCenterBarIndex = currentBarIndex

    function _updateCurrentBarIndex() {
        currentBarIndex = _barModelIndexOf(expandableModules[currentExpandableIndex]?.id ?? "");
    }

    Component.onCompleted: {
        _buildBarModel();

        if (currentExpandableIndex === -1 || currentExpandableIndex >= expandableModules.length)
            currentExpandableIndex = expandableModules.length - 1;
    }

    // Dynamic resolvers
    // The ONLY place service/state reads happen. Safe here because they do NOT
    // affect list structure — only per-item display and active state.
    function activeFor(id) {
        switch (id) {
        case "network":
            return true;
        case "bluetooth":
            return true;
        case "audioOutput":
            return true;
        case "audioInput":
            return true;
        case "screen":
            return true;
        case "notifications":
            return true;
        case "update":
            return UpdateService.updateCount > 0;
        case "systray":
            return true;
        case "colorPicker":
            return true;
        case "clock":
            return ClockService.countdownRunning || ClockService.stopwatchRunning || ClockService.countdownPaused || ClockService.stopwatchPaused;
        case "inhibitor":
            return InhibitorService.inhibit;
        case "recording":
            return GlobalData.isRecording;
        case "power":
            return PowerProfiles.profile !== PowerProfile.Balanced;
        default:
            return true;
        }
    }

    function activeColorFor(id) {
        switch (id) {
        case "recording":
            return GlobalData.isRecording ? Theme.colors.error : Theme.colors.white;
        default:
            return Theme.colors.white;
        }
    }

    function filledStateFor(id) {
        switch (id) {
        case "recording":
            return GlobalData.isRecording;
        default:
            return false;
        }
    }

    function statusIconFor(id) {
        switch (id) {
        case "network":
            return NetworkService.materialSymbol;
        case "bluetooth":
            return BluetoothService.materialSymbol;
        case "audioOutput":
            return AudioService.materialSymbolSink;
        case "audioInput":
            return AudioService.materialSymbolSource;
        case "screen":
            return BrightnessService.materialSymbol;
        case "notifications":
            return NotificationService.materialSymbol;
        case "update":
            return UpdateService.materialSymbol;
        case "colorPicker":
            return ColorPickerService.materialSymbol;
        case "clock":
            return ClockService.materialSymbol;
        case "inhibitor":
            return InhibitorService.materialSymbol;
        case "power":
            return PowerProfilesService.materialSymbol;
        case "recording":
            return GlobalData.isRecording ? "videocam" : "videocam_off";
        case "systray":
            return "widgets";
        default:
            return "";
        }
    }

    function onLeftClickFor(id, barName) {
        const def = moduleDefs.find(m => m.id === id);
        if (def.id === "recording" && GlobalData.isRecording) {
            Quickshell.execDetached(["sh", "-c", `${Paths.screenRecordScript} stop quickshell notif`]);
        }

        const targetId = (def && def.aliasOf) ? def.aliasOf : id;
        const idx = expandableModules.findIndex(m => m.id === targetId);
        if (idx !== -1) {
            currentExpandableIndex = idx;
            GlobalStates.expandedBarModule = barName;
        }
    }

    // Bar ListModel
    // ADAPTADO: a barra mostra só o que está acontecendo de fato. Os ícones
    // puramente informativos (gravação, inibidor, timer, updates, perfil de
    // energia) somem quando inativos em vez de ficarem esmaecidos; os módulos
    // permanentes (rede, áudio, brilho...) têm activeFor() === true e seguem
    // sempre visíveis. As páginas de quem sumiu continuam acessíveis pelas
    // abas do painel expandido.
    // Ordenado por prioridade asc. Usa insert/remove/move pro ListView animar.
    ListModel {
        id: barModel
    }

    readonly property alias model: barModel

    property bool _syncing: false

    function _buildBarModel() {
        barModel.clear();
        for (const def of _visibleDefs())
            barModel.append({
                moduleId: def.id
            });
        refreshExpandedList();
        _updateCurrentBarIndex();
    }

    function _visibleDefs() {
        return _sortedDefs().filter(d => root.activeFor(d.id));
    }

    function _sortedDefs() {
        const defs = [...moduleDefs];
        defs.sort((a, b) => {
            const aa = root.activeFor(a.id);
            const ba = root.activeFor(b.id);
            if (aa !== ba)
                return aa ? 1 : -1;
            return a.priority - b.priority;
        });
        return defs;
    }

    // Called by each delegate's onActiveChanged to move the item to its new position.
    function onActiveChanged(id) {
        _syncBarModel();
    }

    function _syncBarModel() {
        // Remover um item destrói o delegate, o que reavalia o binding de
        // `active` dele e chama isto de volta no meio do remove(). Guarda
        // contra reentrância — o estado em si não muda nessa volta.
        if (_syncing)
            return;
        _syncing = true;

        const target = _visibleDefs();

        for (let i = barModel.count - 1; i >= 0; i--) {
            const id = barModel.get(i).moduleId;
            if (!target.some(d => d.id === id))
                barModel.remove(i);
        }

        for (let i = 0; i < target.length; i++) {
            const id = target[i].id;
            const curPos = _barModelIndexOf(id);
            if (curPos === -1)
                barModel.insert(i, {
                    moduleId: id
                });
            else if (curPos !== i)
                barModel.move(curPos, i, 1);
        }

        _syncing = false;
        _updateCurrentBarIndex();
    }

    // Snap the expanded list to the current bar order, keeping the selected
    // module selected. Called when the control center expands, not live.
    function refreshExpandedList() {
        const selectedId = expandableModules[currentExpandableIndex]?.id ?? "";
        expandableModules = _expandedDefs();
        if (selectedId !== "") {
            const newIndex = expandableModules.findIndex(m => m.id === selectedId);
            if (newIndex !== -1 && newIndex !== currentExpandableIndex)
                currentExpandableIndex = newIndex;
        }
    }

    // Tabbable (hasPage && !isAlias) definitions, na mesma ordem da barra.
    // ADAPTADO: parte da lista completa, não do barModel, senão as páginas dos
    // ícones escondidos (updates, timer, inibidor) sumiriam junto com eles e
    // não haveria como chegar nelas.
    function _expandedDefs() {
        return _sortedDefs().filter(d => d.hasPage && !d.isAlias);
    }

    Connections {
        target: UpdateService
        function onUpdateCountChanged() {
            _syncBarModel();
        }
    }

    Connections {
        target: ClockService
        function onCountdownRunningChanged() {
            _syncBarModel();
        }
        function onStopwatchRunningChanged() {
            _syncBarModel();
        }
        function onCountdownPausedChanged() {
            _syncBarModel();
        }
        function onStopwatchPausedChanged() {
            _syncBarModel();
        }
    }

    Connections {
        target: InhibitorService
        function onInhibitChanged() {
            _syncBarModel();
        }
    }

    // CORRIGIDO (bug do upstream, não é adaptação de NixOS): isRecording é
    // propriedade do GlobalData, não do GlobalSettings. Apontando pro alvo
    // errado o handler nunca disparava — o ícone de gravação do centro de
    // controle não se atualizava ao começar/parar de gravar. O próprio
    // Quickshell avisava: "no signal of the target matches the name".
    Connections {
        target: GlobalData
        function onIsRecordingChanged() {
            _syncBarModel();
        }
    }

    Connections {
        target: PowerProfiles
        ignoreUnknownSignals: true
        function onProfileChanged() {
            _syncBarModel();
        }
    }

    function _barModelIndexOf(id) {
        for (let i = 0; i < barModel.count; i++)
            if (barModel.get(i).moduleId === id)
                return i;
        return -1;
    }
}
