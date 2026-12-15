#!/usr/bin/bash
# Teste l'installateur GearOS dans une machine virtuelle, comme sur un portable avec Windows.
# Usage : tests/installation.sh <iso> <cote|remplacer|apercu> <dossier-résultats>
#         tests/installation.sh <dossier-sans-cle> sans-cle <dossier-résultats>
#  sans-cle : pas de clé USB. L'installateur est copié sur un 2e disque (« F: ») dans deux partitions
#  GEARBOOT (FAT32) et GEARDATA (exFAT), à côté d'une partition de fichiers. GearOS doit aller
#  seulement dans l'espace libre de ce 2e disque ; le disque de Windows ne doit pas changer.
#         tests/installation.sh <dossier-sans-cle> portable <dossier-résultats>
#  portable : un seul disque (portable). C: réduit dans Windows, GEARBOOT et GEARDATA créées dans
#  l'espace libéré, partition de récupération à la fin, partition EFI de Windows de 100 Mo.
#  GearOS doit aller à côté de Windows sans changer aucune partition existante.
#  1. Disque de 128 Go avec un faux Windows (partition EFI de Windows, partition NTFS avec des fichiers)
#     et de l'espace libre, comme après « Réduire le volume » dans Windows.
#  2. Démarre la clé USB, répond à l'écran GearOS (1 = à côté, 2 = remplacer), installe.
#  3. Passe l'écran bleu de la clé Secure Boot, démarre GearOS, redémarre pour voir le menu (Windows).
#  4. Vérifie le disque : Windows et ses fichiers intacts (à côté) ou effacés (remplacer).
set -uo pipefail
ISO="$1"; MODE="$2"; OUT="$3"
mkdir -p "$OUT"
DISQUE="/tmp/disque-${MODE}.raw"
MON="/tmp/qemu-${MODE}.sock"
RES="${OUT}/resultats.txt"
# LENT=1 : PC comme le portable de David (disque dur 5400 tr/min, 8 Go dont une partie prise par la carte
# graphique) : 6 Go de mémoire et un disque bridé (100 Mo/s, 120 opérations/s, partagé par la lecture
# de GEARDATA et l'écriture de GearOS, comme sur un vrai disque dur).
LENT="${LENT:-0}"
MEMOIRE=8G; FREIN=""; ATTENTE=2100
if (( LENT )); then MEMOIRE=6G; FREIN=",throttling.bps-total=104857600,throttling.iops-total=120"; ATTENTE=12600; fi
: > "$RES"
note() { echo "$*" | tee -a "$RES"; }

# ---------- 1. Faux portable avec Windows ----------
if [[ "$MODE" == "auto" ]]; then
    # Disque préparé par installer-gearos.ps1 dans un vrai Windows (disque virtuel converti en raw) :
    # C: réduit par le script, GEARBOOT et GEARDATA créées et remplies par lui, réponses dans gearos-auto.txt.
    mv "$DISQUE_SOURCE" "$DISQUE"
    LOOP=$(sudo losetup -fP --show "$DISQUE")
    M=$(mktemp -d)
    note "Disque préparé par le script PowerShell dans Windows :"
    sudo sfdisk -l "$LOOP" | sed 's/^/   /' >> "$RES"
    sudo lsblk -o NAME,SIZE,FSTYPE,LABEL "$LOOP" | sed 's/^/   /' >> "$RES"
    NTFS=$(sudo blkid -o device -t LABEL=Windows "${LOOP}"p* 2>/dev/null | head -n1)
    sudo mount -t ntfs-3g -o ro "$NTFS" "$M"
    SOMME_AVANT=$(sudo sha256sum "$M/Users/David/Pictures/photo-vacances.jpg" | cut -d' ' -f1); sudo umount "$M"
    GBP=$(sudo blkid -o device -t LABEL=GEARBOOT "${LOOP}"p* | head -n1)
    sudo mount -o ro "$GBP" "$M"
    note "GEARBOOT : $(sudo ls "$M" | tr '\n' ' ')"
    sudo test -f "$M/gearos-auto.txt" && note "Réponses du script : $(sudo grep -v '^MOTDEPASSE=' "$M/gearos-auto.txt" | tr '\n' ' ')" || note "ÉCHEC : gearos-auto.txt absent"
    sudo umount "$M"
    WIN_PARTS_AVANT=$(sudo sfdisk -d "$LOOP" | grep '^/dev' | sed 's/^[^:]*://')
    sudo losetup -d "$LOOP"
else
rm -f "$DISQUE"; truncate -s 128G "$DISQUE"
if [[ "$MODE" == "portable" ]]; then
    # Comme un portable après « Réduire le volume » sur C: puis GEARBOOT et GEARDATA créées
    # dans l'espace libéré ; la récupération de Windows reste à la fin du disque.
    sfdisk "$DISQUE" <<'P'
