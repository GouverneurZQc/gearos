#!/usr/bin/bash
# Démarre l'image disque de GearOS dans une machine virtuelle (QEMU) et prend de vraies captures d'écran.
# Utilisé par .github/workflows/captures.yml. Usage : tests/captures.sh <disque.qcow2> <dossier-captures>
set -uo pipefail

DISQUE="$1"
OUT="$2"
MON=/tmp/qemu-mon.sock
FORMAT=qcow2
if [[ "${DISQUE}" == *.raw ]]; then FORMAT=raw; fi
mkdir -p "$OUT"

# Micrologiciel UEFI (comme un vrai PC); sinon BIOS
FW=()
for code in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd; do
    if [[ -f "$code" ]]; then
        vars="${code/CODE/VARS}"
        cp "$vars" /tmp/vars.fd
        FW=(-drive "if=pflash,format=raw,readonly=on,file=${code}" -drive "if=pflash,format=raw,file=/tmp/vars.fd")
        break
    fi
done

qemu-system-x86_64 \
    -enable-kvm -cpu host -machine q35 -smp 4 -m 8G \
    "${FW[@]}" \
    -drive "file=${DISQUE},if=virtio,format=${FORMAT}" \
    -device virtio-vga,xres=1920,yres=1080 \
    -device qemu-xhci -device usb-tablet \
    -nic user,model=virtio-net-pci \
    -display none \
    -monitor "unix:${MON},server,nowait" \
    -serial "file:${OUT}/console-serie.log" &
QEMU_PID=$!

hmp() { echo "$1" | socat - "UNIX-CONNECT:${MON}" >/dev/null 2>&1; }
snap() { hmp "screendump ${OUT}/$1.png -f png"; sleep 1; echo "capture: $1"; }
touche() { hmp "sendkey $1"; sleep 0.25; }
ecrire() {
    local t="$1" c i
    for ((i = 0; i < ${#t}; i++)); do
        c="${t:i:1}"
        case "$c" in
            " ") touche spc ;;
            "-") touche minus ;;
            ".") touche dot ;;
            *) touche "$c" ;;
        esac
    done
}

sleep 3
# Démarrage jusqu'à l'écran de connexion : une capture aux 10 s pendant 3 minutes
t=0
while (( t < 180 )); do snap "$(printf 'demarrage-%03ds' "$t")"; sleep 9; t=$((t + 10)); done
# Connexion du compte de test : on réveille l'écran, puis on tape le mot de passe
touche shift; sleep 3; snap "05-ecran-connexion"
ecrire "gearos"; touche ret
# Ouverture de la session et installation des applis en arrière-plan : une capture aux 20 s
t=0
while (( t < 140 )); do snap "$(printf 'session-%03ds' "$t")"; sleep 19; t=$((t + 20)); done

# Bureau
snap "10-bureau"
# Menu des applis
touche meta_l; sleep 4; snap "11-menu"
ecrire "heroic"; sleep 3; snap "12-menu-recherche-heroic"
touche esc; sleep 1; touche esc; sleep 2
# Terminal avec fastfetch (logo et nom de l'OS)
touche ctrl-alt-t; sleep 8; snap "13-terminal"
ecrire "fastfetch"; touche ret; sleep 5; snap "14-fastfetch"
ecrire "exit"; touche ret; sleep 3
# À propos de ce système
touche alt-spc; sleep 3; ecrire "kinfocenter"; sleep 3; touche ret; sleep 12; snap "15-a-propos"
touche ctrl-q; sleep 3
# Appli Assistants IA
touche alt-spc; sleep 3; ecrire "assistants"; sleep 4; snap "16-recherche-assistants-ia"
touche ret; sleep 30; snap "17-assistants-ia"
sleep 30; snap "18-assistants-ia-plus-tard"
touche ctrl-w; sleep 2; touche ctrl-w; sleep 2; touche ctrl-w; sleep 3
# Le bureau un peu plus tard (applis installées en arrière-plan)
for n in 1 2 3; do sleep 40; snap "19-bureau-plus-tard-${n}"; done

hmp "quit"
wait "$QEMU_PID" || true
ls -la "$OUT"
