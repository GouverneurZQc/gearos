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
󰋼 Une mise à jour a brisé quelque chose ? Au démarrage, choisis l'entrée précédente dans le menu.
MD
    # Le dossier suédois pointait vers les liens de Bazzite
    ln -sfn "${MOTD}/tips" "${MOTD}/tips/sv"
fi

# ---------- 4. Magasin d'applis (Bazaar) ----------
# On garde « Bazzite DX » tel quel : c'est un autre système, réel, qu'on ne peut pas renommer.
for f in /usr/share/ublue-os/bazaar/*.yaml; do
    if [[ -f "$f" ]]; then sed -i "/DX\|loppe/!s/\bBazzite\b/${OS_NAME//\//\\/}/g" "$f"; fi
done

# ---------- 5. Panneau et menu : Heroic et Assistants IA à la place du portail Bazzite ----------
PIN_OLD='applications:io.github.ublue_os.yafti_gtk.desktop'
PIN_NEW='applications:com.heroicgameslauncher.hgl.desktop",\n                    "applications:os-jeu-ia.desktop'
for f in /usr/share/plasma/layout-templates/org.kde.plasma.desktop.defaultPanel/contents/layout.js \
         /usr/share/plasma/shells/org.kde.plasma.desktop/contents/updates/bazzite-pins.js; do
    if [[ -f "$f" ]]; then sed -i "s|${PIN_OLD}|${PIN_NEW}|g" "$f"; fi
done
KICKER=/usr/share/kde-settings/kde-profile/default/xdg/kicker-extra-favoritesrc
if [[ -f "${KICKER}" ]]; then
    sed -i 's|io.github.ublue_os.yafti_gtk.desktop|com.heroicgameslauncher.hgl.desktop;os-jeu-ia.desktop|' "${KICKER}"
fi

# ---------- 6. Vérifications ----------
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
echo "=== Fin du rapport ==="
