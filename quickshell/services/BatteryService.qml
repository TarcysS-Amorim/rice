pragma Singleton
pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Services.UPower
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    // ADAPTADO: o upstream pega devices.values[0], que numa máquina sem bateria
    // é o primeiro periférico que o UPower listar — aqui, a pilha do mouse
    // Bluetooth (battery_hidpp_battery_0). O isLaptopBattery é o campo que o
    // próprio Quickshell documenta como "use this to check if your device is a
    // valid battery". Num desktop isso dá null, e os guards abaixo evitam o
    // TypeError que o upstream não precisava tratar.
    readonly property UPowerDevice battery: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
    readonly property int batteryState: battery ? battery.state : UPowerDeviceState.Unknown
    readonly property real batteryPercentage: battery ? battery.percentage : 0

    property bool autoManageEnabled: false

    Component.onCompleted: _getProcess.running = true

    // Read current state
    Process {
        id: _getProcess
        command: ["gdbus", "call", "--system", "--dest", "org.freedesktop.UPower", "--object-path", `/org/freedesktop/UPower/devices/battery_${root.battery.nativePath}`, "--method", "org.freedesktop.DBus.Properties.Get", "org.freedesktop.UPower.Device", "ChargeThresholdEnabled"]
        running: false
        stdout: SplitParser {
            onRead: data => {
                root.autoManageEnabled = data.includes("true");
            }
        }
    }

    Process {
        id: _setProcess
        running: false
    }

    function enableAutoManage() {
        _setProcess.command = ["gdbus", "call", "--system", "--dest", "org.freedesktop.UPower", "--object-path", `/org/freedesktop/UPower/devices/battery_${root.battery.nativePath}`, "--method", "org.freedesktop.UPower.Device.EnableChargeThreshold", "true"];
        _setProcess.running = true;
        autoManageEnabled = true;
    }

    function disableAutoManage() {
        _setProcess.command = ["gdbus", "call", "--system", "--dest", "org.freedesktop.UPower", "--object-path", `/org/freedesktop/UPower/devices/battery_${root.battery.nativePath}`, "--method", "org.freedesktop.UPower.Device.EnableChargeThreshold", "false"];
        _setProcess.running = true;
        autoManageEnabled = false;
    }

    function toggleAutoManage() {
        autoManageEnabled ? disableAutoManage() : enableAutoManage();
    }
}