label: gpt
size=100MiB, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI system partition"
size=16MiB, type=E3C9E316-0B5C-4DB8-817D-F92DF00215AE, name="Microsoft reserved partition"
size=50GiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
start=266999808, size=1433600, type=DE94BBA4-06D1-4D40-A16A-BFD50179D6AC, name="Recovery"
P
    sfdisk -a "$DISQUE" <<'P'
size=1GiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
size=8GiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
P
else
sfdisk "$DISQUE" <<'P'
label: gpt
size=260MiB, type=C12A7328-F81F-11D2-BA4B-00A0C93EC93B, name="EFI system partition"
size=16MiB, type=E3C9E316-0B5C-4DB8-817D-F92DF00215AE, name="Microsoft reserved partition"
size=50GiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
size=700MiB, type=DE94BBA4-06D1-4D40-A16A-BFD50179D6AC, name="Recovery"
P
fi
LOOP=$(sudo losetup -fP --show "$DISQUE")
sudo mkfs.vfat -F32 -n SYSTEM "${LOOP}p1" >/dev/null
sudo mkfs.ntfs -f -L Windows "${LOOP}p3" >/dev/null
sudo mkfs.ntfs -f -L Recovery "${LOOP}p4" >/dev/null
if [[ "$MODE" == "portable" ]]; then
    sudo mkfs.vfat -F32 -n GEARBOOT "${LOOP}p5" >/dev/null
    sudo mkfs.exfat -L GEARDATA "${LOOP}p6" >/dev/null
fi
M=$(mktemp -d)
sudo mount "${LOOP}p1" "$M"
sudo mkdir -p "$M/EFI/Microsoft/Boot"; echo "faux bootmgfw" | sudo tee "$M/EFI/Microsoft/Boot/bootmgfw.efi" >/dev/null
sudo umount "$M"
sudo mount -t ntfs-3g "${LOOP}p3" "$M"
sudo mkdir -p "$M/Windows/System32" "$M/Users/David/Pictures"
echo "faux Windows" | sudo tee "$M/Windows/System32/ntoskrnl.exe" >/dev/null
head -c 5000000 /dev/urandom | sudo tee "$M/Users/David/Pictures/photo-vacances.jpg" >/dev/null
SOMME_AVANT=$(sudo sha256sum "$M/Users/David/Pictures/photo-vacances.jpg" | cut -d' ' -f1)
sudo umount "$M"
if [[ "$MODE" == "portable" ]]; then
    sudo mount "${LOOP}p5" "$M"; sudo cp -r "$ISO/GEARBOOT/." "$M/"; sudo umount "$M"
    sudo mount -t exfat "${LOOP}p6" "$M"; sudo cp -r "$ISO/GEARDATA/." "$M/"; sudo umount "$M"
    note "Disque avant (portable) : EFI 100 Mo, réservée, Windows NTFS 50 Go, GEARBOOT 1 Go, GEARDATA 8 Go, espace libre ~68 Go, récupération à la fin"
    sudo lsblk -o NAME,SIZE,FSTYPE,LABEL "$LOOP" | sed 's/^/   /' >> "$RES"
fi
note "Disque avant : $(sudo sfdisk -l "$LOOP" | grep -E '^/dev' | wc -l) partitions (EFI, réservée, Windows NTFS 50 Go, récupération), espace libre ~77 Go"
sudo sfdisk -l "$LOOP" | sed 's/^/   /' >> "$RES"
WIN_TABLE_AVANT=$(sudo sfdisk -d "$LOOP" | grep -v '^device\|^label-id' )
WIN_PARTS_AVANT=$(sudo sfdisk -d "$LOOP" | grep '^/dev' | sed 's/^[^:]*://')
sudo losetup -d "$LOOP"
fi

# ---------- Sans clé USB : 2e disque « F: » avec l'installateur copié dessus ----------
DISQUE_F="/tmp/disque-f-${MODE}.raw"
if [[ "$MODE" == "sans-cle" ]]; then
    rm -f "$DISQUE_F"; truncate -s 128G "$DISQUE_F"
    # Comme fait dans Gestion des disques : volume F: supprimé, GEARBOOT FAT32 1 Go, GEARDATA exFAT 8 Go.
    # Une partition de fichiers reste sur le même disque (pire cas : E: sur le même disque que F:).
    sfdisk "$DISQUE_F" <<'P'
