#!/usr/bin/bash
# Installer GearOS SANS clé USB : copie l'installateur sur deux partitions d'un disque de l'ordinateur.
# Usage : disk_config/sans-cle/preparer.sh <GearOS-installation.iso> <dossier-de-sortie> [options-de-test]
# Produit :
#   <sortie>/GEARBOOT/  -> à copier sur une partition FAT32 d'environ 1 Go (démarrage : shim, GRUB, noyau)
#   <sortie>/GEARDATA/  -> à copier sur une partition exFAT d'environ 8 Go (le système d'installation, 5,3 Go)
# Pourquoi deux partitions : FAT32 ne prend pas un fichier de plus de 4 Go, et le GRUB signé
# (Secure Boot) ne sait pas lire l'exFAT. Le noyau, lui, lit l'exFAT sans problème.
# Au démarrage, l'installateur voit qu'il vient de GEARDATA : il installe seulement dans
# l'espace libre de CE disque et ne montre aucun autre disque (voir choix-disque.sh).
set -euo pipefail
ISO="$1"; OUT="$2"; TEST="${3:-}"
MARQUE=gearos-sans-cle.txt
rm -rf "$OUT"; mkdir -p "$OUT/GEARBOOT" "$OUT/GEARDATA/LiveOS"
x() { xorriso -osirrox on -indev "$ISO" -extract "$1" "$2" 2>/dev/null; }

x /EFI "$OUT/GEARBOOT/EFI"
mkdir -p "$OUT/GEARBOOT/images"
x /images/pxeboot "$OUT/GEARBOOT/images/pxeboot"
x /LiveOS/squashfs.img "$OUT/GEARDATA/LiveOS/squashfs.img"
chmod -R u+w "$OUT"
for f in EFI/BOOT/BOOTX64.EFI EFI/BOOT/grubx64.efi images/pxeboot/vmlinuz images/pxeboot/initrd.img; do
    [[ -s "$OUT/GEARBOOT/$f" ]] || { echo "Manquant dans l'ISO : $f" >&2; exit 1; }
done
[[ -s "$OUT/GEARDATA/LiveOS/squashfs.img" ]] || { echo "Manquant dans l'ISO : LiveOS/squashfs.img" >&2; exit 1; }

# Fichier repère : GRUB trouve sa partition avec lui (pas d'étiquette CD ici)
printf 'GearOS : partition de démarrage de l installation sans clé USB.\r\nEfface-la quand GearOS est installé ou si tu ne veux plus l installer.\r\n' > "$OUT/GEARBOOT/$MARQUE"

# Menu de démarrage : celui de l'ISO, mais qui cherche le repère au lieu de l'étiquette « GearOS »
# du CD, et qui charge le système d'installation depuis la partition GEARDATA.
CFG="$OUT/GEARBOOT/EFI/BOOT/grub.cfg"
[[ -f "$CFG" ]] || { echo "grub.cfg introuvable dans l'ISO" >&2; exit 1; }
python3 -I - "$CFG" "$MARQUE" "$TEST" <<'PY'
import re, sys
f, marque, test = sys.argv[1:4]
c = open(f, encoding="utf-8").read()
n = len(re.findall(r"^\s*search .*$", c, flags=re.M))
if n == 0:
    sys.exit("pas de ligne search dans grub.cfg")
c = re.sub(r"^(\s*)search .*$", r"\1insmod fat\n\1search --no-floppy --set=root --file /" + marque, c, flags=re.M)
if "root=live:CDLABEL=" not in c:
    sys.exit("pas de root=live:CDLABEL= dans grub.cfg")
c = re.sub(r"root=live:CDLABEL=\S+", "root=live:LABEL=GEARDATA", c)
if test:
    c = c.replace("inst.ks=file:/gearos.ks", test)
for l in c.splitlines():
    if l.lstrip().startswith("menuentry '") and l.count("'") != 2:
        sys.exit("apostrophe dans un nom d'entrée du menu : " + l)
c = c.rstrip("\n") + '\nmenuentry "Annuler : revenir au démarrage normal du PC (Windows)" {\n\texit\n}\n'
open(f, "w", encoding="utf-8").write(c)
PY
# Certains GRUB cherchent leur menu dans EFI/fedora : même menu aux deux endroits
mkdir -p "$OUT/GEARBOOT/EFI/fedora"; cp "$CFG" "$OUT/GEARBOOT/EFI/fedora/grub.cfg"

cat > "$OUT/LISEZMOI.txt" <<'TXT'
GearOS - installation sans clé USB
==================================
GEARBOOT : copie TOUT ce dossier sur la partition FAT32 « GEARBOOT » (1 Go).
GEARDATA : copie TOUT ce dossier sur la partition exFAT « GEARDATA » (8 Go).
Les étapes complètes sont dans le message de Claude.
Une fois GearOS installé, ces deux partitions peuvent être effacées.
TXT
( cd "$OUT/GEARDATA/LiveOS" && sha256sum squashfs.img > squashfs.img.sha256 )
echo "===== Menu de démarrage (GEARBOOT/EFI/BOOT/grub.cfg)"; cat "$CFG"
du -sh "$OUT"/GEARBOOT "$OUT"/GEARDATA
