#!/usr/bin/bash
# Démarre la clé « GearOS Essai » dans une machine virtuelle (Secure Boot désactivé, sans disque dur)
# et prend des captures jusqu'au bureau.
# Usage : tests/essai.sh <iso> <dossier-résultats>
set -uo pipefail
ISO="$1"; OUT="$2"
mkdir -p "$OUT"
MON=/tmp/qemu-essai.sock
RES="${OUT}/resultats.txt"; : > "$RES"
note() { echo "$*" | tee -a "$RES"; }

CODE=/usr/share/OVMF/OVMF_CODE_4M.fd; VARS=/usr/share/OVMF/OVMF_VARS_4M.fd
cp "$VARS" /tmp/vars-essai.fd
hmp() { echo "$1" | socat - "UNIX-CONNECT:${MON}" >/dev/null 2>&1; }
snap() { hmp "screendump ${OUT}/$1.png -f png"; sleep 1; echo "capture: $1"; }

qemu-system-x86_64 -enable-kvm -cpu host -machine q35 -smp 4 -m 8G \
    -drive "if=pflash,format=raw,unit=0,readonly=on,file=${CODE}" -drive "if=pflash,format=raw,unit=1,file=/tmp/vars-essai.fd" \
    -drive "file=${ISO},media=cdrom,readonly=on,if=none,id=cd0" -device "ide-cd,drive=cd0,bootindex=1" \
    -device virtio-vga,xres=1920,yres=1080 -device qemu-xhci -device usb-tablet \
    -nic user,model=virtio-net-pci -display none \
    -monitor "unix:${MON},server,nowait" -serial "file:${OUT}/console.log" &
QEMU_PID=$!
sleep 6; snap "01-menu-de-la-cle"

# Bureau atteint quand l'écran n'est plus noir et a beaucoup de couleurs (fond d'écran GearOS)
bureau() {
    python3 -I -W ignore - "$1" <<'PY'
import sys
from PIL import Image
try:
    im = Image.open(sys.argv[1]).convert("RGB").resize((320, 180))
except Exception:
    sys.exit(1)
px = list(im.getdata())
noir = sum(1 for p in px if sum(p) < 40) / len(px)
couleurs = len(set((p[0] // 16, p[1] // 16, p[2] // 16) for p in px))
sys.exit(0 if noir < 0.5 and couleurs > 40 else 1)
PY
}
t=0; ok=0
while (( t < 900 )); do
    hmp "screendump /tmp/ecran-essai.png -f png"; sleep 1
    if (( t >= 60 )) && bureau /tmp/ecran-essai.png; then ok=1; break; fi
    (( t % 60 == 0 )) && cp /tmp/ecran-essai.png "${OUT}/02-demarrage-$(printf %04d $t)s.png"
    sleep 9; t=$((t + 10))
done
if (( ok )); then
    note "Bureau de l'essai affiché après environ ${t} s"
    sleep 45; snap "03-bureau-essai"
    sleep 30; snap "04-bureau-essai-plus-tard"
else
    note "ÉCHEC : pas de bureau après ${t} s"
    snap "03-ECHEC"
fi
hmp quit; wait "$QEMU_PID" 2>/dev/null || true
note "Console : $(grep -c . "${OUT}/console.log" 2>/dev/null || echo 0) lignes"
(( ok ))
