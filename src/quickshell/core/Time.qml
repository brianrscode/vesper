pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root
    // Locale ligado al idioma activo para que las fechas se actualicen al cambiarlo.
    readonly property var locale: Qt.locale(I18n.qtLocaleName)
    readonly property string shortTime: format("HH:mm")
    // Segundos por separado para poder aplicarles un estilo independiente.
    readonly property string seconds: format("ss")
    readonly property string time: format("HH:mm:ss")
    readonly property string date: capitalize(format(I18n.t("time.dateFormat", "dddd, MMMM dd")))
    readonly property string weekdayDay: format("ddd dd")
    readonly property string month: format("MMMM")

    // Formatea la hora actual con el locale del idioma activo.
    function format(pattern: string): string {
        return clock.date.toLocaleString(root.locale, pattern)
    }

    function capitalize(value: string): string {
        return value.charAt(0).toUpperCase() + value.slice(1)
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
}
