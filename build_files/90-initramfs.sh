#!/usr/bin/bash
# Rebâtit l'initramfs pour que l'écran de démarrage montre ton logo.
# Adapté de build_files/build-initramfs.sh de Bazzite (Apache-2.0).
set -ouex pipefail

KVER=$(find /usr/lib/modules -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -V | tail -n1)
INITRAMFS="/usr/lib/modules/${KVER}/initramfs.img"

# On garde l'initramfs identique d'une bâtisse à l'autre (pas de numéro de version dedans)
OS_RELEASE=/usr/lib/os-release
SAUVE=$(mktemp)
cp "${OS_RELEASE}" "${SAUVE}"
sed -Ei -e '/^((OSTREE_)?(IMAGE_)?VERSION|PRETTY_NAME|BUILD_ID|BOOTLOADER_NAME|IMAGE_ID)=/d' "${OS_RELEASE}"

DRACUT_NO_XATTR=1 /usr/bin/dracut \
    --no-hostonly \
    --kver "${KVER}" \
    --reproducible \
    --add fido2 \
    -f "${INITRAMFS}"

cp "${SAUVE}" "${OS_RELEASE}"
rm -f "${SAUVE}"
chmod 0600 "${INITRAMFS}"
