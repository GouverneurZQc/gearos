# Premiers écrans de la clé USB GearOS (partie %pre de l'installateur) :
#   1. Langue / Language : choisie AVANT tout le reste, appliquée à l'installateur et au système installé
#   2. Où installer GearOS ? (à côté de Windows / remplacer / écran avancé)
# Écrit /tmp/gearos-disque.ks, lu par l'installateur. Rien n'est effacé ici : l'installateur
# applique ces choix seulement quand on clique « Commencer l'installation ».
# Option de démarrage gearos.langue=fr_CA (ou en_US, etc.) : saute l'écran de langue.
export TERM=linux
KS=/tmp/gearos-disque.ks
MIN_GO=40
echo "# Choix faits aux écrans GearOS" > "$KS"

VT_AVANT=$(fgconsole 2>/dev/null || echo 1)
retour() { printf '\e]R'; clear; chvt "$VT_AVANT"; }
exec </dev/tty8 >/dev/tty8 2>&1
chvt 8
# Couleurs GearOS sur l'écran texte : violet et bleu néon à la place du magenta et du cyan
printf '\e]P55a1fd1\e]PDaf5fff\e]P6008fb3\e]PE33ddff'
V=$'\e[1;35m'; C=$'\e[1;36m'; R=$'\e[1;31m'; G=$'\e[1m'; N=$'\e[0m'

L=fr   # langue des écrans texte : fr ou en
t() { if [[ "$L" == fr ]]; then printf '%s' "$1"; else printf '%s' "$2"; fi; }
titre() { clear; printf '\n  %sGearOS%s - %s\n\n' "$V" "$N" "$(t "installation" "setup")"; }
go() { echo $(( $1 / 1000000000 )); }
pause() { printf '\n  %s ' "$(t "Appuie sur Entrée pour continuer..." "Press Enter to continue...")"; read -r _; }

# ---------- 1. Langue ----------
langue_ks() { # <locale> <clavier console> <clavier graphique>
    {
        echo "lang $1.UTF-8"
        echo "keyboard --vckeymap=$2 --xlayouts='$3'"
    } >> "$KS"
}
choisir_langue() {
    case "$1" in
        fr_CA) langue_ks fr_CA us "us','ca" ; L=fr ;;
        fr_FR) langue_ks fr_FR fr fr ; L=fr ;;
        en_CA) langue_ks en_CA us us ; L=en ;;
        en_US) langue_ks en_US us us ; L=en ;;
        en_GB) langue_ks en_GB gb gb ; L=en ;;
        es_ES) langue_ks es_ES es es ; L=en ;;
        es_MX) langue_ks es_MX latam latam ; L=en ;;
        pt_BR) langue_ks pt_BR br-abnt2 br ; L=en ;;
        de_DE) langue_ks de_DE de de ; L=en ;;
        it_IT) langue_ks it_IT it it ; L=en ;;
        *) return 1 ;;
    esac
}

