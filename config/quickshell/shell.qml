import QtQuick
import Quickshell
import Quickshell.Io
import "modules/bar"
import "core"
import "modules/launcher"
import "modules/osd"

ShellRoot {
    id: root

    Osd {}

    Launcher { id: launcher }

    IpcHandler {
        target: "osd"
        function act(action: string): void { OsdState.act(action) }
        function brightness(value: real): void { OsdState.brightness(value) }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { launcher.toggle() }
        function open(): void { launcher.open() }
        function close(): void { launcher.close() }
    }

    Component.onCompleted: {
        const c = Qt.createComponent(Quickshell.shellDir + "/modules/bar/shell.qml");
        if (c.status === Component.Error) {
            console.warn("bar load error:", c.errorString());
        } else {
            c.createObject(root);
        }
    }
}
