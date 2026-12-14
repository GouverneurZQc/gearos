#!/usr/bin/bash
# Logiciels installés dans l'image elle-même.
# Steam, Lutris, Proton, MangoHud, Gamescope et les pilotes viennent déjà de Bazzite.
# Les applis de bureau (navigateur, Discord, etc.) passent par flatpaks.list,
# installées au premier démarrage : c'est plus léger et elles se mettent à jour seules.
set -ouex pipefail

PAQUETS=(
    librsvg2-tools   # sert à fabriquer les logos à la bâtisse
    libjxl-utils     # sert à convertir le fond d'écran
    kdialog          # fenêtre de question d'Aide GearOS
    libnotify        # avis « Installation de tes applis »
    glibc-langpack-fr # français
)
dnf5 install -y --setopt=install_weak_deps=False "${PAQUETS[@]}"

# Exemple pour ajouter un logiciel du système (paquet Fedora) :
# dnf5 install -y htop
