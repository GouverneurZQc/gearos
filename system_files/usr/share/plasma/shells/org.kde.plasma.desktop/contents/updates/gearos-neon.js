// GearOS : fond d'écran animé « Verre néon violet » (une seule fois par compte).
// Le mode vieux PC (os-jeu-vieux-pc) remet ensuite un fond fixe s'il est actif.
desktops().forEach(function (d) {
    d.wallpaperPlugin = "org.gearos.neon";
});
