import QtTest
import "../../src/quickshell/bluetooth/BluetoothLogic.js" as BluetoothLogic
import "../../src/quickshell/clipboard/ClipboardLogic.js" as ClipboardLogic

TestCase {
    name: "CriticalServiceLogic"

    function test_bluetooth_icon_classification() {
        compare(BluetoothLogic.iconFor({ icon: "input-mouse", name: "Mouse" }), "󰍽")
        compare(BluetoothLogic.iconFor({ icon: "audio-card", name: "Headphones" }), "󰋋")
        compare(BluetoothLogic.iconFor({ icon: "input-gaming", name: "Controller" }), "󰊗")
        compare(BluetoothLogic.iconFor({ icon: "", name: "Unknown device" }), "󰂯")
    }

    function test_clipboard_list_parsing() {
        const items = ClipboardLogic.parseList(
            "12\tHello world\n"
            + "13\t[[ binary data 44 KiB png 1206x758 ]]\n"
            + "invalid line\n"
        )

        compare(items.length, 2)
        compare(items[0].id, "12")
        compare(items[0].isImage, false)
        compare(items[1].id, "13")
        compare(items[1].isImage, true)
        compare(items[1].extension, "png")
    }
}