label: gpt
size=16MiB, type=E3C9E316-0B5C-4DB8-817D-F92DF00215AE, name="Microsoft reserved partition"
size=20GiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
size=1GiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
size=8GiB, type=EBD0A0A2-B9E5-4433-87C0-68B6B72699C7, name="Basic data partition"
P
    LF=$(sudo losetup -fP --show "$DISQUE_F")
    sudo mkfs.ntfs -f -L Fichiers "${LF}p2" >/dev/null
    sudo mkfs.vfat -F32 -n GEARBOOT "${LF}p3" >/dev/null
    sudo mkfs.exfat -L GEARDATA "${LF}p4" >/dev/null
    M=$(mktemp -d)
    sudo mount -t ntfs-3g "${LF}p2" "$M"
    sudo mkdir -p "$M/Blender"; head -c 3000000 /dev/urandom | sudo tee "$M/Blender/projet.blend" >/dev/null
    SOMME_F_AVANT=$(sudo sha256sum "$M/Blender/projet.blend" | cut -d' ' -f1); sudo umount "$M"
    sudo mount "${LF}p3" "$M"; sudo cp -r "$ISO/GEARBOOT/." "$M/"; sudo umount "$M"
    sudo mount -t exfat "${LF}p4" "$M"; sudo cp -r "$ISO/GEARDATA/." "$M/"; sudo umount "$M"
    note "Disque F: avant : réservée, Fichiers NTFS 20 Go, GEARBOOT FAT32 1 Go, GEARDATA exFAT 8 Go, espace libre ~99 Go"
    sudo lsblk -o NAME,SIZE,FSTYPE,LABEL "$LF" | sed 's/^/   /' >> "$RES"
    sudo losetup -d "$LF"
fi

# ---------- Outils machine virtuelle ----------
# Secure Boot ACTIVÉ avec les clés Microsoft, comme sur un vrai portable vendu avec Windows
CODE=/usr/share/OVMF/OVMF_CODE_4M.secboot.fd; VARS=/usr/share/OVMF/OVMF_VARS_4M.ms.fd; SB=1
if [[ ! -f "$CODE" || ! -f "$VARS" ]]; then
    CODE=/usr/share/OVMF/OVMF_CODE_4M.fd; VARS=/usr/share/OVMF/OVMF_VARS_4M.fd; SB=0
fi
cp "$VARS" "/tmp/vars-${MODE}.fd"
(( SB )) && note "Secure Boot : ACTIVÉ (clés Microsoft, comme un PC vendu avec Windows)" || note "Secure Boot : désactivé (micrologiciel sécurisé introuvable)"
demarrer() { # [avec-iso | depuis-f]
    local cd=() sec=() f=() bi=",bootindex=2" nr=()
    [[ "${1:-}" == "avec-iso" ]] && cd=(-drive "file=${ISO},media=cdrom,readonly=on,if=none,id=cd0" -device "ide-cd,drive=cd0,bootindex=1")
    if [[ "$MODE" == "portable" || "$MODE" == "auto" ]]; then
        bi=""; [[ "${1:-}" == "depuis-f" ]] && bi=",bootindex=1"
    fi
    # L'installation automatique redémarre le PC à la fin : la machine s'arrête à ce moment-là
    [[ "$MODE" == "auto" && "${1:-}" == "depuis-f" ]] && nr=(-no-reboot)
    if [[ "$MODE" == "sans-cle" ]]; then
        # Comme le menu de démarrage du PC : 1er démarrage sur F:, ensuite l'ordre gardé par le PC (NVRAM)
        bi=""; local fb=""; [[ "${1:-}" == "depuis-f" ]] && fb=",bootindex=1"
        f=(-drive "file=${DISQUE_F},format=raw,if=none,id=hd1" -device "virtio-blk-pci,drive=hd1${fb}")
    fi
    (( SB )) && sec=(-global driver=cfi.pflash01,property=secure,value=on)
    qemu-system-x86_64 -enable-kvm -cpu host -machine "q35,smm=$( ((SB)) && echo on || echo off)" "${sec[@]}" -smp 4 -m "$MEMOIRE" \
        -drive "if=pflash,format=raw,unit=0,readonly=on,file=${CODE}" -drive "if=pflash,format=raw,unit=1,file=/tmp/vars-${MODE}.fd" \
        -drive "file=${DISQUE},format=raw,if=none,id=hd0${FREIN}" -device "virtio-blk-pci,drive=hd0${bi}" \
        "${f[@]}" "${cd[@]}" "${nr[@]}" \
        -device virtio-vga,xres=1920,yres=1080 -device qemu-xhci -device usb-tablet \
        -nic user,model=virtio-net-pci -display none \
        -monitor "unix:${MON},server,nowait" -serial "file:${OUT}/console-$(date +%s).log" &
    QEMU_PID=$!
    sleep 3
}
hmp() { echo "$1" | socat - "UNIX-CONNECT:${MON}" >/dev/null 2>&1; }
snap() { hmp "screendump ${OUT}/$1.png -f png"; sleep 1; echo "capture: $1"; }
touche() { hmp "sendkey $1"; sleep 0.3; }
ecrire() { local t="$1" i c; for ((i = 0; i < ${#t}; i++)); do c="${t:i:1}"
    case "$c" in " ") touche spc ;; "-") touche minus ;; [A-Z]) touche "shift-${c,,}" ;; *) touche "$c" ;; esac; done; }
