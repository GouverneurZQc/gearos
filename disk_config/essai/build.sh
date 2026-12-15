#!/usr/bin/bash
# Transforme l'image GearOS en système « essai » qui démarre depuis une clé USB (live).
# Inspiré de l'installateur live de Bazzite (ublue-os/bazzite, dossier installer, licence Apache-2.0).
set -exo pipefail

. /usr/lib/os-release
OSID="${ID:-gearos}"

mkdir -p "$(realpath /root)"
# flatpak (bwrap) écrit dans /proc/sys
mount -o remount,rw /proc/sys || true

# 1. Les applis de GearOS déjà installées sur la clé (Chrome, Discord, Heroic, OBS, Blender...)
#    Normalement elles s'installent au premier démarrage, mais sur la clé il faut qu'elles soient là.
if [[ -x /usr/libexec/os-jeu-flatpaks ]]; then
    /usr/libexec/os-jeu-flatpaks
fi

# 2. Démarrage depuis la clé : initramfs « live » (le système vient d'un fichier squashfs sur la clé)
# xorrisofs et squashfs-tools : image-builder fabrique l'ISO avec les outils de ce système-ci
dnf5 install -y dracut-live livesys-scripts grub2-efi-x64-cdboot xorrisofs squashfs-tools isomd5sum
kernel=$(kernel-install list --json pretty | jq -r '.[] | select(.has_kernel == true) | .version' | head -n1)
DRACUT_NO_XATTR=1 dracut -v --force --reproducible --no-hostonly --zstd \
    --add "dmsquash-live" \
    "/usr/lib/modules/${kernel}/initramfs.img" "${kernel}"

# 3. Session automatique « liveuser » dans le bureau KDE, sans mot de passe
sed -i 's/^livesys_session=.*/livesys_session=kde/' /etc/sysconfig/livesys
systemctl enable livesys.service livesys-late.service

# 4. Rien de ce qui touche au disque ou aux mises à jour ne tourne pendant l'essai
for s in os-jeu-cle.service os-jeu-recuperation.service os-jeu-edition.service \
         os-jeu-menu-demarrage.service os-jeu-flatpaks.service os-jeu-materiel.service \
         uupd.timer uupd.service bootc-fetch-apply-updates.timer rpm-ostreed-automatic.timer \
         flatpak-system-update.timer; do
    systemctl disable "$s" 2>/dev/null || true
    systemctl mask "$s" 2>/dev/null || true
done
# Pas de proposition de copier les fichiers de Windows pendant l'essai, et un bouton « Installer » sur le bureau
if [[ -f /usr/libexec/os-jeu-accueil ]]; then
    sed -i '/os-jeu-bienvenue-windows/d' /usr/libexec/os-jeu-accueil
    sed -i 's/os-jeu-aide os-jeu-retour/os-jeu-aide gearos-essai-installer/' /usr/libexec/os-jeu-accueil
fi
install -Dm755 /src/fichiers/gearos-essai-installer /usr/libexec/gearos-essai-installer
install -Dm644 /src/fichiers/gearos-essai-installer.desktop /usr/share/applications/gearos-essai-installer.desktop
install -Dm755 /src/fichiers/gearos-essai-avis /usr/libexec/gearos-essai-avis
install -Dm644 /src/fichiers/gearos-essai-avis.desktop /etc/xdg/autostart/gearos-essai-avis.desktop

# 5. Langue et clavier choisis dans le menu de la clé (gearos.langue=fr_CA, en_US...)
install -Dm755 /src/fichiers/gearos-essai-langue /usr/libexec/gearos-essai-langue
install -Dm644 /src/fichiers/gearos-essai-langue.service /usr/lib/systemd/system/gearos-essai-langue.service
systemctl enable gearos-essai-langue.service
dnf5 install -y glibc-langpack-fr glibc-langpack-en || true

# 6. Ce dont image-builder a besoin : fichiers EFI dans /boot/efi et le menu de la clé
mkdir -p /boot/efi
cp -a /usr/lib/efi/*/*/EFI /boot/efi/
for d in /usr/lib/image-builder/bootc /usr/lib/bootc-image-builder; do
    install -Dm644 /src/iso.yaml "$d/iso.yaml"
done

# 7. Réglages d'un système live (repris de Bazzite)
rm -f /etc/localtime
systemd-firstboot --timezone America/Toronto || true
rm -rf /var/tmp && mkdir /var/tmp
cat > /etc/systemd/system/var-tmp.mount <<'EOF'
[Unit]
Description=Plus de place pour /var/tmp pendant l'essai

[Mount]
What=tmpfs
Where=/var/tmp
Type=tmpfs
Options=size=50%%,nr_inodes=1m

[Install]
WantedBy=local-fs.target
EOF
systemctl enable var-tmp.mount
if [[ -L /mnt ]]; then rm /mnt && mkdir /mnt; fi
mkdir -p "/etc/${OSID}" && touch "/etc/${OSID}/essai"

dnf5 clean all
rm -rf /var/cache/dnf /var/cache/libdnf5 /var/log/dnf5.log* || true
