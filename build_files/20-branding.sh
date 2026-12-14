#!/usr/bin/bash
# Remplace le nom et les logos de Bazzite et de Fedora par les tiens.
# Les marques Bazzite et Fedora ne doivent pas apparaître dans un OS qu'on redistribue sous un autre nom.
set -ouex pipefail

B=/ctx/branding
LOGO_SVG="${B}/logo.svg"
LOGO_BLANC_SVG="${B}/logo-blanc.svg"
WORDMARK_SVG="${B}/wordmark-blanc.svg"
# Pas de lettrage fourni : on en fabrique un avec le nom de l'OS
if [[ ! -f "${WORDMARK_SVG}" ]]; then
    NOM_XML=$(printf '%s' "${OS_NAME}" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')
    WORDMARK_SVG=$(mktemp --suffix=.svg)
    shopt -u patsub_replacement 2>/dev/null || true
    MODELE=$(<"${B}/wordmark-blanc.svg.in")
    printf '%s\n' "${MODELE//@OS_NAME@/${NOM_XML}}" > "${WORDMARK_SVG}"
fi
WALLPAPER="${B}/wallpaper.png"

svg2png() { # svg2png <source.svg> <largeur> <sortie.png>
    rsvg-convert -w "$2" -o "$3" "$1"
}

# ---------- 1. os-release : nom de l'OS partout dans le système ----------
# shellcheck source=/dev/null
source /usr/lib/os-release
FEDORA_VERSION=$(rpm -E %fedora)
BAZZITE_VERSION="${OSTREE_VERSION:-${VERSION_ID}}"

tee /usr/lib/os-release <<OSREL
NAME="${OS_NAME}"
VERSION="${BAZZITE_VERSION} (${OS_EDITION})"
RELEASE_TYPE=${RELEASE_TYPE:-stable}
ID=${OS_ID}
ID_LIKE="bazzite fedora"
VERSION_ID=${VERSION_ID}
VERSION_CODENAME="${OS_EDITION}"
PRETTY_NAME="${OS_NAME}"
ANSI_COLOR="0;38;2;${OS_ANSI_RGB}"
LOGO=${OS_ID}-logo
CPE_NAME="cpe:/o:${IMAGE_VENDOR,,}:${OS_ID}:${FEDORA_VERSION}"
DEFAULT_HOSTNAME="${OS_ID}"
HOME_URL="${OS_HOME_URL}"
DOCUMENTATION_URL="${OS_HOME_URL}"
SUPPORT_URL="${OS_HOME_URL}"
BUG_REPORT_URL="${OS_HOME_URL}/issues"
SUPPORT_END=${SUPPORT_END:-}
VARIANT="${OS_EDITION}"
VARIANT_ID=${IMAGE_NAME}
OSTREE_VERSION='${BAZZITE_VERSION}'
BUILD_ID="${BUILD_ID:-${BAZZITE_VERSION}}"
BOOTLOADER_NAME="${OS_NAME}"
IMAGE_ID="${IMAGE_NAME}-${BAZZITE_VERSION}"
OSREL

# Nom utilisé par le menu de démarrage GRUB
echo "${OS_NAME} release ${FEDORA_VERSION}" > /etc/system-release

# ---------- 2. image-info.json : les outils Bazzite suivent ton image ----------
# Les outils de Bazzite (mises à jour, réglages matériel) lisent ce fichier.
# On garde les mots « nvidia » / « deck » dans le nom : ils s'en servent pour reconnaître l'édition.
INFO=/usr/share/ublue-os/image-info.json
if [[ -f "${INFO}" ]]; then
    tmp=$(mktemp)
    jq --arg name "${IMAGE_NAME}" \
       --arg vendor "${IMAGE_VENDOR,,}" \
       --arg ref "ostree-image-signed:docker://ghcr.io/${IMAGE_VENDOR,,}/${IMAGE_NAME}" \
       '."image-name"=$name | ."image-vendor"=$vendor | ."image-ref"=$ref | ."image-tag"="latest" | ."image-branch"="stable"' \
       "${INFO}" > "${tmp}"
    cat "${tmp}" > "${INFO}"
    rm -f "${tmp}"
fi

# ---------- 3. Logos ----------
TMPL=$(mktemp -d)
svg2png "${LOGO_SVG}" 512 "${TMPL}/logo-512.png"
svg2png "${LOGO_SVG}" 256 "${TMPL}/logo-256.png"
svg2png "${LOGO_SVG}" 128 "${TMPL}/logo-128.png"
svg2png "${LOGO_SVG}" 48  "${TMPL}/logo-48.png"
svg2png "${LOGO_BLANC_SVG}" 512 "${TMPL}/logo-blanc-512.png"
svg2png "${LOGO_BLANC_SVG}" 256 "${TMPL}/logo-blanc-256.png"

# Icônes nommées (distributor-logo = icône du menu Démarrer de KDE)
ICONS=/usr/share/icons/hicolor
install -Dm644 "${LOGO_SVG}"       "${ICONS}/scalable/places/distributor-logo.svg"
install -Dm644 "${LOGO_BLANC_SVG}" "${ICONS}/scalable/places/distributor-logo-white.svg"
install -Dm644 "${LOGO_SVG}"       "${ICONS}/scalable/places/${OS_ID}-logo.svg"
install -Dm644 "${LOGO_BLANC_SVG}" "${ICONS}/scalable/places/${OS_ID}-logo-white.svg"
for s in 16 22 24 32 36 48 64 96 128 256; do
    mkdir -p "${ICONS}/${s}x${s}/places"
    svg2png "${LOGO_SVG}" "${s}" "${ICONS}/${s}x${s}/places/${OS_ID}-logo.png"
done

# On remplace aussi les fichiers Bazzite/Fedora par le tien, sous leur nom d'origine,
# pour que toutes les applis qui les cherchent affichent ton logo.
for f in "${ICONS}"/scalable/places/bazzite-logo*.svg "${ICONS}"/scalable/places/distributor-logo-steamdeck.svg; do
    if [[ -e "$f" ]]; then install -m644 "${LOGO_SVG}" "$f"; fi
done
for f in "${ICONS}"/*/bazzite-logo-icon.png; do
    [[ -e "$f" ]] || continue
    s=$(basename "$(dirname "$f")"); s=${s%%x*}
    svg2png "${LOGO_SVG}" "${s}" "$f"
done

PIX=/usr/share/pixmaps
for f in fedora-logo.png fedora_logo_med.png fedora-logo-sprite.png fedora-gdm-logo.png system-logo.png; do
    install -Dm644 "${TMPL}/logo-256.png" "${PIX}/${f}"
done
install -Dm644 "${TMPL}/logo-48.png"        "${PIX}/fedora-logo-small.png"
install -Dm644 "${TMPL}/logo-blanc-256.png" "${PIX}/system-logo-white.png"
install -Dm644 "${TMPL}/logo-blanc-256.png" "${PIX}/fedora_whitelogo_med.png"
install -Dm644 "${LOGO_BLANC_SVG}"          "${PIX}/fedora_whitelogo.svg"
install -Dm644 "${LOGO_SVG}"                "${PIX}/fedora-logo-sprite.svg"
install -Dm644 "${TMPL}/logo-512.png"       "${PIX}/${OS_ID}-logo.png"

# Logo dans le terminal (fastfetch) : on retire le dessin Bazzite
if [[ -f /usr/share/ublue-os/bazzite/logo.svg ]]; then
    install -m644 "${LOGO_SVG}" /usr/share/ublue-os/bazzite/logo.svg
fi
if [[ -f /usr/share/ublue-os/bazzite/logo.txt ]]; then
    printf '%s\n' "${OS_NAME}" > /usr/share/ublue-os/bazzite/logo.txt
fi

# ---------- 4. Écran de démarrage (Plymouth) ----------
PLY=/usr/share/plymouth/themes/spinner
if [[ -d "${PLY}" ]]; then
    rsvg-convert -h 48 -o "${PLY}/watermark.png" "${WORDMARK_SVG}"
fi

# ---------- 5. « À propos de ce système » dans KDE ----------
cat > /etc/xdg/kcm-about-distrorc <<KCM
[General]
LogoPath=/usr/share/pixmaps/system-logo-white.png
Name=${OS_NAME}
Website=${OS_HOME_URL}
Variant=${OS_EDITION}
KCM

# ---------- 6. Fond d'écran par défaut (bureau et écran de connexion) ----------
WP_DIR=/usr/share/wallpapers
install -Dm644 "${WALLPAPER}" "${WP_DIR}/${OS_ID}.png"
if cjxl "${WALLPAPER}" "${WP_DIR}/${OS_ID}.jxl" -q 95; then
    WP="${WP_DIR}/${OS_ID}.jxl"
else
    WP="${WP_DIR}/${OS_ID}.png"
fi
mkdir -p /usr/share/backgrounds
ln -sf "${WP}" /usr/share/backgrounds/default.jxl
ln -sf "${WP}" /usr/share/backgrounds/default-dark.jxl
# Paquet de fond d'écran KDE de Bazzite : on le pointe sur le tien
for img in "${WP_DIR}"/bazzite/*/contents/images/*; do
    if [[ -e "$img" || -L "$img" ]]; then ln -sf "${WP}" "$img"; fi
done
# On retire les fonds d'écran à l'effigie de Bazzite et Universal Blue
rm -f "${WP_DIR}"/bazzite-blue.png "${WP_DIR}"/bazzite-glass.png "${WP_DIR}"/ublue.png \
      "${WP_DIR}"/convergence.jxl "${WP_DIR}"/convergence.png \
      "${WP_DIR}"/giants.jxl "${WP_DIR}"/penguins.jxl
# ... et ceux de Fedora (F45, Fedora, fonds GNOME)
rm -rf "${WP_DIR}"/F[0-9][0-9] "${WP_DIR}"/Fedora \
       /usr/share/backgrounds/f[0-9][0-9] /usr/share/backgrounds/fedora-workstation
# Ton fond d'écran en paquet KDE (il apparaît sous ton nom dans le choix des fonds d'écran)
PKG="${WP_DIR}/${OS_ID}-fond"
install -d "${PKG}/contents/images" "${PKG}/contents/images_dark"
ln -sf "${WP}" "${PKG}/contents/images/3840x2160.${WP##*.}"
ln -sf "${WP}" "${PKG}/contents/images_dark/3840x2160.${WP##*.}"
NOM_JSON=$(printf '%s' "${OS_NAME}" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')
printf '{"KPlugin":{"Id":"%s-fond","Name":"%s","Authors":[{"Name":"%s"}],"License":"CC-BY-SA-4.0"}}\n' \
    "${OS_ID}" "${NOM_JSON}" "${NOM_JSON}" > "${PKG}/metadata.json"
# KDE prend son fond par défaut dans « Default », dans « Next » ou dans le thème global : tout pointe sur le tien
rm -rf "${WP_DIR}/Default"
ln -s "${OS_ID}-fond" "${WP_DIR}/Default"
for img in "${WP_DIR}"/Next/contents/images*/*; do
    if [[ -e "$img" || -L "$img" ]]; then ln -sf "${WP}" "$img"; fi
done
for lnf in /usr/share/plasma/look-and-feel/*/contents/defaults; do
    if [[ ! -f "$lnf" ]]; then continue; fi
    if grep -q '^\[Wallpaper\]' "$lnf"; then
        awk -v img="${OS_ID}-fond" '
            /^\[/ { dans = ($0 == "[Wallpaper]") }
            dans && /^Image=/ { next }
            { print }
            /^\[Wallpaper\]$/ { print "Image=" img }
        ' "$lnf" > "${lnf}.tmp" && cat "${lnf}.tmp" > "$lnf" && rm -f "${lnf}.tmp"
    else
        printf '\n[Wallpaper]\nImage=%s\n' "${OS_ID}-fond" >> "$lnf"
    fi
    grep -A2 '^\[Wallpaper\]' "$lnf"
done

rm -rf "${TMPL}"