# Reconnaît l'écran affiché. Écrit le nom du premier type qui correspond.
ecran() { # <fichier> <type>...
    python3 -I -W ignore - "$@" <<'PY2'
import sys
from PIL import Image
f, types = sys.argv[1], sys.argv[2:]
try:
    grand = Image.open(f).convert("RGB")
    im = grand.resize((320, 180))
except Exception:
    sys.exit(1)
def violet_plein():  # pixels violets à pleine résolution (le texte est petit)
    m = Image.eval(grand.getchannel("R"), lambda v: 255 if v > 140 else 0)
    m2 = Image.eval(grand.getchannel("B"), lambda v: 255 if v > 200 else 0)
    m3 = Image.eval(grand.getchannel("G"), lambda v: 255 if v < 140 else 0)
    from PIL import ImageChops
    tout = ImageChops.multiply(ImageChops.multiply(m, m2), m3)
    return tout.histogram()[255]
px = [im.getpixel((x, y)) for y in range(180) for x in range(320)]; n = len(px)
def part(c): return sum(1 for p in px if c(p)) / n
tests = {
    # écran texte GearOS : fond noir, titre violet
    "choix": lambda: part(lambda p: sum(p) < 60) > 0.85 and violet_plein() >= 40,
    # écran bleu de gestion des clés Secure Boot (MokManager)
    "bleu": lambda: part(lambda p: p[2] > 120 and p[0] < 70 and p[1] < 70) > 0.3,
    # fond GearOS bleu nuit (écran de connexion ou bureau)
    "connexion": lambda: part(lambda p: 25 <= p[2] < 110 and p[2] > p[0] + 10 and p[2] > p[1] + 10) > 0.5,
}
for t in types:
    if t in tests and tests[t]():
        print(t); sys.exit(0)
sys.exit(1)
PY2
}
attendre() { # <max secondes> <nom capture> <type>... -> écrit « type secondes »
    local max="$1" nom="$2" t=0 r; shift 2
    while (( t < max )); do
        hmp "screendump /tmp/ecran-${MODE}.png -f png"; sleep 1
        if r=$(ecran "/tmp/ecran-${MODE}.png" "$@"); then cp "/tmp/ecran-${MODE}.png" "${OUT}/${nom}.png"; echo "$r $t"; return 0; fi
        sleep 4; t=$((t + 5))
        (( t % 60 == 0 )) && cp "/tmp/ecran-${MODE}.png" "${OUT}/${nom}-attente-$(printf %04d $t)s.png"
    done
    cp "/tmp/ecran-${MODE}.png" "${OUT}/${nom}-ECHEC.png"; return 1
}
arreter() { hmp "quit"; wait "$QEMU_PID" 2>/dev/null || true; }

# ---------- 2. Installation ----------
if [[ "$MODE" == "sans-cle" || "$MODE" == "portable" || "$MODE" == "auto" ]]; then demarrer depuis-f; else demarrer avec-iso; fi
sleep 8; snap "01-cle-usb-menu"
if [[ "$MODE" == "auto" ]]; then
    note "Installation automatique : aucune touche, le menu part seul après 5 s"
    for s2 in 30 60 90; do sleep 30; snap "02-auto-$(printf %03d $s2)s"; done
else
touche ret
if r=$(attendre 900 "02-ecran-choix" choix); then
    note "Écran « Où installer GearOS ? » affiché après ${r#* } s"
else
    note "ÉCHEC : écran de choix jamais affiché"; arreter; exit 1
fi
if [[ "$MODE" == "apercu" ]]; then
    # Clé telle que donnée aux gens : le 1er écran est « Choisis ta langue » -> 1) Français (Canada)
    note "1er écran : choix de la langue"
    ecrire "1"; touche ret; sleep 3; snap "03-langue-choisie"
fi
if [[ "$MODE" == "sans-cle" || "$MODE" == "portable" ]]; then
    snap "03-ecran-sans-cle"
    ecrire "1"; touche ret; sleep 3; snap "04-choix-fait"
elif [[ "$MODE" == "remplacer" ]]; then
    ecrire "2"; touche ret; sleep 3; snap "03-confirmation"
    ecrire "EFFACER"; touche ret; sleep 3; snap "04-choix-fait"
else
    ecrire "1"; touche ret; sleep 3; snap "04-choix-fait"
fi
touche ret   # « Appuie sur Entrée pour continuer »
fi
if [[ "$MODE" == "apercu" ]]; then
    # Clé USB telle que donnée aux gens : on regarde seulement l'installateur, sans installer
    for i in 1 2 3 4 5 6; do sleep 30; snap "05-installateur-$(printf %02d $((i * 30)))s"; done
    arreter; rm -f "$DISQUE"; note "Fin de l'aperçu"; exit 0
