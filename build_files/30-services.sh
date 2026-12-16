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
sed -i -e "s/@OS_ID@/${OS_ID}/g" -e "s/@OS_NAME@/${OS_NAME}/g" -e "s/@IMAGE_VENDOR@/${IMAGE_VENDOR,,}/g" \
    /usr/libexec/os-jeu-* /usr/lib/systemd/system/os-jeu-*.service /usr/lib/tmpfiles.d/os-jeu.conf
if [[ "${OS_NAME}" != "GearOS" ]]; then
    sed -i "s/GearOS/${OS_NAME}/g" /usr/libexec/os-jeu-aide /usr/libexec/os-jeu-retour /usr/share/applications/os-jeu-*.desktop
fi
chmod 0755 /usr/libexec/os-jeu-*
# Clé de récupération, écran « mot de passe oublié » (Ctrl+Alt+F9), menu de démarrage (Windows),
# bonne édition pour la carte graphique
systemctl enable os-jeu-cle.service os-jeu-recuperation.service os-jeu-menu-demarrage.service
systemctl disable os-jeu-edition.service os-jeu-materiel.service os-jeu-flatpaks.service
systemctl enable os-jeu-edition.timer os-jeu-materiel.timer os-jeu-flatpaks.timer

# Mises à jour de GearOS : Bazzite refuse par défaut toute image qui n'est pas la sienne
# (policy.json « reject »). On autorise nos 3 éditions (ghcr.io/<compte>/...).
#  - avec cosign.pub : seulement les images signées par notre clé (le plus sûr)
#  - sans clé : nos images sont acceptées sans signature (à remplacer dès que la clé existe)
REG="ghcr.io/${IMAGE_VENDOR,,}"
if [[ ! ( "${ENFORCE_SIGNATURE}" == "true" && -f /ctx/keys/cosign.pub ) ]]; then
    tmp=$(mktemp)
    jq --arg reg "${REG}" '.transports.docker[$reg] = [{"type":"insecureAcceptAnything"}]' \
       /etc/containers/policy.json > "${tmp}"
    cat "${tmp}" > /etc/containers/policy.json
    rm -f "${tmp}"
fi
if [[ "${ENFORCE_SIGNATURE}" == "true" && -f /ctx/keys/cosign.pub ]]; then
    install -Dm644 /ctx/keys/cosign.pub "/etc/pki/containers/${OS_ID}.pub"
    tmp=$(mktemp)
    jq --arg reg "${REG}" --arg key "/etc/pki/containers/${OS_ID}.pub" \
       '.transports.docker[$reg] = [{"type":"sigstoreSigned","keyPath":$key,"signedIdentity":{"type":"matchRepository"}}]' \
       /etc/containers/policy.json > "${tmp}"
    cat "${tmp}" > /etc/containers/policy.json
    rm -f "${tmp}"
    mkdir -p /etc/containers/registries.d
    printf 'docker:\n  %s:\n    use-sigstore-attachments: true\n' "${REG}" \
        > "/etc/containers/registries.d/${OS_ID}.yaml"
fi
