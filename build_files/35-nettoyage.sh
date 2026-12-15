#!/usr/bin/bash
# Retire ce qui reste de Bazzite, Universal Blue et Fedora à l'écran :
# lanceurs, fenêtres de bienvenue, message du terminal, épingles du panneau.
# Les noms de commandes internes (ujust, rpm-ostree, etc.) restent : les renommer briserait les mises à jour.
set -ouex pipefail

APPS=/usr/share/applications

# ---------- 1. Fenêtres et lanceurs à l'effigie de Bazzite ----------
rm -f /etc/skel/.config/autostart/bazzite-portal.desktop \
      /etc/xdg/autostart/bazzite-announcement.desktop \
      "${APPS}"/bazzite-documentation.desktop \
      "${APPS}"/discourse.desktop
# Le « Bazzite Portal » (yafti) : caché du menu, tes applis s'installent toutes seules au 1er démarrage
for f in "${APPS}"/io.github.ublue_os.yafti_gtk.desktop "${APPS}"/yafti*.desktop; do
    if [[ -f "$f" ]]; then
        sed -i '/^NoDisplay=/d' "$f"
        sed -i '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nNoDisplay=true/' "$f"
    fi
done

# ---------- 2. Noms restants dans les lanceurs ----------
# Remplace « Bazzite » et « Universal Blue » dans les noms et descriptions visibles
for f in "${APPS}"/*.desktop /etc/xdg/autostart/*.desktop /etc/skel/.config/autostart/*.desktop; do
    if [[ -f "$f" ]] && grep -qiE '^(Name|GenericName|Comment|Keywords)(\[[^]]*\])?=.*(bazzite|universal blue)' "$f"; then
        sed -i -E "/^(Name|GenericName|Comment|Keywords)(\[[^]]*\])?=/{s/Bazzite/${OS_NAME//\//\\/}/g;s/Universal Blue/${OS_NAME//\//\\/}/g}" "$f"
    fi
done

# ---------- 3. Message d'accueil du terminal ----------
MOTD=/usr/share/ublue-os/motd
if [[ -d "${MOTD}" ]]; then
    cat > "${MOTD}/template.md" <<MD
# Bienvenue dans ${OS_NAME} 󰊴
󱋩 \`\${MOTD_IMAGE_NAME}:\${MOTD_IMAGE_BRANCH}\`
󰟀 \`\${MOTD_GREENBOOT}\`

|  Commande | Ce qu'elle fait |
| ------- | ----------- |
| \`ujust --choose\`  | Toutes les commandes du système |
| \`ujust toggle-user-motd\` | Afficher ou cacher ce message |
| \`fastfetch\` | Infos sur ton PC |

\${MOTD_TIP}
- **** [Projet ${OS_NAME}](${OS_HOME_URL})
MD
    cp -f "${MOTD}/template.md" "${MOTD}/template.sv.md"
    rm -rf "${MOTD}/tips"
    install -d "${MOTD}/tips"
    cat > "${MOTD}/tips/10-${OS_ID}.md" <<'MD'
󰋼 Tes jeux Epic Games et GOG sont dans Heroic. Steam est déjà installé.
MD
    cat > "${MOTD}/tips/20-${OS_ID}.md" <<'MD'
󰋼 ProtonPlus installe les versions de Proton (ex. Proton-GE) pour les jeux qui accrochent.
MD
    cat > "${MOTD}/tips/30-${OS_ID}.md" <<'MD'
󰋼 Une mise à jour a brisé quelque chose ? Ouvre « Revenir en arrière » dans le menu.
MD
    # Le dossier suédois pointait vers les liens de Bazzite
    ln -sfn "${MOTD}/tips" "${MOTD}/tips/sv"
fi

# ---------- 4. Magasin d'applis (Bazaar) ----------
# On garde « Bazzite DX » tel quel : c'est un autre système, réel, qu'on ne peut pas renommer.
for f in /usr/share/ublue-os/bazaar/*.yaml; do
    if [[ -f "$f" ]]; then sed -i "/DX\|loppe/!s/\bBazzite\b/${OS_NAME//\//\\/}/g" "$f"; fi
done

# ---------- 5. Noms et icônes GearOS pour les applis de l'ancien système ----------
# Les applis du système gardent leur fonction, mais prennent un nom simple et une icône GearOS (violette).
# renomme <fichier.desktop> <nom> <icône> : change le nom affiché (toutes les langues) et l'icône
renomme() {
    local f="${APPS}/$1"
    [[ -f "$f" ]] || { echo "absent : $1"; return 0; }
    awk -v nom="$2" -v ico="$3" '
        /^\[/ { section = $0 }
        section == "[Desktop Entry]" && /^Name(\[[^]]*\])?=/ { if (!fait_nom) { print "Name=" nom; fait_nom = 1 } next }
        section == "[Desktop Entry]" && /^Icon=/ { print "Icon=" ico; next }
        section == "[Desktop Entry]" && /^X-GNOME-FullName/ { next }
        { print }' "$f" > "$f.tmp" && cat "$f.tmp" > "$f" && rm -f "$f.tmp"
    echo "renommé : $1 -> $2"
}
# cache <fichier.desktop> : retire l'appli du menu (elle reste dans le système)
cache() {
    local f
    for f in "${APPS}"/$1; do
        [[ -f "$f" ]] || continue
        sed -i '/^NoDisplay=/d' "$f"
        sed -i '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nNoDisplay=true/' "$f"
        echo "caché : $(basename "$f")"
    done
}

MAGASIN=$(basename "$(grep -lis '^Exec=.*bazaar' "${APPS}"/*.desktop | head -n1)" 2>/dev/null || true)
if [[ -n "${MAGASIN}" ]]; then renomme "${MAGASIN}" "Magasin ${OS_NAME}" os-jeu-magasin; fi
renomme org.kde.dolphin.desktop              "Fichiers"                os-jeu-fichiers
renomme org.kde.konsole.desktop              "Terminal"                os-jeu-terminal
renomme systemsettings.desktop               "Configuration"           os-jeu-configuration
renomme org.kde.kinfocenter.desktop          "Infos système"           os-jeu-infos
renomme org.kde.plasma-systemmonitor.desktop "Gestionnaire des tâches" os-jeu-taches
# Ctrl+Alt+Suppr et Ctrl+Maj+Échap ouvrent le Gestionnaire des tâches (comme sur Windows);
# /etc/xdg/kglobalshortcutsrc retire Ctrl+Alt+Suppr de « Se déconnecter »
SM="${APPS}/org.kde.plasma-systemmonitor.desktop"
if [[ -f "${SM}" ]]; then
    sed -i '/^X-KDE-Shortcuts=/d' "${SM}"
    sed -i '0,/^\[Desktop Entry\]/s//[Desktop Entry]\nX-KDE-Shortcuts=Ctrl+Alt+Del,Ctrl+Shift+Esc/' "${SM}"
    grep -n 'X-KDE-Shortcuts' "${SM}"
fi
renomme org.kde.spectacle.desktop            "Capture d'écran"         os-jeu-capture
renomme org.kde.ark.desktop                  "Archives"                os-jeu-archives
renomme org.kde.filelight.desktop            "Espace disque"           os-jeu-disques
renomme org.kde.partitionmanager.desktop     "Disques"                 os-jeu-disques
renomme org.kde.kwrite.desktop               "Bloc-notes"              os-jeu-texte
renomme org.kde.kate.desktop                 "Éditeur de texte"        os-jeu-texte
renomme org.kde.gwenview.desktop             "Images"                  os-jeu-images
renomme org.kde.okular.desktop               "Lecteur PDF"             os-jeu-documents
renomme org.kde.haruna.desktop               "Vidéos"                  os-jeu-videos
renomme org.kde.kcalc.desktop                "Calculatrice"            os-jeu-calculatrice

# Ce qui ne sert pas à un joueur, ou fait double emploi avec tes applis : retiré du menu
# Outils de mesure de « Mon PC » : pas dans le menu
cache 'glmark2*.desktop'
cache 'net.lutris.Lutris.desktop'            # Heroic fait la même chose
cache 'Waydroid*.desktop'
cache 'waydroid*.desktop'
cache 'org.kde.discover*.desktop'            # remplacé par le Magasin
cache 'org.kde.khelpcenter.desktop'          # remplacé par Aide GearOS
cache 'org.kde.kmenuedit.desktop'
cache 'org.kde.plasma.emojier.desktop'

# Applis installées au premier démarrage (Flathub) : leurs noms et icônes GearOS sont posés
# dans la session de chaque personne par os-jeu-accueil (un lanceur système ne peut pas les remplacer)
LANCEURS="/usr/share/${OS_ID}/applications"
install -d "${LANCEURS}"
flatpak_lanceur() { # <id flatpak> <nom> <icône> <catégories> <types de fichiers>
    cat > "${LANCEURS}/$1.desktop" <<DESK
[Desktop Entry]
Type=Application
Name=$2
Exec=/var/lib/flatpak/exports/bin/$1 %U
TryExec=/var/lib/flatpak/exports/bin/$1
Icon=$3
Terminal=false
Categories=$4
MimeType=$5
StartupWMClass=$1
X-Flatpak=$1
X-${OS_ID}-Gere=true
DESK
}
flatpak_lanceur org.kde.haruna         "Vidéos"             os-jeu-videos       "AudioVideo;Video;Player;" "video/mp4;video/x-matroska;video/webm;video/x-msvideo;video/quicktime;video/mpeg;audio/mpeg;audio/flac;audio/ogg;audio/x-wav;"
flatpak_lanceur org.kde.gwenview       "Images"             os-jeu-images       "Graphics;Viewer;"         "image/png;image/jpeg;image/gif;image/webp;image/bmp;image/tiff;image/avif;image/jxl;"
flatpak_lanceur org.kde.okular         "Lecteur PDF"        os-jeu-documents    "Office;Viewer;"           "application/pdf;application/epub+zip;"
flatpak_lanceur org.kde.kcalc          "Calculatrice"       os-jeu-calculatrice "Utility;Calculator;"      ""
flatpak_lanceur com.usebottles.bottles "Programmes Windows" os-jeu-programmes   "Utility;Emulator;"        "application/x-ms-dos-executable;application/x-msi;application/x-ms-shortcut;application/x-msdownload;application/vnd.microsoft.portable-executable;"
sed -i 's/^Name=Programmes Windows$/Name=Programmes Windows\nComment=Installe et lance les programmes Windows (.exe)\nKeywords=exe;msi;windows;bottles;wine;/' \
    "${LANCEURS}/com.usebottles.bottles.desktop"

# Chrome est le navigateur par défaut (Firefox n'est plus installé)
cat > /usr/share/applications/mimeapps.list <<'MIME'
[Default Applications]
x-scheme-handler/http=com.google.Chrome.desktop
x-scheme-handler/https=com.google.Chrome.desktop
text/html=com.google.Chrome.desktop
application/xhtml+xml=com.google.Chrome.desktop
application/pdf=org.kde.okular.desktop
MIME

# ---------- 5b. Panneau et favoris du menu : seulement tes applis ----------
# Ordre : Poste de travail, Chrome, Steam, Heroic, Discord, Assistants IA, Magasin
EPINGLES=(os-jeu-poste.desktop com.google.Chrome.desktop steam.desktop com.heroicgameslauncher.hgl.desktop os-jeu-mode-partie.desktop
          com.discordapp.Discord.desktop os-jeu-ia.desktop)
if [[ -n "${MAGASIN}" ]]; then EPINGLES+=("${MAGASIN}"); fi
EPINGLES_CSV=$(IFS=,; echo "${EPINGLES[*]}")
python3 - "${EPINGLES_CSV}" \
    /usr/share/plasma/layout-templates/org.kde.plasma.desktop.defaultPanel/contents/layout.js \
    /usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/bazzite-pins.js \
    /usr/share/kde-settings/kde-profile/default/xdg/kicker-extra-favoritesrc <<'PY'
import re, sys, os
ids = sys.argv[1].split(",")
for chemin in sys.argv[2:]:
    if not os.path.isfile(chemin):
        print("absent :", chemin); continue
    s = open(chemin).read()
    # « Navigateur préféré » = Chrome : il apparaissait en double à côté de l'épingle Chrome
    s = re.sub(r'"preferred://browser"\s*,\s*', '', s)
    s = re.sub(r'preferred://browser\s*[;,]\s*', '', s)
    if chemin.endswith(".js"):
        # Liste de lanceurs JS : "applications:a.desktop", "applications:b.desktop", ...
        motif = re.compile(r'"applications:[^"]+"(?:\s*,\s*"applications:[^"]+")*')
        def remplace(m):
            sep = ",\n                    " if "\n" in m.group(0) else ","
            return sep.join(f'"applications:{i}"' for i in ids)
        n = len(motif.findall(s)); s = motif.sub(remplace, s)
        # Liste en une seule chaîne : "applications:a.desktop,applications:b.desktop"
        motif2 = re.compile(r'applications:[\w.\-]+\.desktop(?:,applications:[\w.\-]+\.desktop)+')
        n += len(motif2.findall(s)); s = motif2.sub(",".join(f"applications:{i}" for i in ids), s)
    else:
        motif = re.compile(r'[\w.\-]+\.desktop(?:\s*[;,]\s*[\w.\-]+\.desktop)+')
        def remplace(m):
            sep = ";" if ";" in m.group(0) else ","
            return sep.join(ids)
        n = len(motif.findall(s)); s = motif.sub(remplace, s)
    open(chemin, "w").write(s)
    print(f"{chemin} : {n} liste(s) remplacée(s)")
    for ligne in s.splitlines():
        if ".desktop" in ligne: print("   ", ligne.strip()[:220])
PY
grep -rn "preferred://browser" /usr/share/plasma/layout-templates /usr/share/plasma/shells /usr/share/kde-settings 2>/dev/null || echo "Chrome : plus de doublon dans le panneau et le menu"

# ---------- 5c. Style : sombre, accent violet ----------
mkdir -p /etc/xdg
for kg in /etc/xdg/kdeglobals /usr/share/kde-settings/kde-profile/default/xdg/kdeglobals; do
    [[ -f "$kg" ]] || [[ "$kg" == /etc/xdg/kdeglobals ]] || continue
    touch "$kg"
    awk '
        /^\[/ { if (section == "[General]" && !fait) { print "AccentColor=139,61,255"; fait = 1 } section = $0 }
        section == "[General]" && /^(AccentColor|accentColorFromWallpaper)=/ { next }
        { print }
        END { if (!fait) { if (section != "[General]") print "[General]"; print "AccentColor=139,61,255" } }' \
        "$kg" > "$kg.tmp" && cat "$kg.tmp" > "$kg" && rm -f "$kg.tmp"
    echo "== $kg"; grep -n -A3 '^\[General\]' "$kg" || true
done

# ---------- 6. Thèmes globaux de KDE nommés « Fedora » ----------
for m in /usr/share/plasma/look-and-feel/*/metadata.json; do
    if [[ -f "$m" ]] && grep -q 'Fedora' "$m"; then
        tmp=$(mktemp)
        jq --arg n "${OS_NAME}" '.KPlugin |= with_entries(
              if (.key | test("^Name")) and (.value | type == "string")
              then .value |= gsub("Fedora"; $n) else . end)' "$m" > "$tmp"
        cat "$tmp" > "$m"; rm -f "$tmp"
        jq -r '.KPlugin.Name' "$m"
    fi