fi
DEBUT=$(date +%s)
# La version de test éteint le PC à la fin de l'installation (comme quand on retire la clé USB
# avant de redémarrer). Une capture par minute pour suivre la progression.
t=0
(( LENT )) && note "Disque lent comme un disque dur (100 Mo/s, 120 opérations/s) et 6 Go de mémoire"
while kill -0 "$QEMU_PID" 2>/dev/null && (( t < ATTENTE )); do
    sleep 30; t=$((t + 30))
    if (( LENT )); then (( t % 300 == 0 )) && snap "05-installation-$(printf %05d $t)s" >/dev/null
    else (( t % 60 == 0 )) && snap "05-installation-$(printf %04d $t)s" >/dev/null; fi
done
if kill -0 "$QEMU_PID" 2>/dev/null; then
    note "ÉCHEC : installation pas finie après $(( ATTENTE / 60 )) min"; snap "05-installation-ECHEC"; arreter; exit 1
fi
note "Installation terminée en $(( $(date +%s) - DEBUT )) s (machine virtuelle)"
# Clé USB retirée : le PC démarre sur son disque
demarrer
if r=$(attendre 900 "05-apres-installation" bleu connexion); then
    note "Premier démarrage du disque : écran affiché après ${r#* } s"
else
    note "ÉCHEC : rien au démarrage du disque (ni écran bleu de clé, ni GearOS)"; arreter; exit 1
fi
if [[ "${r%% *}" == "bleu" ]]; then
    note "Écran bleu « clé Secure Boot » affiché au premier redémarrage"
    # Si le compte à rebours « Press any key » est affiché, une touche ouvre le menu.
    # Avec le délai infini (mokutil --timeout -1), le menu s'affiche directement.
    # Menu : Continue boot / Enroll MOK -> Enroll MOK -> Continue -> Yes -> mot de passe gearos -> Reboot
    CONSOLE=$(ls -t "${OUT}"/console-*.log | head -n1)
    if tail -c 4000 "$CONSOLE" | grep -aq "Press any key"; then
        note "Compte à rebours de l'écran bleu affiché : une touche pour ouvrir le menu"
        touche ret; sleep 3
    else
        note "Menu de l'écran bleu affiché directement (attend la personne, sans délai)"
    fi
    snap "06-cle-menu"
    touche down; touche ret; sleep 3; snap "07-cle-enroll"
    touche down; touche ret; sleep 3; snap "08-cle-confirmer"
    touche down; touche ret; sleep 3; snap "09-cle-mot-de-passe"
    ecrire "gearos"; touche ret; sleep 3; snap "10-cle-redemarrer"
    touche ret
    if r=$(attendre 900 "11-ecran-connexion" connexion); then
        note "Premier démarrage : GearOS affiché ${r#* } s après l'écran bleu"
    else
        note "ÉCHEC : GearOS ne démarre pas après l'écran bleu"
    fi
else
    (( SB )) && note "ATTENTION : pas d'écran bleu de clé, mais GearOS a démarré quand même"
    note "Premier démarrage : GearOS affiché"
fi
sleep 90   # laisse le premier démarrage finir (menu de démarrage, clé de récupération)
snap "12-ecran-connexion-apres-90s"
# Redémarrage (Ctrl+Alt+Suppr à l'écran de connexion) : menu de démarrage et temps de démarrage
touche ctrl-alt-delete
T0=$(date +%s)
for i in $(seq 1 30); do hmp "screendump ${OUT}/13-redemarrage-$(printf %02d "$i").png -f png"; sleep 1; done
if r=$(attendre 600 "14-ecran-connexion-2e-demarrage" connexion); then
    note "Deuxième démarrage : GearOS affiché $(( $(date +%s) - T0 )) s après Ctrl+Alt+Suppr (machine virtuelle, extinction comprise)"
else
    note "ÉCHEC : le deuxième démarrage n'arrive pas à GearOS"
fi
sleep 150   # laisse le temps à la mesure (mémoire au repos) de se faire
snap "15-ecran-connexion-2e-demarrage-apres-150s"
touche ctrl-alt-f9; sleep 4; snap "16-mot-de-passe-oublie"
arreter

# Image suivie par le PC installé (mises à jour) et minuterie des mises à jour automatiques
verifier_mises_a_jour() {
    local loop="$1" b
    b=$(sudo blkid -o device -t TYPE=btrfs "${loop}"p* 2>/dev/null | head -n1)
    [[ -n "$b" ]] || return 0
    if sudo mount -o ro,subvol=root "$b" "$M" 2>/dev/null || sudo mount -o ro "$b" "$M"; then
        local o; o=$(sudo find "$M" -maxdepth 6 -path '*ostree/deploy/*/deploy/*.origin' 2>/dev/null | head -n1)
        if [[ -n "$o" ]]; then
            note "Image suivie pour les mises à jour : $(sudo grep -m1 '^container-image-reference=' "$o" | cut -d= -f2-)"
            sudo grep -q 'ghcr.io/gouverneurzqc/gearos' "$o" && note "OK : le PC suit l'image GearOS (ghcr.io/gouverneurzqc)" || note "ÉCHEC : le PC ne suit pas l'image GearOS"
            local d="${o%.origin}"
            sudo test -f "$d/usr/lib/systemd/system/uupd.timer" && note "OK : minuterie des mises à jour automatiques présente ($(sudo grep -h '^OnCalendar' "$d/usr/lib/systemd/system/uupd.timer"))"
            sudo grep -rqs 'uupd.timer' "$d/usr/lib/systemd/system-preset/" && note "OK : activée par défaut (preset)"
        else note "ATTENTION : fichier .origin introuvable"; fi
        sudo umount "$M"
    fi
}

