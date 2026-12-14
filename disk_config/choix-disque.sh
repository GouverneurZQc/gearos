# Écran « Où installer GearOS ? » au démarrage de la clé USB (partie %pre de l'installateur).
# Écrit /tmp/gearos-disque.ks, lu par l'installateur. Rien n'est effacé ici : l'installateur
# applique ce choix seulement quand on clique « Commencer l'installation ».
export TERM=linux
KS=/tmp/gearos-disque.ks
MIN_GO=40
echo "# Choix fait à l'écran GearOS" > "$KS"

VT_AVANT=$(fgconsole 2>/dev/null || echo 1)
retour() { printf '\e]R'; clear; chvt "$VT_AVANT"; }
exec </dev/tty8 >/dev/tty8 2>&1
chvt 8
# Couleurs GearOS sur l'écran texte : violet et bleu néon à la place du magenta et du cyan
printf '\e]P55a1fd1\e]PDaf5fff\e]P6008fb3\e]PE33ddff'
V=$'\e[1;35m'; C=$'\e[1;36m'; R=$'\e[1;31m'; G=$'\e[1m'; N=$'\e[0m'

titre() { clear; printf '\n  %sGearOS%s - installation\n\n' "$V" "$N"; }
go() { echo $(( $1 / 1000000000 )); }
pause() { printf '\n  Appuie sur Entrée pour continuer... '; read -r _; }

# Clé USB d'installation : on ne la propose jamais
SRC=$(findmnt -no SOURCE /run/initramfs/live 2>/dev/null || findmnt -no SOURCE /run/install/repo 2>/dev/null || true)
CLE_USB=""
[[ -n "$SRC" ]] && CLE_USB=$(lsblk -no PKNAME "$SRC" 2>/dev/null | head -n1)

# Disques internes d'au moins 30 Go (pas de clé USB, de CD ou de disque en lecture seule)
mapfile -t DISQUES < <(lsblk -dn -b -o NAME,SIZE,TYPE,TRAN,RO -e 1,7,11,251,252 2>/dev/null \
    | awk -v cle="$CLE_USB" '$3 == "disk" && $5 == 0 && $4 != "usb" && $1 != cle && $2 >= 30000000000 { print $1 }')

info_disque() { # nom -> « Modèle 512 Go »
    local m; m=$(lsblk -dn -o MODEL "/dev/$1" 2>/dev/null | sed 's/ *$//')
    printf '%s %s Go' "${m:-Disque}" "$(go "$(lsblk -dn -b -o SIZE "/dev/$1")")"
}
a_windows() { lsblk -n -o FSTYPE "/dev/$1" 2>/dev/null | grep -qiE '^(ntfs|bitlocker)$'; }
a_bitlocker() { lsblk -n -o FSTYPE "/dev/$1" 2>/dev/null | grep -qi '^bitlocker$'; }
espace_libre() { # plus grand espace libre du disque, en octets
    local t; t=$(sfdisk --list-free --bytes "/dev/$1" 2>/dev/null | awk '$4 ~ /^[0-9]+$/ && $4 > m { m = $4 } END { print m + 0 }')
    if ! sfdisk -d "/dev/$1" >/dev/null 2>&1; then t=$(lsblk -dn -b -o SIZE "/dev/$1"); fi  # disque neuf, vide
    echo "${t:-0}"
}