# ---------- Installation automatique (préparée depuis Windows par installer-gearos.ps1) ----------
# Le script PowerShell laisse ses réponses dans GEARBOOT/gearos-auto.txt (langue, clavier, fuseau,
# compte). Lu seulement quand l'installateur a démarré depuis GEARDATA (installation sans clé USB).
# Le fichier est effacé aussitôt lu : le mot de passe ne reste pas sur le disque.
AUTO=0
declare -A A=()
if grep -qw 'root=live:LABEL=GEARDATA' /proc/cmdline; then
    SRC0=$(findmnt -no SOURCE /run/initramfs/live 2>/dev/null || true)
    PK0=""; [[ -n "$SRC0" ]] && PK0=$(lsblk -no PKNAME "$SRC0" 2>/dev/null | head -n1)
    GB=""; [[ -n "$PK0" ]] && GB=$(lsblk -lnpo NAME,LABEL "/dev/$PK0" 2>/dev/null | awk '$2 == "GEARBOOT" { print $1; exit }')
    if [[ -n "$GB" ]] && mkdir -p /run/gearos-boot && mount -t vfat "$GB" /run/gearos-boot 2>/dev/null; then
        if [[ -f /run/gearos-boot/gearos-auto.txt ]]; then
            while IFS='=' read -r k v; do
                k=${k//[$'\r\t ']/}; v=${v%$'\r'}
                [[ "$k" =~ ^[A-Z_]+$ ]] && A[$k]="$v"
            done < /run/gearos-boot/gearos-auto.txt
            rm -f /run/gearos-boot/gearos-auto.txt
            sync
            [[ "${A[UTILISATEUR]:-}" =~ ^[a-z_][a-z0-9_-]{0,30}$ && -n "${A[MOTDEPASSE]:-}" ]] && AUTO=1
        fi
        umount /run/gearos-boot 2>/dev/null || true
    fi
fi

CMD_LANGUE=$(tr ' ' '\n' < /proc/cmdline | sed -n 's/^gearos\.langue=//p' | tail -n1)
(( AUTO )) && [[ -n "${A[LANGUE]:-}" ]] && CMD_LANGUE="${A[LANGUE]}"
if ! { [[ -n "$CMD_LANGUE" ]] && choisir_langue "$CMD_LANGUE"; }; then
    while true; do
        clear
        printf '\n  %sGearOS%s\n\n' "$V" "$N"
        echo "  Choisis ta langue / Choose your language :"; echo
        printf '   %s1)%s Français (Canada)\n' "$G" "$N"
        printf '   %s2)%s Français (France)\n' "$G" "$N"
        printf '   %s3)%s English (Canada)\n' "$G" "$N"
        printf '   %s4)%s English (United States)\n' "$G" "$N"
        printf '   %s5)%s English (United Kingdom)\n' "$G" "$N"
        printf '   %s6)%s Español (España)\n' "$G" "$N"
        printf '   %s7)%s Español (México / Latinoamérica)\n' "$G" "$N"
        printf '   %s8)%s Português (Brasil)\n' "$G" "$N"
        printf '   %s9)%s Deutsch\n' "$G" "$N"
        printf '  %s10)%s Italiano\n' "$G" "$N"
        printf '  %s11)%s Autre langue / Other language (liste complète / full list)\n' "$G" "$N"
        printf '\n  1-11 : '; read -r n
        case "$n" in
            1) choisir_langue fr_CA ;; 2) choisir_langue fr_FR ;; 3) choisir_langue en_CA ;;
            4) choisir_langue en_US ;; 5) choisir_langue en_GB ;; 6) choisir_langue es_ES ;;
            7) choisir_langue es_MX ;; 8) choisir_langue pt_BR ;; 9) choisir_langue de_DE ;;
            10) choisir_langue it_IT ;;
            11) L=en ;;   # rien d'écrit : l'installateur montre sa liste complète des langues
            *) continue ;;
        esac
        break
    done
fi
# Clavier de Windows (installation automatique), ex. « ca » ou « ca (multix) »
if (( AUTO )) && [[ "${A[CLAVIER]:-}" =~ ^[a-z]{2,8}(\ \([a-z0-9_-]+\))?$ ]]; then
    sed -i '/^keyboard /d' "$KS"
    echo "keyboard --xlayouts='${A[CLAVIER]}'" >> "$KS"
fi

# ---------- 2. Disque ----------
# Clé USB d'installation : on ne la propose jamais
SRC=$(findmnt -no SOURCE /run/initramfs/live 2>/dev/null || findmnt -no SOURCE /run/install/repo 2>/dev/null || true)
CLE_USB=""
[[ -n "$SRC" ]] && CLE_USB=$(lsblk -no PKNAME "$SRC" 2>/dev/null | head -n1)

# Disques internes d'au moins 30 Go (pas de clé USB, de CD ou de disque en lecture seule)
mapfile -t DISQUES < <(lsblk -dn -b -o NAME,SIZE,TYPE,TRAN,RO -e 1,7,11,251,252 2>/dev/null \
    | awk -v cle="$CLE_USB" '$3 == "disk" && $5 == 0 && $4 != "usb" && $1 != cle && $2 >= 30000000000 { print $1 }')

