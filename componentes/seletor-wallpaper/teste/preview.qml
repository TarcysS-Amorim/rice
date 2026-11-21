// preview.qml — só pra testar/renderizar os componentes fora do Quickshell.
import QtQuick
import QtQuick.Window
import ".."

Window {
    id: win
    width: 1920
    height: 1080
    visible: true
    color: "black"

    property var all: wallpapers          // vem do Python
    property int hueFilter: -1
    property var shown: hueFilter < 0 ? all : all.filter(w => w.bucket === hueFilter)
    property color accent: "#5fb3b3"

    Image {
        anchors.fill: parent
        source: all.length ? "file://" + all[0].thumb : ""
        fillMode: Image.PreserveAspectCrop
    }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.45) }

    Column {
        anchors.centerIn: parent
        spacing: 14

        // Barra de cima: faixa de cor + contador
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: bar.implicitWidth + 32
            height: 36
            radius: 18
            color: Qt.rgba(0.07, 0.07, 0.07, 0.85)
            border.color: Qt.rgba(1, 1, 1, 0.08)
            Row {
                id: bar
                anchors.centerIn: parent
                spacing: 16
                HueStrip {
                    id: hue
                    objectName: "hue"
                    anchors.verticalCenter: parent.verticalCenter
                    bgColor: "#131313"
                    selectedValue: win.hueFilter
                    onValueSelected: v => win.hueFilter = v
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: (carousel.currentIndex + 1) + "/" + win.shown.length
                    color: "#c8c8c8"
                    font.pixelSize: 13
                }
            }
        }

        SliceCarousel {
            id: carousel
            objectName: "carousel"
            width: win.width
            height: sliceHeight
            model: win.shown
            accent: win.accent
            onApplied: (item, idx) => console.log("APLICAR", item.title, idx)
            onCancelled: console.log("CANCELAR")
        }
    }
}