if (( ${#DISQUES[@]} == 0 )); then
    titre
    echo "  Aucun disque interne trouvé automatiquement."
    echo "  L'installateur va te montrer l'écran avancé pour choisir le disque toi-même."
    pause; retour; exit 0
fi

DISQUE="${DISQUES[0]}"
if (( ${#DISQUES[@]} > 1 )); then
    while true; do
        titre
        echo "  Sur quel disque installer GearOS ?"; echo
        for i in "${!DISQUES[@]}"; do
            w=""; a_windows "${DISQUES[$i]}" && w="  ${C}(Windows détecté)${N}"
            printf '   %s%d)%s %s%s\n' "$G" $((i + 1)) "$N" "$(info_disque "${DISQUES[$i]}")" "$w"
        done
        printf '\n  Ton choix (1-%d) : ' "${#DISQUES[@]}"; read -r n
        if [[ "$n" =~ ^[0-9]+$ ]] && (( n >= 1 && n <= ${#DISQUES[@]} )); then DISQUE="${DISQUES[$((n - 1))]}"; break; fi
    done
fi

WIN=0; a_windows "$DISQUE" && WIN=1
LIBRE=$(espace_libre "$DISQUE")

while true; do
    titre
    printf '  Disque : %s%s%s' "$G" "$(info_disque "$DISQUE")" "$N"
    (( WIN )) && printf '  %s(Windows détecté)%s' "$C" "$N"
    printf '\n  Espace libre : %s Go\n\n' "$(go "$LIBRE")"
    if (( WIN )); then
        echo "  Où installer GearOS ?"; echo
        printf '   %s1)%s À côté de Windows  : garde Windows et tes fichiers. Tu choisis l'"'"'OS à chaque démarrage.\n' "$G" "$N"
        printf '   %s2)%s Remplacer Windows  : %sEFFACE TOUT le disque%s (Windows, fichiers, jeux).\n' "$G" "$N" "$R" "$N"
    else
        echo "  Comment utiliser ce disque ?"; echo
        printf '   %s1)%s Seulement l'"'"'espace libre : garde ce qui est déjà sur le disque.\n' "$G" "$N"
        printf '   %s2)%s Tout le disque     : %sEFFACE TOUT%s ce qu'"'"'il contient.\n' "$G" "$N" "$R" "$N"
    fi
    printf '   %s3)%s Je choisis moi-même (écran avancé de l'"'"'installateur)\n' "$G" "$N"
    printf '\n  Ton choix (1, 2 ou 3) : '; read -r CHOIX

    case "$CHOIX" in
    1)
        if (( LIBRE < MIN_GO * 1000000000 )); then
            titre
            printf '  %sPas assez d'"'"'espace libre%s : %s Go libres, il en faut au moins %d.\n\n' "$R" "$N" "$(go "$LIBRE")" "$MIN_GO"
            if (( WIN )); then
                echo "  Fais de la place à partir de Windows, c'est le plus sûr :"
                echo "   1. Redémarre dans Windows."
                echo "   2. Clic droit sur le bouton Démarrer → Gestion des disques."
                echo "   3. Clic droit sur C: → Réduire le volume → au moins 60000 Mo → Réduire."
                echo "   4. Redémarre sur la clé USB GearOS."
                a_bitlocker "$DISQUE" && printf '\n  %sWindows est chiffré (BitLocker)%s : garde ta clé de récupération BitLocker à portée de main.\n' "$C" "$N"
            fi
            printf '\n  Écris R pour redémarrer maintenant, ou Entrée pour revenir au choix : '; read -r r
            if [[ "${r,,}" == "r" ]]; then reboot; sleep 30; fi
            continue
        fi
        {
            echo "ignoredisk --only-use=${DISQUE}"
            echo "autopart --type=btrfs --noswap"
        } >> "$KS"
        titre
        printf '  %sOK : GearOS s'"'"'installera dans l'"'"'espace libre%s. Ce qui est déjà sur le disque reste là.\n' "$G" "$N"
        (( WIN )) && echo "  Au démarrage du PC, un menu te laissera choisir GearOS ou Windows."
        break ;;
    2)
        titre
        printf '  %sATTENTION%s : tout le disque %s sera effacé.\n' "$R" "$N" "$(info_disque "$DISQUE")"
        (( WIN )) && echo "  Windows, tes fichiers, tes photos et tes jeux sur ce disque seront perdus."
        printf '\n  Pour confirmer, écris %sEFFACER%s (ou Entrée pour revenir) : ' "$G" "$N"; read -r ok
        [[ "$ok" == "EFFACER" || "$ok" == "effacer" ]] || continue
        {
            echo "ignoredisk --only-use=${DISQUE}"
            echo "clearpart --all --initlabel --drives=${DISQUE} --disklabel=gpt"
            echo "autopart --type=btrfs --noswap"
        } >> "$KS"
        titre
        printf '  %sOK : GearOS prendra tout le disque.%s\n' "$G" "$N"
        break ;;
    3)
        titre
        echo "  OK : l'installateur va te montrer l'écran « Destination de l'installation »."
        break ;;
    esac
done

echo
echo "  Rien n'est encore écrit sur le disque. L'installateur va maintenant te demander"
echo "  ta langue, ton fuseau horaire et ton nom d'utilisateur. Le disque est modifié seulement"
echo "  quand tu cliques « Commencer l'installation »."
pause
retour