info_disque() { # nom -> « Modèle 512 Go »
    local m; m=$(lsblk -dn -o MODEL "/dev/$1" 2>/dev/null | sed 's/ *$//')
    printf '%s %s %s' "${m:-$(t Disque Disk)}" "$(go "$(lsblk -dn -b -o SIZE "/dev/$1")")" "$(t Go GB)"
}
a_windows() { lsblk -n -o FSTYPE "/dev/$1" 2>/dev/null | grep -qiE '^(ntfs|bitlocker)$'; }
a_bitlocker() { lsblk -n -o FSTYPE "/dev/$1" 2>/dev/null | grep -qi '^bitlocker$'; }
espace_libre() { # plus grand espace libre du disque, en octets
    local t; t=$(sfdisk --list-free --bytes "/dev/$1" 2>/dev/null | awk '$4 ~ /^[0-9]+$/ && $4 > m { m = $4 } END { print m + 0 }')
    if ! sfdisk -d "/dev/$1" >/dev/null 2>&1; then t=$(lsblk -dn -b -o SIZE "/dev/$1"); fi  # disque neuf, vide
    echo "${t:-0}"
}
WINTXT="${C}($(t "Windows détecté" "Windows found"))${N}"

# ---------- Installation sans clé USB ----------
# L'installateur a été copié sur un disque de l'ordinateur (partitions GEARBOOT et GEARDATA,
# voir disk_config/sans-cle). GearOS va SEULEMENT dans l'espace libre de CE disque :
# les autres disques (Windows, fichiers) ne sont jamais proposés, et rien n'est effacé.
# Reconnu à l'étiquette GEARDATA de la partition d'où l'installateur a démarré.
SRC_ETIQ=""
[[ -n "$SRC" ]] && SRC_ETIQ=$(lsblk -no LABEL "$SRC" 2>/dev/null | head -n1)
if [[ -n "$CLE_USB" && "${SRC_ETIQ^^}" == "GEARDATA" ]]; then
    DISQUE="$CLE_USB"
    while true; do
        LIBRE=$(espace_libre "$DISQUE")
        (( AUTO && LIBRE >= MIN_GO * 1000000000 )) && break   # préparé depuis Windows : pas de question
        titre
        printf '  %s : %s%s%s\n' "$(t Disque Disk)" "$G" "$(info_disque "$DISQUE")" "$N"
        printf '  %s : %s %s\n\n' "$(t "Espace libre" "Free space")" "$(go "$LIBRE")" "$(t Go GB)"
        t "  GearOS a démarré depuis ce disque, sans clé USB." "  GearOS started from this disk, without a USB stick."; echo
        printf '  %s%s%s\n' "$G" "$(t "Il s'installe SEULEMENT dans l'espace libre de ce disque." "It installs ONLY in the free space of this disk.")" "$N"
        if a_windows "$DISQUE"; then
            printf '  %s\n' "$WINTXT"
            t "  Windows est sur ce disque : il reste intact, avec tes fichiers." "  Windows is on this disk: it stays intact, with your files."; echo
            t "  Au démarrage du PC, un menu te laissera choisir GearOS ou Windows." "  When the PC starts, a menu will let you pick GearOS or Windows."; echo
            t "  Tes autres disques ne sont ni proposés ni touchés." "  Your other disks are neither offered nor touched."; echo; echo
        else
            t "  Tes autres disques (Windows, tes fichiers) ne sont ni proposés ni touchés." "  Your other disks (Windows, your files) are neither offered nor touched."; echo; echo
        fi
        if (( LIBRE < MIN_GO * 1000000000 )); then
            printf '  %s%s%s : %s %s, %s %d.\n\n' "$R" "$(t "Pas assez d'espace libre" "Not enough free space")" "$N" "$(go "$LIBRE")" \
                "$(t "Go libres" "GB free")" "$(t "il en faut au moins" "at least needed:")" "$MIN_GO"
            t "  Dans Windows (Gestion des disques), laisse au moins 60 Go « Non alloué » sur ce disque." \
              "  In Windows (Disk Management), leave at least 60 GB « Unallocated » on this disk."; echo
            printf '\n  %s ' "$(t "Écris R pour redémarrer, ou Entrée pour vérifier de nouveau :" "Type R to restart, or Enter to check again:")"; read -r r
            if [[ "${r,,}" == "r" ]]; then reboot; sleep 30; fi
            continue
        fi
        printf '   %s1)%s %s\n' "$G" "$N" "$(t "Installer GearOS dans l'espace libre de ce disque" "Install GearOS in the free space of this disk")"
        printf '   %s2)%s %s\n' "$G" "$N" "$(t "Annuler et redémarrer" "Cancel and restart")"
        printf '\n  %s (1, 2) : ' "$(t "Ton choix" "Your choice")"; read -r CHOIX
        case "$CHOIX" in
            1) break ;;
            2) reboot; sleep 30 ;;
        esac
    done
    # L'installateur protège TOUT le disque d'où il a démarré (pensé pour une clé USB), ce qui
    # empêcherait d'utiliser son espace libre. On lui présente plutôt GEARDATA comme une « source
    # d'installation » : seule cette partition est alors protégée, le reste du disque reste utilisable.
    if findmnt /run/initramfs/live >/dev/null 2>&1; then
        mkdir -p /run/install/repo
        if mount --bind /run/initramfs/live /run/install/repo; then
            umount -l /run/initramfs/live || true
        fi
    fi
    {
        echo "ignoredisk --only-use=${DISQUE}"
        echo "autopart --type=btrfs --noswap"
    } >> "$KS"
    if (( AUTO )); then
        F="${A[FUSEAU]:-America/Toronto}"
        [[ "$F" =~ ^[A-Za-z0-9_+/-]+$ && -f "/usr/share/zoneinfo/$F" ]] || F=America/Toronto
        NOM="${A[NOM]:-${A[UTILISATEUR]}}"; NOM=${NOM//[\"\'\\:]/}
        PW="${A[MOTDEPASSE]}"
        H=$(printf '%s' "$PW" | openssl passwd -6 -stdin 2>/dev/null || true)
        if [[ "$H" != '$6$'* ]]; then
            H=$(GEAROS_PW="$PW" python3 -I -c 'import ctypes,os
c=ctypes.CDLL("libcrypt.so.2"); c.crypt.restype=ctypes.c_char_p; c.crypt_gensalt.restype=ctypes.c_char_p
print(c.crypt(os.environ["GEAROS_PW"].encode(), c.crypt_gensalt(b"$y$", 0, None, 0)).decode())' 2>/dev/null || true)
        fi
        if [[ "$H" == '$6$'* || "$H" == '$y$'* ]]; then OPT="--iscrypted --password='$H'"
        else PW=${PW//\'/}; OPT="--plaintext --password='$PW'"; fi
        {
            echo "# Réponses de installer-gearos.ps1 (Windows)"
            echo "timezone $F"      # horloge du PC à l'heure locale, comme Windows
            echo "rootpw --lock"
            echo "user --name=${A[UTILISATEUR]} --gecos=\"$NOM\" --groups=wheel $OPT"
            echo "reboot"
        } >> "$KS"
        unset PW H OPT
        titre
        printf '  %s%s%s\n\n' "$G" "$(t "Installation automatique de GearOS : ne touche à rien." "Automatic GearOS setup: don't touch anything.")" "$N"
        t "  GearOS s'installe dans l'espace libre de ce disque. Windows reste intact." "  GearOS installs in this disk's free space. Windows stays intact."; echo
        t "  Le PC redémarre tout seul à la fin." "  The PC restarts by itself at the end."; echo
        sleep 5
        retour
        exit 0
    fi
    titre
    printf '  %s%s%s %s\n' "$G" "$(t "OK : GearOS s'installera dans l'espace libre de ce disque." "OK: GearOS will go in the free space of this disk.")" "$N" \
        "$(t "Ce qui est déjà sur le disque reste là." "What is already on the disk stays.")"
    echo
    t "  Rien n'est encore écrit sur le disque. L'installateur va maintenant te demander" "  Nothing is written to the disk yet. The installer will now ask for"; echo
    t "  ton fuseau horaire et ton nom d'utilisateur. Le disque est modifié seulement" "  your time zone and user name. The disk is changed only"; echo
    t "  quand tu cliques « Commencer l'installation »." "  when you click « Begin Installation »."; echo
    pause
    retour
    exit 0
fi

if (( ${#DISQUES[@]} == 0 )); then
    titre
    t "  Aucun disque interne trouvé automatiquement." "  No internal disk was found automatically."; echo
    t "  L'installateur va te montrer l'écran avancé pour choisir le disque toi-même." \
      "  The installer will show its advanced screen so you can pick the disk yourself."; echo
    pause; retour; exit 0
fi

DISQUE="${DISQUES[0]}"
if (( ${#DISQUES[@]} > 1 )); then
    while true; do
        titre
        t "  Sur quel disque installer GearOS ?" "  Which disk should GearOS go on?"; echo; echo
        for i in "${!DISQUES[@]}"; do
            w=""; a_windows "${DISQUES[$i]}" && w="  $WINTXT"
            printf '   %s%d)%s %s%s\n' "$G" $((i + 1)) "$N" "$(info_disque "${DISQUES[$i]}")" "$w"
        done
        printf '\n  %s (1-%d) : ' "$(t "Ton choix" "Your choice")" "${#DISQUES[@]}"; read -r n
        if [[ "$n" =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#DISQUES[@]} )); then DISQUE="${DISQUES[$((n - 1))]}"; break; fi
    done
fi

WIN=0; a_windows "$DISQUE" && WIN=1
LIBRE=$(espace_libre "$DISQUE")

while true; do
    titre
    printf '  %s : %s%s%s' "$(t Disque Disk)" "$G" "$(info_disque "$DISQUE")" "$N"
    (( WIN )) && printf '  %s' "$WINTXT"
    printf '\n  %s : %s %s\n\n' "$(t "Espace libre" "Free space")" "$(go "$LIBRE")" "$(t Go GB)"
    if (( WIN )); then
        t "  Où installer GearOS ?" "  Where should GearOS go?"; echo; echo
        printf '   %s1)%s %s\n' "$G" "$N" "$(t "À côté de Windows  : garde Windows et tes fichiers. Tu choisis l'OS à chaque démarrage." \
                                              "Next to Windows    : keeps Windows and your files. You pick the OS at each start.")"
        printf '   %s2)%s %s %s%s%s %s\n' "$G" "$N" "$(t "Remplacer Windows  :" "Replace Windows    :")" "$R" \
            "$(t "EFFACE TOUT le disque" "ERASES THE WHOLE disk")" "$N" "$(t "(Windows, fichiers, jeux)." "(Windows, files, games).")"
    else
        t "  Comment utiliser ce disque ?" "  How should this disk be used?"; echo; echo
        printf '   %s1)%s %s\n' "$G" "$N" "$(t "Seulement l'espace libre : garde ce qui est déjà sur le disque." \
                                              "Free space only    : keeps what is already on the disk.")"
        printf '   %s2)%s %s %s%s%s %s\n' "$G" "$N" "$(t "Tout le disque     :" "Whole disk         :")" "$R" \
            "$(t "EFFACE TOUT" "ERASES EVERYTHING")" "$N" "$(t "ce qu'il contient." "on it.")"
    fi
    printf '   %s3)%s %s\n' "$G" "$N" "$(t "Je choisis moi-même (écran avancé de l'installateur)" "I'll choose myself (installer's advanced screen)")"
    printf '\n  %s (1, 2, 3) : ' "$(t "Ton choix" "Your choice")"; read -r CHOIX

    case "$CHOIX" in
    1)
        if (( LIBRE < MIN_GO * 1000000000 )); then
            titre
            printf '  %s%s%s : %s %s, %s %d.\n\n' "$R" "$(t "Pas assez d'espace libre" "Not enough free space")" "$N" "$(go "$LIBRE")" \
                "$(t "Go libres" "GB free")" "$(t "il en faut au moins" "at least needed:")" "$MIN_GO"
            if (( WIN )); then
                t "  Fais de la place à partir de Windows, c'est le plus sûr :" "  Make room from Windows, it's the safest way:"; echo
                t "   1. Redémarre dans Windows." "   1. Restart into Windows."; echo
                t "   2. Clic droit sur le bouton Démarrer → Gestion des disques." "   2. Right-click the Start button → Disk Management."; echo
                t "   3. Clic droit sur C: → Réduire le volume → au moins 60000 Mo → Réduire." "   3. Right-click C: → Shrink Volume → at least 60000 MB → Shrink."; echo
                t "   4. Redémarre sur la clé USB GearOS." "   4. Restart from the GearOS USB stick."; echo
                a_bitlocker "$DISQUE" && printf '\n  %s%s%s %s\n' "$C" "$(t "Windows est chiffré (BitLocker) :" "Windows is encrypted (BitLocker):")" "$N" \
                    "$(t "garde ta clé de récupération BitLocker à portée de main." "keep your BitLocker recovery key handy.")"
            fi
            printf '\n  %s ' "$(t "Écris R pour redémarrer maintenant, ou Entrée pour revenir au choix :" "Type R to restart now, or Enter to go back:")"; read -r r
            if [[ "${r,,}" == "r" ]]; then reboot; sleep 30; fi
            continue
        fi
        {
            echo "ignoredisk --only-use=${DISQUE}"
            echo "autopart --type=btrfs --noswap"
        } >> "$KS"
        titre
        printf '  %s%s%s %s\n' "$G" "$(t "OK : GearOS s'installera dans l'espace libre." "OK: GearOS will go in the free space.")" "$N" \
            "$(t "Ce qui est déjà sur le disque reste là." "What is already on the disk stays.")"
        (( WIN )) && { t "  Au démarrage du PC, un menu te laissera choisir GearOS ou Windows." "  When the PC starts, a menu will let you pick GearOS or Windows."; echo; }
        break ;;
    2)
        MOT=$(t EFFACER ERASE)
        titre
        printf '  %s%s%s : %s %s\n' "$R" "$(t ATTENTION WARNING)" "$N" "$(t "tout ce disque sera effacé :" "this whole disk will be erased:")" "$(info_disque "$DISQUE")"
        (( WIN )) && { t "  Windows, tes fichiers, tes photos et tes jeux sur ce disque seront perdus." "  Windows, your files, photos and games on this disk will be lost."; echo; }
        printf '\n  %s %s%s%s %s ' "$(t "Pour confirmer, écris" "To confirm, type")" "$G" "$MOT" "$N" "$(t "(ou Entrée pour revenir) :" "(or Enter to go back):")"; read -r ok
        [[ "${ok^^}" == "$MOT" ]] || continue
        {
            echo "ignoredisk --only-use=${DISQUE}"
            echo "clearpart --all --initlabel --drives=${DISQUE} --disklabel=gpt"
            echo "autopart --type=btrfs --noswap"
        } >> "$KS"
        titre
        printf '  %s%s%s\n' "$G" "$(t "OK : GearOS prendra tout le disque." "OK: GearOS will take the whole disk.")" "$N"
        break ;;
    3)
        titre
        t "  OK : l'installateur va te montrer l'écran « Destination de l'installation »." "  OK: the installer will show its « Installation Destination » screen."; echo
        break ;;
    esac
done

echo
t "  Rien n'est encore écrit sur le disque. L'installateur va maintenant te demander" "  Nothing is written to the disk yet. The installer will now ask for"; echo
t "  ton fuseau horaire et ton nom d'utilisateur. Le disque est modifié seulement" "  your time zone and user name. The disk is changed only"; echo
t "  quand tu cliques « Commencer l'installation »." "  when you click « Begin Installation »."; echo
pause
retour