# Installation automatique : compte, langue, clavier et fuseau venus du script PowerShell
verifier_auto() {
    local loop="$1" b o d
    b=$(sudo blkid -o device -t TYPE=btrfs "${loop}"p* 2>/dev/null | head -n1)
    [[ -n "$b" ]] || return 0
    if sudo mount -o ro,subvol=root "$b" "$M" 2>/dev/null || sudo mount -o ro "$b" "$M"; then
        o=$(sudo find "$M" -maxdepth 6 -path '*ostree/deploy/*/deploy/*.origin' 2>/dev/null | head -n1); d="${o%.origin}"
        if [[ -n "$o" ]]; then
            sudo grep -q '^joueur:' "$d/etc/passwd" && note "OK : compte « joueur » créé tout seul ($(sudo grep '^joueur:' "$d/etc/passwd" | cut -d: -f5))" || note "ÉCHEC : compte joueur absent"
            sudo grep -E '^wheel:' "$d/etc/group" | grep -qw joueur && note "OK : joueur est administrateur (wheel)" || note "ÉCHEC : joueur n'est pas administrateur"
            sudo grep '^joueur:' "$d/etc/shadow" | cut -d: -f2 | grep -qE '^\$(6|y)\$' && note "OK : mot de passe enregistré chiffré (pas en clair)" || note "ATTENTION : mot de passe pas chiffré"
            note "Langue : $(sudo cat "$d/etc/locale.conf" 2>/dev/null | tr '\n' ' ')"
            note "Clavier : $(sudo cat "$d/etc/vconsole.conf" 2>/dev/null | tr '\n' ' ') $(sudo grep -h XkbLayout "$d/etc/X11/xorg.conf.d/"*.conf 2>/dev/null | tr -s ' ' | tr '\n' ' ')"
            note "Fuseau : $(sudo readlink "$d/etc/localtime")"
        fi
        sudo umount "$M"
    fi
    # Journal du compteur de la copie (écrit dans /var de GearOS, peut-être un sous-volume à part)
    if sudo mount -o ro,subvolid=5 "$b" "$M" 2>/dev/null; then
        local j; j=$(sudo find "$M" -maxdepth 8 -name gearos-copie.txt 2>/dev/null | head -n1)
        if [[ -n "$j" ]]; then
            note "Journal de la copie (compteur affiché pendant l'installation) :"
            sudo grep -v '^t=' "$j" | sed 's/^/   /' >> "$RES"
            sudo grep '^t=' "$j" | awk 'NR % 8 == 1' | sed 's/^/   /' >> "$RES"
            sudo grep '^t=' "$j" | tail -n 1 | sed 's/^/   /' >> "$RES"
        else
            note "ATTENTION : pas de journal de la copie (compteur pas actif ?)"
        fi
        sudo umount "$M"
    fi
    local g; g=$(sudo blkid -o device -t LABEL=GEARBOOT "${loop}"p* | head -n1)
    if [[ -n "$g" ]] && sudo mount -o ro "$g" "$M"; then
        sudo test -f "$M/gearos-auto.txt" && note "ÉCHEC : gearos-auto.txt (mot de passe) encore sur GEARBOOT" || note "OK : gearos-auto.txt effacé de GEARBOOT après lecture"
        sudo umount "$M"
    fi
}

