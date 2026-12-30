import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../core"


Item {
  id: root
  anchors.fill: parent
  focus: true
  implicitWidth: 580
  // Crece con los resultados hasta el máximo actual (una fila aunque no haya ninguno,
  // para que el mensaje de "sin resultados" tenga sitio). 132 = márgenes (32) +
  // búsqueda (44) + spacing (12) + una fila (44); 46 = fila (44) + separación (2).
  implicitHeight: Math.min(480, 132 + 46 * Math.max(0, resultsList.count - 1))

  LauncherRanking { id: ranking }

  // La primera fila queda seleccionada al abrir y cada vez que cambia la búsqueda.
  property int selectedIndex: 0
  // Última posición global del cursor: si la lista se mueve bajo un cursor quieto, el
  // MouseArea igual avisa onPositionChanged; solo un movimiento real cambia la selección.
  property point lastMouse: Qt.point(-1, -1)

  // Un "?" inicial encierra la consulta: el resto se busca en Google.
  readonly property bool isWebSearch: searchInput.text.trim().startsWith("?")
  readonly property string webQuery: isWebSearch ? searchInput.text.trim().slice(1).trim() : ""

  function focusSearch(): void {
    searchInput.forceActiveFocus()
  }

  Timer {
    id: focusRetry
    interval: 120
    repeat: false
    onTriggered: root.focusSearch()
  }

  Component.onCompleted: {
    ranking.load()
    searchInput.text = ""
    Qt.callLater(root.focusSearch)
    focusRetry.start()
  }

  ScriptModel {
    id: filteredApps
    objectProp: "id"
    values: {
      if (root.isWebSearch) return root.webQuery === "" ? [] : [{
        id: "vesper:web-search",
        name: root.webQuery,
        genericName: I18n.t("launcher.searchGoogle"),
        iconSource: Qt.resolvedUrl("../assets/icons/launcher/search.svg")
      }];
      const all = [...DesktopEntries.applications.values];
      const q = searchInput.text.trim().toLowerCase();
      const score = entry => ranking.scores[entry.id.endsWith(".desktop") ? entry.id : entry.id + ".desktop"] || 0;
      const textPriority = entry => {
        const name = (entry.name || "").toLowerCase();
        const generic = (entry.genericName || "").toLowerCase();
        if (name === q) return 3;
        if (name.startsWith(q)) return 2;
        if (generic.startsWith(q)) return 1;
        return 0;
      };
      if (q === "") return all.sort((a, b) => score(b) - score(a) || a.name.localeCompare(b.name));
      return all.filter(d =>
        (d.name && d.name.toLowerCase().includes(q)) ||
        (d.genericName && d.genericName.toLowerCase().includes(q)) ||
        (d.keywords && d.keywords.some(k => k.toLowerCase().includes(q))) ||
        (d.categories && d.categories.some(c => c.toLowerCase().includes(q)))
      ).sort((a, b) => {
        const an = a.name.toLowerCase();
        const bn = b.name.toLowerCase();
        return textPriority(b) - textPriority(a) || score(b) - score(a) || an.localeCompare(bn);
      });
    }
  }

  function launchApp(entry) {
    if (entry.id === "vesper:web-search") {
      Quickshell.execDetached(["xdg-open", "https://www.google.com/search?q="
        + encodeURIComponent(root.webQuery)]);
    } else {
      ranking.logLaunch(entry);
      entry.execute();
    }
    Mode.close();
  }

  Rectangle {
      id: launcherBox
      anchors.fill: parent
      radius: 16
      color: Theme.base
      border.color: Theme.border
      border.width: 1

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // Header
        // Text {
        //   text: I18n.t("launcher.applicationsText")
        //   color: Theme.primary
        //   font.pixelSize: 14
        //   font.family: Theme.fontDisplay
        //   font.bold: true
        // }

        // Search bar
        Rectangle {
          Layout.fillWidth: true
          height: 44
          radius: 10
          color: Theme.surface
          border.color: searchInput.activeFocus ? Theme.primary : Theme.border
          border.width: 1

          Behavior on border.color {
            ColorAnimation { duration: 150 }
          }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 10

            Text {
              text: ""
              color: Theme.muted
              font.pixelSize: 16
              font.family: Theme.fontMono
              Layout.alignment: Qt.AlignVCenter
            }

            TextInput {
              id: searchInput
              Layout.fillWidth: true
              Layout.alignment: Qt.AlignVCenter
              color: Theme.text
              font.pixelSize: 15
              font.family: Theme.fontMono
              clip: true
              Accessible.role: Accessible.EditableText
              Accessible.name: I18n.t("launcher.searchAccessibleName")

              Text {
                anchors.fill: parent
                text: I18n.t("launcher.inputText")
                color: Theme.muted
                font: parent.font
                visible: !parent.text && !parent.activeFocus
                verticalAlignment: Text.AlignVCenter
              }

              onTextChanged: {
                root.selectedIndex = 0;
                resultsList.positionViewAtBeginning();
              }

              Keys.onEscapePressed: Mode.close()

              Keys.onPressed: event => {
                if (event.key === Qt.Key_Down) {
                  event.accepted = true;
                  root.selectedIndex = Math.min(root.selectedIndex + 1, resultsList.count - 1);
                  resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                } else if (event.key === Qt.Key_Up) {
                  event.accepted = true;
                  root.selectedIndex = Math.max(root.selectedIndex - 1, 0);
                  resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                  event.accepted = true;
                  if (root.selectedIndex >= 0) {
                    const entry = filteredApps.values[root.selectedIndex];
                    if (entry) root.launchApp(entry);
                  }
                } else if (event.key === Qt.Key_Tab) {
                  event.accepted = true;
                  root.selectedIndex = Math.min(root.selectedIndex + 1, resultsList.count - 1);
                  resultsList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                }
              }
            }
          }
        }

        // Results count (total de aplicaciones, ej. 95 applications or 1 application)
        // Text {
        //   text: resultsList.count + " application" + (resultsList.count !== 1 ? "s" : "")
        //   color: Theme.muted
        //   font.pixelSize: 11
        //   font.family: Theme.fontMono
        // }

        // App list
        ListView {
          id: resultsList
          Layout.fillWidth: true
          Layout.fillHeight: true
          model: filteredApps
          clip: true
          spacing: 2
          boundsBehavior: Flickable.StopAtBounds
          currentIndex: root.selectedIndex
          // La selección se dibuja en cada fila (ver delegate): el highlight animado de
          // ListView se quedaba en la posición vieja al filtrar.
          highlightFollowsCurrentItem: false

          delegate: Rectangle {
            id: delegateRoot
            required property var modelData
            required property int index

            // `iconSource` es un SVG local; `icon` es un nombre del tema de iconos.
            readonly property string iconSource: modelData.iconSource ?? ""
            readonly property string iconName: modelData.icon ?? ""

            Accessible.role: Accessible.Button
            Accessible.name: (modelData.name ?? I18n.t("launcher.applicationFallback"))
              + (modelData.genericName ? " - " + modelData.genericName : "")

            width: resultsList.width
            height: 44
            radius: 8
            // Fondo y barrita de la fila seleccionada (teclado o ratón).
            color: root.selectedIndex === delegateRoot.index ? Theme.surfaceHigh : "transparent"

            Rectangle {
              visible: root.selectedIndex === delegateRoot.index
              width: 3
              height: 24
              radius: 2
              color: Theme.primary
              anchors.left: parent.left
              anchors.leftMargin: 2
              anchors.verticalCenter: parent.verticalCenter
            }

            RowLayout {
              anchors.fill: parent
              anchors.leftMargin: 12
              anchors.rightMargin: 12
              spacing: 12

              // App icon
              Item {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                Layout.alignment: Qt.AlignVCenter

                // Fixed sourceSize from the start: with 0 an SVG renders at its native
                // size, and huge ones trigger "qt.svg.draw: buffer size is too big".
                Image {
                  anchors.fill: parent
                  sourceSize: Qt.size(28, 28)
                  fillMode: Image.PreserveAspectFit
                  source: delegateRoot.iconSource !== ""
                    ? delegateRoot.iconSource
                    : Quickshell.iconPath(delegateRoot.iconName, true)
                  visible: delegateRoot.iconSource !== "" || delegateRoot.iconName !== ""
                }

                // Fallback icon
                Text {
                  anchors.centerIn: parent
                  text: ""
                  color: Theme.primary
                  font.pixelSize: 20
                  font.family: Theme.fontMono
                  visible: delegateRoot.iconSource === "" && delegateRoot.iconName === ""
                }
              }

              // App info
              ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                Text {
                  text: delegateRoot.modelData.name ?? ""
                  color: root.selectedIndex === delegateRoot.index ? Theme.text : Theme.subtext
                  font.pixelSize: 13
                  font.family: Theme.fontMono
                  font.bold: root.selectedIndex === delegateRoot.index
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                }

                Text {
                  text: delegateRoot.modelData.genericName ?? delegateRoot.modelData.comment ?? ""
                  color: Theme.muted
                  font.pixelSize: 11
                  font.family: Theme.fontMono
                  elide: Text.ElideRight
                  Layout.fillWidth: true
                  visible: text !== ""
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.launchApp(delegateRoot.modelData)
              onPositionChanged: mouse => {
                const p = mapToGlobal(mouse.x, mouse.y);
                if (p.x === root.lastMouse.x && p.y === root.lastMouse.y) return;
                // El primer aviso solo registra dónde estaba el cursor al abrir.
                const first = root.lastMouse.x < 0;
                root.lastMouse = Qt.point(p.x, p.y);
                if (!first) root.selectedIndex = delegateRoot.index;
              }
            }
          }

          // Empty state
          Text {
            anchors.centerIn: parent
            text: "  " + I18n.t("launcher.noResults")
            color: Theme.muted
            font.pixelSize: 14
            font.family: Theme.fontMono
            visible: resultsList.count === 0 && searchInput.text !== ""
          }
        }

        // Footer hint
        // RowLayout {
        //   Layout.fillWidth: true
        //   spacing: 16

        //   Row {
        //     spacing: 4
        //     Rectangle {
        //       width: hintUp.width + 8; height: 18; radius: 4; color: Theme.surface
        //       Text { id: hintUp; anchors.centerIn: parent; text: "↑↓"; color: Theme.muted; font.pixelSize: 10; font.family: Theme.fontMono }
        //     }
        //     Text { text: "navigate"; color: Theme.muted; font.pixelSize: 10; font.family: Theme.fontMono; anchors.verticalCenter: parent.verticalCenter }
        //   }

        //   Row {
        //     spacing: 4
        //     Rectangle {
        //       width: hintEnter.width + 8; height: 18; radius: 4; color: Theme.surface
        //       Text { id: hintEnter; anchors.centerIn: parent; text: "⏎"; color: Theme.muted; font.pixelSize: 10; font.family: Theme.fontMono }
        //     }
        //     Text { text: "launch"; color: Theme.muted; font.pixelSize: 10; font.family: Theme.fontMono; anchors.verticalCenter: parent.verticalCenter }
        //   }

        //   Row {
        //     spacing: 4
        //     Rectangle {
        //       width: hintEsc.width + 8; height: 18; radius: 4; color: Theme.surface
        //       Text { id: hintEsc; anchors.centerIn: parent; text: "esc"; color: Theme.muted; font.pixelSize: 10; font.family: Theme.fontMono }
        //     }
        //     Text { text: "close"; color: Theme.muted; font.pixelSize: 10; font.family: Theme.fontMono; anchors.verticalCenter: parent.verticalCenter }
        //   }

        //   Item { Layout.fillWidth: true }
        // }
      }
  }
}
