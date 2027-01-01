import QtQuick
import QtTest
import "../../src/quickshell/notifications/NotificationsLogic.js" as NotificationsLogic

TestCase {
    name: "NotificationsLogic"

    ListModel { id: model }

    function init() {
        model.clear()
    }

    function fill(n) {
        // Igual que el servicio: la más nueva se inserta arriba (índice 0).
        for (let i = 0; i < n; i++)
            model.insert(0, { summary: "n" + i })
    }

    function test_keeps_newest_up_to_limit() {
        fill(105)
        NotificationsLogic.trimHistory(model, 100)
        compare(model.count, 100)
        compare(model.get(0).summary, "n104")
        compare(model.get(99).summary, "n5")
    }

    function test_under_limit_untouched() {
        fill(3)
        NotificationsLogic.trimHistory(model, 100)
        compare(model.count, 3)
        compare(model.get(0).summary, "n2")
    }

    function test_exact_limit_untouched() {
        fill(100)
        NotificationsLogic.trimHistory(model, 100)
        compare(model.count, 100)
        compare(model.get(99).summary, "n0")
    }

    function test_invalid_limit_keeps_everything() {
        fill(5)
        NotificationsLogic.trimHistory(model, 0)
        compare(model.count, 5)
        NotificationsLogic.trimHistory(model, -1)
        compare(model.count, 5)
    }
}
