#!/usr/bin/bash
# Look « Verre néon violet » : base très sombre, accent violet néon, lueurs cyan, panneaux et menus
# translucides avec flou, fond d'écran animé, écran de connexion et démarrage assortis.
set -ouex pipefail

# ---------- 1. Couleurs (KDE) ----------
# Le fichier de couleurs est dans system_files/usr/share/color-schemes/GearOSNeon.colors
mkdir -p /etc/xdg
kg=/etc/xdg/kdeglobals
touch "$kg"
python3 - "$kg" <<'PY'
import sys, configparser
f = sys.argv[1]
c = configparser.RawConfigParser(strict=False, interpolation=None)
c.optionxform = str
c.read(f, encoding="utf-8")
def met(section, cle, valeur):
    if not c.has_section(section): c.add_section(section)
    c.set(section, cle, valeur)
met("General", "ColorScheme", "GearOSNeon")
met("General", "AccentColor", "139,61,255")
if c.has_option("General", "accentColorFromWallpaper"): c.remove_option("General", "accentColorFromWallpaper")
met("KDE", "widgetStyle", "Breeze")
met("Icons", "Theme", "breeze-dark")
with open(f, "w", encoding="utf-8") as s:
    c.write(s, space_around_delimiters=False)
PY
cat "$kg"
# Les couleurs du schéma par défaut de KDE pointent aussi sur GearOS Néon (au cas où un thème le remet)
for prof in /usr/share/kde-settings/kde-profile/default/xdg/kdeglobals; do
    [[ -f "$prof" ]] && sed -i -E 's/^ColorScheme=.*/ColorScheme=GearOSNeon/; s/^AccentColor=.*/AccentColor=139,61,255/' "$prof"
done

# ---------- 2. Verre : flou fort derrière les panneaux, menus et fenêtres translucides ----------
kr=/etc/xdg/kwinrc
touch "$kr"
python3 - "$kr" <<'PY'
import sys, configparser
f = sys.argv[1]
c = configparser.RawConfigParser(strict=False, interpolation=None)
c.optionxform = str
c.read(f, encoding="utf-8")
def met(section, cle, valeur):
    if not c.has_section(section): c.add_section(section)
    c.set(section, cle, valeur)
met("Plugins", "blurEnabled", "true")
met("Plugins", "contrastEnabled", "true")
met("Effect-blur", "BlurStrength", "12")
met("Effect-blur", "NoiseStrength", "3")
with open(f, "w", encoding="utf-8") as s:
    c.write(s, space_around_delimiters=False)
PY
cat "$kr"

# ---------- 3. Fond d'écran animé (lueurs néon qui dérivent) ----------
WP_DIR=/usr/share/wallpapers
WP=$(ls "${WP_DIR}/${OS_ID}.png" "${WP_DIR}/${OS_ID}.jxl" 2>/dev/null | head -n1)
ln -sf "${OS_ID}.png" "${WP_DIR}/gearos-neon.png"
mkdir -p "${WP_DIR}/gearos-neon"
lueur() { # lueur <nom> <couleur>
    cat > "/tmp/$1.svg" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512">
  <defs><radialGradient id="g" cx="50%" cy="50%" r="50%">
    <stop offset="0" stop-color="$2" stop-opacity="0.55"/>
    <stop offset="0.35" stop-color="$2" stop-opacity="0.25"/>
    <stop offset="0.7" stop-color="$2" stop-opacity="0.07"/>
    <stop offset="1" stop-color="$2" stop-opacity="0"/>
  </radialGradient></defs>
  <rect width="512" height="512" fill="url(#g)"/>
</svg>
SVG
    rsvg-convert -w 512 -h 512 -o "${WP_DIR}/gearos-neon/$1.png" "/tmp/$1.svg"
}
lueur lueur-violet '#8b3dff'
lueur lueur-cyan '#00e5ff'
ls -la "${WP_DIR}/gearos-neon" "${WP_DIR}/gearos-neon.png"
echo "fond fixe : ${WP:-?}"

# ---------- 4. Écran de connexion (SDDM) : ton fond d'écran ----------
for t in /usr/share/sddm/themes/breeze /usr/share/sddm/themes/01-breeze-fedora; do
    [[ -d "$t" ]] || continue
    printf '[General]\nbackground=%s\ntype=image\n' "${WP_DIR}/${OS_ID}.png" > "$t/theme.conf.user"
    echo "== $t"; cat "$t/theme.conf.user"
done

# ---------- 5. Écran de démarrage (Plymouth) : fond violet très sombre ----------
PLY=/usr/share/plymouth/themes/spinner/spinner.plymouth
if [[ -f "$PLY" ]]; then
    sed -i -E '/^BackgroundStartColor=|^BackgroundEndColor=/d' "$PLY"
    sed -i -E 's/^\[two-step\]$/[two-step]\nBackgroundStartColor=0x160b2e\nBackgroundEndColor=0x05030c/' "$PLY"
    cat "$PLY"
fi