# ---------- 4. Vérification du disque ----------
if [[ "$MODE" == "portable" || "$MODE" == "auto" ]]; then
    LOOP=$(sudo losetup -fP --show "$DISQUE")
    note "Disque après :"
    sudo sfdisk -l "$LOOP" | sed 's/^/   /' >> "$RES"
    sudo lsblk -o NAME,SIZE,FSTYPE,LABEL "$LOOP" | sed 's/^/   /' >> "$RES"
    APRES=$(sudo sfdisk -d "$LOOP" | grep '^/dev' | sed 's/^[^:]*://')
    MANQUE=0
    # Le nom GPT de la partition EFI (« EFI system partition » → « EFI System Partition ») peut changer de
    # majuscules : Windows ne s'en sert pas. On compare sans tenir compte de la casse du nom.
    APRES_CMP=$(sed 's/start= */start=/; s/name="[^"]*"/\L&/' <<<"$APRES")
    while IFS= read -r l; do lc=$(sed 's/start= */start=/; s/name="[^"]*"/\L&/' <<<"$l"); grep -qxF "$lc" <<<"$APRES_CMP" || { MANQUE=1; note "   changée ou disparue : $l"
        debut=$(grep -o 'start= *[0-9]*' <<<"$l" | tr -d ' '); note "   maintenant          : $(grep -F "$debut," <<<"$(sed 's/start= */start=/' <<<"$APRES")" || echo absente)"; }; done <<<"$WIN_PARTS_AVANT"
    (( MANQUE == 0 )) && note "OK : les 6 partitions d'avant (Windows, EFI, récupération, GEARBOOT, GEARDATA) sont identiques" \
        || note "ÉCHEC : une partition d'avant a changé"
    NTFS=$(sudo blkid -o device -t LABEL=Windows "${LOOP}"p* 2>/dev/null | head -n1)
    if [[ -n "$NTFS" ]] && sudo mount -t ntfs-3g -o ro "$NTFS" "$M"; then
        [[ "$(sudo sha256sum "$M/Users/David/Pictures/photo-vacances.jpg" 2>/dev/null | cut -d' ' -f1)" == "$SOMME_AVANT" ]] \
            && note "OK : Windows et la photo de test sont intacts" || note "ÉCHEC : la photo de test a changé"
        sudo umount "$M"
    else note "ÉCHEC : partition Windows introuvable"; fi
    if sudo mount -o ro "${LOOP}p1" "$M"; then
        note "Partition EFI de Windows (100 Mo) : $(sudo ls "$M/EFI" | tr '\n' ' '); bootmgfw.efi : $(sudo test -f "$M/EFI/Microsoft/Boot/bootmgfw.efi" && echo présent || echo ABSENT); libre : $(sudo df -h --output=avail "$M" | tail -n1 | tr -d ' ')"
        sudo umount "$M"
    fi
    sudo blkid -o device -t TYPE=btrfs "${LOOP}"p* >/dev/null && note "OK : GearOS installé à côté de Windows" || note "ÉCHEC : GearOS absent"
    verifier_mises_a_jour "$LOOP"
    [[ "$MODE" == "auto" ]] && verifier_auto "$LOOP"
    for p in "${LOOP}"p*; do
        if [[ "$(sudo blkid -o value -s TYPE "$p")" == "ext4" ]] && sudo mount -o ro "$p" "$M"; then
            if sudo test -f "$M/grub2/custom.cfg"; then note "Menu de démarrage de GearOS (custom.cfg) :"; sudo cat "$M/grub2/custom.cfg" | sed 's/^/   /' >> "$RES"
                sudo grep -q 'menuentry "Windows"' "$M/grub2/custom.cfg" && note "OK : « Windows » est dans le menu de démarrage de GearOS" || note "ATTENTION : pas d'entrée Windows dans le menu"
            fi
            sudo umount "$M"
        fi
    done
elif [[ "$MODE" == "sans-cle" ]]; then
    LOOP=$(sudo losetup -fP --show "$DISQUE")
    WIN_TABLE_APRES=$(sudo sfdisk -d "$LOOP" | grep -v '^device\|^label-id')
    [[ "$WIN_TABLE_APRES" == "$WIN_TABLE_AVANT" ]] && note "OK : disque de Windows : partitions identiques (rien ajouté, rien effacé)" \
        || { note "ÉCHEC : les partitions du disque de Windows ont changé"; sudo sfdisk -l "$LOOP" | sed 's/^/   /' >> "$RES"; }
    NTFS=$(sudo blkid -o device -t LABEL=Windows "${LOOP}"p* 2>/dev/null | head -n1)
    if [[ -n "$NTFS" ]] && sudo mount -t ntfs-3g -o ro "$NTFS" "$M"; then
        [[ "$(sudo sha256sum "$M/Users/David/Pictures/photo-vacances.jpg" 2>/dev/null | cut -d' ' -f1)" == "$SOMME_AVANT" ]] \
            && note "OK : Windows et la photo de test sont intacts" || note "ÉCHEC : la photo de test a changé"
        sudo umount "$M"
    else note "ÉCHEC : partition Windows introuvable"; fi
    if sudo mount -o ro "${LOOP}p1" "$M"; then
        note "Partition EFI de Windows : $(sudo ls "$M/EFI" | tr '\n' ' ')(GearOS ne doit pas y être)"; sudo umount "$M"
    fi
    sudo losetup -d "$LOOP"
    DISQUE="$DISQUE_F"   # la suite regarde le disque où GearOS est allé
    LOOP=$(sudo losetup -fP --show "$DISQUE")
    note "Disque F: après :"
    sudo sfdisk -l "$LOOP" | sed 's/^/   /' >> "$RES"
    sudo lsblk -o NAME,SIZE,FSTYPE,LABEL "$LOOP" | sed 's/^/   /' >> "$RES"
    P=$(sudo blkid -o device -t LABEL=Fichiers "${LOOP}"p* 2>/dev/null | head -n1)
    if [[ -n "$P" ]] && sudo mount -t ntfs-3g -o ro "$P" "$M"; then
        [[ "$(sudo sha256sum "$M/Blender/projet.blend" 2>/dev/null | cut -d' ' -f1)" == "$SOMME_F_AVANT" ]] \
            && note "OK : la partition de fichiers du disque F: est intacte" || note "ÉCHEC : le fichier de test du disque F: a changé"
        sudo umount "$M"
    else note "ÉCHEC : partition de fichiers du disque F: introuvable"; fi
    sudo blkid -t LABEL=GEARBOOT "${LOOP}"p* >/dev/null && sudo blkid -t LABEL=GEARDATA "${LOOP}"p* >/dev/null \
        && note "OK : GEARBOOT et GEARDATA sont encore là (à effacer quand on veut)" || note "ÉCHEC : GEARBOOT ou GEARDATA a disparu"
    for p in "${LOOP}"p*; do
        if [[ "$(sudo blkid -p -o value -s PART_ENTRY_TYPE "$p")" == "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" ]] && sudo mount -o ro "$p" "$M"; then
            note "Nouvelle partition EFI de GearOS sur F: ($p) : $(sudo ls "$M/EFI" | tr '\n' ' ')"; sudo umount "$M"
        fi
    done
    sudo blkid -o device -t TYPE=btrfs "${LOOP}"p* >/dev/null && note "OK : GearOS installé sur le disque F:" || note "ÉCHEC : GearOS absent du disque F:"
    verifier_mises_a_jour "$LOOP"
