import QtTest
import "../../src/quickshell/network/WifiQrLogic.js" as WifiQrLogic

TestCase {
    name: "WifiQrLogic"

    function parse(text) {
        return WifiQrLogic.parseWifiQr(text)
    }

    function test_plain_wpa() {
        compare(parse("WIFI:T:WPA;S:MiRed;P:secreta123;;"),
            { ssid: "MiRed", password: "secreta123", security: "WPA", hidden: false })
    }

    function test_escaped_characters() {
        compare(parse("WIFI:T:WPA;S:Mi Red\\;Casa;P:clave\\:123;H:false;;"),
            { ssid: "Mi Red;Casa", password: "clave:123", security: "WPA", hidden: false })
        const info = parse("WIFI:S:a\\\\b\\,c\\:d\\\"e;T:WPA;P:x\\;y\\\\z\\,w\\\"q;;")
        compare(info.ssid, "a\\b,c:d\"e")
        compare(info.password, "x;y\\z,w\"q")
    }

    function test_open_network() {
        compare(parse("WIFI:T:nopass;S:Cafeteria;;"),
            { ssid: "Cafeteria", password: "", security: "nopass", hidden: false })
        // Sin T ni P también es abierta.
        compare(parse("WIFI:S:Biblioteca;;").security, "nopass")
        // Con nopass se ignora una P sobrante.
        compare(parse("WIFI:T:NOPASS;S:Bar;P:algo;;").password, "")
    }

    function test_hidden() {
        compare(parse("WIFI:T:WPA;S:Oculta;P:pw;H:true;;").hidden, true)
        compare(parse("WIFI:T:WPA;S:Oculta;P:pw;H:TRUE;;").hidden, true)
        compare(parse("WIFI:T:WPA;S:Visible;P:pw;H:false;;").hidden, false)
        compare(parse("WIFI:T:WPA;S:Visible;P:pw;;").hidden, false)
    }

    function test_lowercase_prefix_and_keys() {
        compare(parse("wifi:t:wpa;s:Casa;p:pw;;"),
            { ssid: "Casa", password: "pw", security: "WPA", hidden: false })
    }

    function test_field_order() {
        const expected = { ssid: "Casa", password: "pw", security: "SAE", hidden: true }
        compare(parse("WIFI:S:Casa;T:SAE;P:pw;H:true;;"), expected)
        compare(parse("WIFI:P:pw;H:true;S:Casa;T:SAE;;"), expected)
        compare(parse("WIFI:H:true;P:pw;T:sae;S:Casa;;"), expected)
    }

    function test_missing_trailing_separators() {
        compare(parse("WIFI:T:WPA;S:Casa;P:pw"),
            { ssid: "Casa", password: "pw", security: "WPA", hidden: false })
        compare(parse("WIFI:T:WEP;S:Casa;P:pw;").security, "WEP")
        // zbarimg termina la salida con un salto de línea.
        compare(parse("WIFI:T:WPA;S:Casa;P:pw;;\n").ssid, "Casa")
    }

    function test_security_defaults() {
        compare(parse("WIFI:S:Casa;P:pw;;").security, "WPA")
        compare(parse("WIFI:T:;S:Casa;;").security, "nopass")
    }

    function test_quoted_values() {
        const info = parse("WIFI:T:WPA;S:\"Mi Red\";P:\"clave 1\";;")
        compare(info.ssid, "Mi Red")
        compare(info.password, "clave 1")
        // Una comilla escapada al final no cuenta como envoltorio.
        compare(parse("WIFI:T:WPA;S:\"abc\\\";P:pw;;").ssid, "\"abc\"")
        compare(parse("WIFI:T:WPA;S:a\"b;P:pw;;").ssid, "a\"b")
    }

    function test_not_wifi() {
        compare(parse("https://example.com/WIFI:S:x;;"), null)
        compare(parse("Hola mundo"), null)
        compare(parse(""), null)
        compare(parse(null), null)
        compare(parse("MECARD:N:Juan;;"), null)
    }

    function test_empty_ssid() {
        compare(parse("WIFI:T:WPA;S:;P:pw;;"), null)
        compare(parse("WIFI:T:WPA;P:pw;;"), null)
        compare(parse("WIFI:T:WPA;S:\"\";P:pw;;"), null)
    }

    function test_enterprise_rejected() {
        compare(parse("WIFI:T:WPA2-EAP;S:Oficina;E:PEAP;PH2:MSCHAPV2;I:ana;P:pw;;"), null)
        compare(parse("WIFI:T:WPA;S:Oficina;E:TTLS;I:ana;P:pw;;"), null)
    }
}
