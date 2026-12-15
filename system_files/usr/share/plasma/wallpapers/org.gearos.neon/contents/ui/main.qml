// Fond d'écran animé « Verre néon violet » de GearOS : l'image de GearOS, avec des lueurs
// violettes et cyan qui dérivent lentement par-dessus. Très léger : quelques images déplacées,
// aucun calcul à chaque image. Le mode vieux PC remet un fond fixe.
import QtQuick
import org.kde.plasma.plasmoid

WallpaperItem {
    id: racine

    Rectangle {
        anchors.fill: parent
        color: "#0b0614"
    }

    Image {
        anchors.fill: parent
        source: "file:///usr/share/wallpapers/gearos-neon.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        cache: true
    }

    component Lueur: Image {
        id: l
        property real ax: 0.2
        property real ay: 0.2
        property real bx: 0.7
        property real by: 0.6
        property int duree: 30000
        property real taille: 0.7
        width: Math.max(racine.width, racine.height) * taille
        height: width
        source: "file:///usr/share/wallpapers/gearos-neon/lueur-violet.png"
        smooth: true
        asynchronous: true
        x: racine.width * ax - width / 2
        y: racine.height * ay - height / 2
        SequentialAnimation on x {
            loops: Animation.Infinite
            NumberAnimation { to: racine.width * l.bx - l.width / 2; duration: l.duree; easing.type: Easing.InOutSine }
            NumberAnimation { to: racine.width * l.ax - l.width / 2; duration: l.duree; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on y {
            loops: Animation.Infinite
            NumberAnimation { to: racine.height * l.by - l.height / 2; duration: l.duree * 1.3; easing.type: Easing.InOutSine }
            NumberAnimation { to: racine.height * l.ay - l.height / 2; duration: l.duree * 1.3; easing.type: Easing.InOutSine }
        }
        SequentialAnimation on opacity {
            loops: Animation.Infinite
            NumberAnimation { from: 0.35; to: 0.8; duration: l.duree * 0.7; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.8; to: 0.35; duration: l.duree * 0.7; easing.type: Easing.InOutSine }
        }
    }

    Lueur { ax: 0.15; ay: 0.25; bx: 0.45; by: 0.75; duree: 34000; taille: 0.8 }
    Lueur { ax: 0.85; ay: 0.80; bx: 0.55; by: 0.20; duree: 41000; taille: 0.7
            source: "file:///usr/share/wallpapers/gearos-neon/lueur-cyan.png" }
    Lueur { ax: 0.70; ay: 0.15; bx: 0.90; by: 0.55; duree: 27000; taille: 0.5 }
}
