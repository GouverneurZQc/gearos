# Image d'OS basée sur Bazzite (Fedora Atomic), à ton nom.
# Gabarit d'origine : https://github.com/ublue-os/image-template (Apache-2.0)

# Édition à bâtir. GitHub Actions remplit ces valeurs pour chaque édition :
#   ghcr.io/ublue-os/bazzite:stable              -> AMD / Intel
#   ghcr.io/ublue-os/bazzite-nvidia-open:stable  -> NVIDIA GTX 16xx, RTX 20xx et plus récent (RTX 5060)
#   ghcr.io/ublue-os/bazzite-nvidia:stable       -> NVIDIA GTX 900 / GTX 10xx (GTX 1080 Ti), pilote 580
ARG BASE_IMAGE="ghcr.io/ublue-os/bazzite:stable"

# Fichiers de bâtisse, pas copiés dans l'image finale
FROM scratch AS ctx
COPY build_files /
COPY system_files /system_files
COPY branding /branding
COPY branding.env /branding.env
COPY flatpaks.list /flatpaks.list
COPY branding.env cosign.pub* /keys/

FROM ${BASE_IMAGE}

ARG IMAGE_NAME="gearos"
ARG IMAGE_VENDOR="GouverneurZQc"
ARG OS_EDITION="Édition AMD/Intel"

RUN --mount=type=bind,from=ctx,source=/,target=/ctx \
    --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    --mount=type=tmpfs,dst=/tmp \
    IMAGE_NAME="${IMAGE_NAME}" IMAGE_VENDOR="${IMAGE_VENDOR}" OS_EDITION="${OS_EDITION}" \
    bash /ctx/build.sh

# Vérifie que l'image est valide pour bootc
RUN bootc container lint
