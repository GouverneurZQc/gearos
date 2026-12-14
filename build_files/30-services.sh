#!/usr/bin/bash
# Services de ton OS et vérification des signatures.
set -ouex pipefail

# Liste des applis installées au premier démarrage
install -Dm644 /ctx/flatpaks.list "/usr/share/${OS_ID}/flatpaks.list"
sed -i "s/@OS_ID@/${OS_ID}/g" \
    /usr/lib/systemd/system/os-jeu-flatpaks.service \
    /usr/libexec/os-jeu-flatpaks
chmod 0755 /usr/libexec/os-jeu-flatpaks
# Accueil à la première session, Poste de travail, Aide : ton nom à la place de GearOS si tu le changes
sed -i -e "s/@OS_ID@/${OS_ID}/g" -e "s/@OS_NAME@/${OS_NAME}/g" /usr/libexec/os-jeu-accueil
if [[ "${OS_NAME}" != "GearOS" ]]; then
    sed -i "s/GearOS/${OS_NAME}/g" /usr/libexec/os-jeu-aide /usr/share/applications/os-jeu-*.desktop
fi
chmod 0755 /usr/libexec/os-jeu-accueil /usr/libexec/os-jeu-poste /usr/libexec/os-jeu-aide
systemctl enable os-jeu-flatpaks.service

# Vérification de la signature des mises à jour (seulement si cosign.pub est fourni)
if [[ "${ENFORCE_SIGNATURE}" == "true" && -f /ctx/keys/cosign.pub ]]; then
    REG="ghcr.io/${IMAGE_VENDOR,,}"
    install -Dm644 /ctx/keys/cosign.pub "/etc/pki/containers/${OS_ID}.pub"
    tmp=$(mktemp)
    jq --arg reg "${REG}/${OS_ID}" --arg key "/etc/pki/containers/${OS_ID}.pub" \
       '.transports.docker[$reg] = [{"type":"sigstoreSigned","keyPath":$key,"signedIdentity":{"type":"matchRepository"}}]' \
       /etc/containers/policy.json > "${tmp}"
    cat "${tmp}" > /etc/containers/policy.json
    rm -f "${tmp}"
    mkdir -p /etc/containers/registries.d
    printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "${REG}" \
        > "/etc/containers/registries.d/${OS_ID}.yaml"
fi
