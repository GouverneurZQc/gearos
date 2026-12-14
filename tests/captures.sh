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
            ";") touche semicolon ;;
            ",") touche comma ;;
            "=") touche equal ;;
            "/") touche slash ;;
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
touche esc; sleep 2
# Lanceur par recherche (Alt+Espace) : lance <texte> <attente> <capture>
lance() { touche alt-spc; sleep 3; ecrire "$1"; sleep 4; touche ret; sleep "$2"; snap "$3"; }
# Poste de travail
lance "poste" 12 "12-poste-de-travail"
touche ctrl-q; sleep 3
# Configuration (réglages et périphériques)
lance "configuration" 12 "13-configuration"
touche ctrl-q; sleep 3
# Terminal : sécurité, temps de démarrage, applis installées
touche ctrl-alt-t; sleep 8; snap "14-terminal"
ecrire "fastfetch"; touche ret; sleep 5; snap "15-fastfetch"
ecrire "clear; getenforce; systemctl is-active firewalld; systemd-analyze; /usr/libexec/os-jeu-edition --voir; jq -c .default /etc/containers/policy.json; flatpak list --app --columns=name"; touche ret; sleep 8
snap "16-securite-demarrage"
ecrire "exit"; touche ret; sleep 3
# À propos de ce système
lance "kinfocenter" 12 "17-a-propos"
touche ctrl-q; sleep 3
# Aide GearOS : la fenêtre de question, puis la réponse dans le navigateur
lance "aide" 6 "18-aide-question"
ecrire "comment installer un jeu epic games"; sleep 1; snap "18-aide-question-ecrite"
touche ret; sleep 30; snap "19-aide-reponse"
touche ctrl-w; sleep 3
# Assistants IA
lance "assistants" 30 "20-assistants-ia"
touche ctrl-w; sleep 2; touche ctrl-w; sleep 2; touche ctrl-w; sleep 3
# Mon PC : matériel, changements de pièces, indice de performance (test lancé pour vrai)
lance "mon pc" 10 "25-mon-pc"
touche ctrl-tab; sleep 2; snap "25-mon-pc-changements"
touche ctrl-tab; sleep 2; snap "25-mon-pc-performance"
touche alt-f4; sleep 3
lance "/usr/libexec/os-jeu-monpc --lancer-test" 45 "25-mon-pc-test-en-cours"
sleep 120; snap "25-mon-pc-resultat"
touche alt-f4; sleep 3
# Mode partie : activé puis désactivé (avis à l'écran)
lance "mode partie" 3 "26-mode-partie-active"
lance "mode partie" 3 "26-mode-partie-desactive"
# Revenir en arrière (aucune version précédente sur une installation neuve)
lance "revenir" 6 "21-revenir-en-arriere"
touche ret; sleep 3
# Écran « mot de passe oublié » (Ctrl+Alt+F9), avec une mauvaise clé
touche ctrl-alt-f9; sleep 4; snap "22-mot-de-passe-oublie"
ecrire "abcd-efgh"; touche ret; sleep 3; snap "22-mot-de-passe-oublie-mauvaise-cle"
touche ctrl-alt-f1; sleep 5; snap "22-retour-f1"
touche ctrl-alt-f2; sleep 5; snap "22-retour-f2"
# Le bureau plus tard (applis installées en arrière-plan)
for n in 1 2 3 4; do sleep 60; snap "23-bureau-plus-tard-${n}"; done
touche meta_l; sleep 4; snap "24-menu-plus-tard"
touche esc; sleep 2

hmp "quit"
wait "$QEMU_PID" || true
ls -la "$OUT"
