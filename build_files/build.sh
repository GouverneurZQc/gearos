#!/usr/bin/bash
# Point d'entrée de la bâtisse. Roule une fois, dans le conteneur, sur GitHub Actions.
set -ouex pipefail

# shellcheck source=/dev/null
source /ctx/branding.env
export OS_NAME OS_ID OS_TAGLINE OS_HOME_URL OS_ANSI_RGB ENFORCE_SIGNATURE
export IMAGE_NAME IMAGE_VENDOR OS_EDITION

# Copie les fichiers fixes (services, réglages) dans le système
cp -avf /ctx/system_files/. /

bash /ctx/10-apps.sh
bash /ctx/20-branding.sh
bash /ctx/25-look.sh
bash /ctx/35-nettoyage.sh
bash /ctx/30-services.sh
bash /ctx/90-initramfs.sh
