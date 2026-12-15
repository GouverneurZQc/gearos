# Code source

Cet OS est fait de logiciels libres. Tout le code source est disponible publiquement.

| Partie | Où trouver la source |
|---|---|
| Ce qui est propre à cet OS (bâtisse, logos, réglages) | Ce dépôt GitHub |
| Image de base Bazzite | https://github.com/ublue-os/bazzite |
| Image de base Universal Blue | https://github.com/ublue-os/main |
| Paquets Fedora (noyau Linux, KDE, etc.) | https://src.fedoraproject.org |
| Paquets RPM Fusion | https://pkgs.rpmfusion.org |
| Pilote NVIDIA (propriétaire, pas de code source) | https://www.nvidia.com |
| Clé d'essai (live) : méthode reprise de l'installateur live de Bazzite (Apache-2.0) | https://github.com/ublue-os/bazzite/tree/main/installer |

Pour obtenir la source exacte d'un paquet installé, sur l'OS :

```
rpm -qi <nom-du-paquet>
```

La ligne « Source RPM » donne le nom du paquet source à télécharger depuis Fedora.
Les applis Flatpak ont chacune leur page sur https://flathub.org avec un lien vers leur code.