else
LOOP=$(sudo losetup -fP --show "$DISQUE")
note "Disque après :"
sudo sfdisk -l "$LOOP" | sed 's/^/   /' >> "$RES"
sudo lsblk -o NAME,SIZE,FSTYPE,LABEL "$LOOP" | sed 's/^/   /' >> "$RES"
NTFS=$(sudo blkid -o device -t TYPE=ntfs "${LOOP}"p* 2>/dev/null | head -n1)
if [[ "$MODE" == "cote" ]]; then
    if [[ -n "$NTFS" ]] && sudo mount -t ntfs-3g -o ro "$NTFS" "$M"; then
        SOMME_APRES=$(sudo sha256sum "$M/Users/David/Pictures/photo-vacances.jpg" 2>/dev/null | cut -d' ' -f1)
        [[ "$SOMME_APRES" == "$SOMME_AVANT" ]] && note "OK : Windows et la photo de test sont intacts" || note "ÉCHEC : la photo de test a changé"
        sudo umount "$M"
    else
        note "ÉCHEC : partition Windows introuvable"
    fi
    for p in "${LOOP}"p*; do
        if [[ "$(sudo blkid -o value -s TYPE "$p")" == "vfat" ]] && sudo mount -o ro "$p" "$M"; then
            note "Partition EFI $p : $(sudo ls "$M/EFI" | tr '\n' ' ')"
            sudo umount "$M"
        fi
    done
else
    [[ -z "$NTFS" ]] && note "OK : Windows effacé, tout le disque est à GearOS" || note "ÉCHEC : Windows est encore là"
fi
fi
for p in "${LOOP}"p*; do
    if [[ "$(sudo blkid -o value -s LABEL "$p")" == "boot" ]] || sudo blkid "$p" | grep -q 'LABEL="boot"'; then
        if sudo mount -o ro "$p" "$M"; then
            note "Menu de démarrage (custom.cfg) :"; sudo cat "$M/grub2/custom.cfg" 2>/dev/null | sed 's/^/   /' >> "$RES"
            sudo umount "$M"
        fi
    fi
done
# Taille de GearOS installé et mesures prises dans GearOS (mémoire, démarrage)
BT=$(sudo blkid -o device -t TYPE=btrfs "${LOOP}"p* 2>/dev/null | head -n1)
if [[ -n "$BT" ]] && sudo mount -o ro,subvolid=5 "$BT" "$M"; then
    note "Espace utilisé par GearOS installé (avec toutes les applis) : $(sudo df -h --output=used "$M" | tail -n1 | tr -d ' ')"
    MES=$(sudo find "$M" -path '*/log/gearos-mesures.txt' 2>/dev/null | head -n1)
    if [[ -n "$MES" ]]; then note "Mesures prises dans GearOS :"; sudo cat "$MES" | sed 's/^/   /' >> "$RES"
    else note "Mesures dans GearOS : fichier introuvable"; fi
    sudo umount "$M"
fi
sudo losetup -d "$LOOP"
rm -f "$DISQUE" "/tmp/disque-${MODE}.raw" "$DISQUE_F"
note "Fin du test ${MODE}"
