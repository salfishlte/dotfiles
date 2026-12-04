pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root

    readonly property var battery: UPower.displayDevice
    readonly property var rawBattery: {
        for (const d of UPower.devices.values) {
            if (d.isLaptopBattery && d.isPresent && d.nativePath) return d
        }
        return null
    }
    readonly property bool hasBattery: (!!battery && battery.isLaptopBattery && battery.isPresent) || _sysOk
    readonly property string sysDir: {
        const np = rawBattery?.nativePath ?? ""
        if (np !== "") return "/sys/class/power_supply/" + np.split("/").pop()
        return !!battery && battery.isLaptopBattery && battery.isPresent ? "/sys/class/power_supply/BAT0" : ""
    }

    property bool _sysOk: false
    property real _sysCharge: 0
    property bool _sysCharging: false
    property bool _sysFull: false
    property real _sysRateW: 0
    property real _sysTimeSec: 0

    property string healthPct: ""
    property int cycleCount: 0
    property string modelName: ""
    property int _wakeStep: 0

    readonly property real charge: _sysOk ? _sysCharge : (hasBattery ? (battery.percentage > 1 ? battery.percentage / 100 : battery.percentage) : 0)
    readonly property bool charging: _sysOk ? _sysCharging : (hasBattery && battery.state === UPowerDeviceState.Charging)
    readonly property bool full: _sysOk ? _sysFull : (hasBattery && battery.state === UPowerDeviceState.FullyCharged)
    readonly property real rateW: _sysOk ? _sysRateW : (battery?.changeRate !== undefined ? Math.abs(battery.changeRate) : 0)
    readonly property real timeSec: {
        if (_sysOk && _sysTimeSec > 0) return _sysTimeSec
        if (!battery) return 0
        const s = charging ? battery.timeToFull : battery.timeToEmpty
        return s > 0 && !isNaN(s) ? s : 0
    }

    readonly property var _levelGlyphs: ["󰂃", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰁹"]

    function glyph() {
        if (charging) return "󰂄"
        const c = hasBattery ? charge : 1.0
        const idx = Math.max(0, Math.min(9, Math.ceil(c * 10 - 1e-9) - 1))
        return _levelGlyphs[idx]
    }

    function refresh() {
        if (sysDir === "") {
            _sysOk = false
            return
        }
        ueventFile.reload()
        const raw = ueventFile.text()
        if (!raw) return

        const kv = {}
        for (const line of raw.split("\n")) {
            const eq = line.indexOf("=")
            if (eq > 0) kv[line.slice(0, eq).trim()] = line.slice(eq + 1).trim()
        }

        const status = kv.POWER_SUPPLY_STATUS || ""
        const enNow = parseFloat(kv.POWER_SUPPLY_ENERGY_NOW)
        const enFull = parseFloat(kv.POWER_SUPPLY_ENERGY_FULL)
        const enDesign = parseFloat(kv.POWER_SUPPLY_ENERGY_FULL_DESIGN)
        const chNow = parseFloat(kv.POWER_SUPPLY_CHARGE_NOW)
        const chFull = parseFloat(kv.POWER_SUPPLY_CHARGE_FULL)
        const chDesign = parseFloat(kv.POWER_SUPPLY_CHARGE_FULL_DESIGN)
        const cap = parseFloat(kv.POWER_SUPPLY_CAPACITY)

        const nowVal = !isNaN(enNow) ? enNow : chNow
        const fullVal = !isNaN(enFull) ? enFull : chFull
        const designVal = !isNaN(enDesign) ? enDesign : chDesign

        if (!isNaN(nowVal) && !isNaN(fullVal) && fullVal > 0) {
            _sysCharge = Math.max(0, Math.min(1, nowVal / fullVal))
            _sysOk = true
        } else if (!isNaN(cap)) {
            _sysCharge = Math.max(0, Math.min(1, cap / 100))
            _sysOk = true
        }

        _sysCharging = status === "Charging"
        _sysFull = status === "Full"

        const pNow = parseFloat(kv.POWER_SUPPLY_POWER_NOW)
        const iNow = parseFloat(kv.POWER_SUPPLY_CURRENT_NOW)
        const vNow = parseFloat(kv.POWER_SUPPLY_VOLTAGE_NOW)
        let rate = 0
        if (!isNaN(pNow) && pNow > 0) rate = pNow / 1e6
        else if (!isNaN(iNow) && iNow > 0 && !isNaN(vNow) && vNow > 0) rate = (iNow * vNow) / 1e12
        _sysRateW = rate

        if (!isNaN(enNow) && !isNaN(enFull) && rate > 0.05) {
            const whNow = enNow / 1e6
            const whFull = enFull / 1e6
            _sysTimeSec = _sysCharging
                ? Math.max(0, (whFull - whNow) / rate * 3600)
                : Math.max(0, whNow / rate * 3600)
        } else if (!isNaN(chNow) && !isNaN(chFull) && !isNaN(iNow) && iNow > 50000) {
            _sysTimeSec = _sysCharging
                ? Math.max(0, (chFull - chNow) / iNow * 3600)
                : Math.max(0, chNow / iNow * 3600)
        } else {
            _sysTimeSec = 0
        }

        if (!isNaN(fullVal) && !isNaN(designVal) && designVal > 0) {
            healthPct = (fullVal * 100 / designVal).toFixed(1) + "%"
        } else if (battery?.healthSupported && battery.healthPercentage > 0) {
            healthPct = battery.healthPercentage.toFixed(1) + "%"
        } else {
            healthPct = ""
        }

        cycleCount = parseInt(kv.POWER_SUPPLY_CYCLE_COUNT) || 0
        modelName = (kv.POWER_SUPPLY_MODEL_NAME || battery?.model || "").trim()
    }

    FileView {
        id: ueventFile
        path: root.sysDir !== "" ? (root.sysDir + "/uevent") : ""
        blockLoading: true
        printErrors: false
    }

    Timer {
        id: wakeRetry
        interval: 1200
        onTriggered: {
            root.refresh()
            if (root._wakeStep === 1) {
                root._wakeStep = 2
                interval = 2000
                restart()
            } else {
                root._wakeStep = 0
            }
        }
    }

    Connections {
        target: Clock
        function onResumed() {
            root.refresh()
            root._wakeStep = 1
            wakeRetry.interval = 1200
            wakeRetry.restart()
        }
    }

    Connections {
        target: root.battery
        function onPercentageChanged() { root.refresh() }
        function onStateChanged() { root.refresh() }
        function onChangeRateChanged() { root.refresh() }
    }

    onSysDirChanged: refresh()
    Component.onCompleted: refresh()
}
