import QtQuick 2.12
Rectangle {
    id: root
    color: '#0E0D0C'
    property bool activatedInCalamares: false
    property int slide: 0
    property var slides: [
        ['Welcome', 'Sharp. Light. Yours.'],
        ['Light and fast', 'A responsive desktop for new and older computers.'],
        ['Private by default', 'Your system, your choices.'],
        ['Made for builders and gamers', 'Tools for creating, working, and playing.']
    ]
    function onActivate() { activatedInCalamares = true }
    function onLeave() { activatedInCalamares = false }
    Timer { interval: 6000; repeat: true; running: root.activatedInCalamares; onTriggered: root.slide = (root.slide + 1) % root.slides.length }
    Column {
        anchors.centerIn: parent
        width: parent.width * 0.8
        spacing: 18
        Text { text: root.slides[root.slide][0]; color: '#E5A63F'; font.pixelSize: 32; font.bold: true; width: parent.width; wrapMode: Text.WordWrap }
        Text { text: root.slides[root.slide][1]; color: '#F3E6CF'; font.pixelSize: 19; width: parent.width; wrapMode: Text.WordWrap }
    }
}