done
for m in /usr/share/plasma/look-and-feel/*/metadata.desktop; do
    if [[ -f "$m" ]]; then sed -i -E "/^Name(\[[^]]*\])?=/s/Fedora/${OS_NAME//\//\\/}/g" "$m"; fi
done

# ---------- 7. Vérifications ----------
# Steam vient de Bazzite : on s'assure qu'il est bien là
rpm -q steam
# Rapport : ce qui contient encore Bazzite à un endroit visible (s'affiche dans le journal de bâtisse)
echo "=== Rapport : mentions restantes de Bazzite / Universal Blue / Fedora à l'écran ==="
grep -rIliE 'bazzite|universal blue' \
    "${APPS}" /etc/xdg/autostart /etc/skel /usr/share/ublue-os/motd \
    /usr/share/plasma/layout-templates /usr/share/kde-settings 2>/dev/null \
    | while read -r f; do
        grep -HniE '^(Name|GenericName|Comment)(\[[^]]*\])?=.*(bazzite|universal blue)|^#.*bazzite|welcome to bazzite' "$f" || true
      done
grep -iE 'bazzite|fedora' /usr/lib/os-release /etc/system-release /etc/xdg/kcm-about-distrorc || true
ls /usr/share/wallpapers /usr/share/backgrounds
echo "=== Listes de flatpaks et démarrage ==="
grep -rlis 'org.mozilla.firefox' /usr/share/ublue-os /usr/lib/systemd /usr/libexec /usr/share/bazzite* /etc 2>/dev/null | head -20 || true
systemctl list-unit-files 2>/dev/null | grep -iE 'flatpak|yafti|wait-online' || true
for g in /usr/lib/bootupd/grub2-static/*.cfg /usr/lib/bootupd/grub2-static/configs.d/*.cfg; do echo "--- $g"; grep -vE '^\s*(#|$)' "$g" | head -80; done 2>/dev/null || true
jq -c '.default, (.transports.docker | keys)' /etc/containers/policy.json || true
cat /etc/xdg/kglobalshortcutsrc || true
sysctl -n kernel.sysrq 2>/dev/null || true; tail -n1 /usr/lib/sysctl.d/60-os-jeu-sysrq.conf || true
systemctl is-enabled systemd-oomd 2>/dev/null || true
command -v mokutil kdialog notify-send python3 sysbench fio glmark2 lspci rsync udisksctl kwriteconfig6 qdbus6 qdbus-qt6 qdbus balooctl6 tuned-adm mangohud || true
python3 -c 'import PyQt6.QtWidgets; print("PyQt6 OK")' || true
echo '--- Modules externes de Configuration (pour « Mon PC »)'
grep -rls 'SystemSettingsExternalApp\|X-KDE-System-Settings-Parent-Category' /usr/share/kservices6 /usr/share/applications /usr/share/systemsettings 2>/dev/null | head -n 10 || true
ls /usr/share/systemsettings /usr/share/kservices6 2>/dev/null | head -n 30 || true
ls -la /etc/pki/akmods/certs/ 2>/dev/null || true
echo "=== Applis visibles dans le menu ==="
for f in "${APPS}"/*.desktop; do
    grep -q '^NoDisplay=true' "$f" && continue
    printf '%s\t%s\n' "$(basename "$f")" "$(grep -m1 '^Name=' "$f" | cut -d= -f2-)"
done
echo "=== Fin du rapport ==="
