# GearOS — OS de jeu gratuit

Un système d'exploitation gratuit pour jouer, basé sur Linux, à installer à la place de Windows.
Steam, Proton, Lutris et les pilotes de carte graphique sont déjà dedans.
Les jeux Epic Games et GOG passent par Heroic (Epic n'a pas de lanceur officiel sur Linux).
L'appli **Assistants IA** ouvre Claude, ChatGPT et Gemini dans une même fenêtre. Aucun compte n'est fourni :
chaque personne se connecte elle-même sur chaque site.
Il se met à jour tout seul en arrière-plan, et si une mise à jour brise quelque chose,
on revient à la version d'avant au démarrage.

> Le nom se change dans `branding.env`, le logo dans `branding/`.

## Les trois éditions

Choisis celle qui fit avec ta carte graphique :

| Édition | Image | Pour quelles cartes |
|---|---|---|
| AMD/Intel | `gearos` | Radeon, Intel Arc, graphiques intégrés |
| NVIDIA RTX | `gearos-nvidia-open` | GTX 16xx, RTX 20xx, 30xx, 40xx, 50xx (ex. RTX 5060) |
| NVIDIA GTX | `gearos-nvidia` | GTX 900 et GTX 10xx (ex. GTX 1080 Ti), pilote NVIDIA 580 |

## Ce qui est dans le dépôt

| Fichier | À quoi ça sert |
|---|---|
| `branding.env` | Nom de l'OS, phrase, couleur, page web |
| `image-template.env` | Nom de l'image et ton compte GitHub |
| `branding/logo.svg` | Ton logo (carré, SVG) |
| `branding/logo-blanc.svg` | Ton logo en blanc, pour les fonds sombres |
| `branding/wallpaper.png` | Fond d'écran par défaut (3840×2160) |
| `branding/wordmark-blanc.svg` | Optionnel : ton lettrage pour l'écran de démarrage. Sans lui, le nom est écrit automatiquement |
| `flatpaks.list` | Applis installées au premier démarrage |
| `build_files/10-apps.sh` | Logiciels ajoutés au système lui-même |
| `build_files/20-branding.sh` | Remplace les noms et logos Bazzite/Fedora par les tiens |
| `build_files/30-services.sh` | Services de ton OS, signature des mises à jour |
| `build_files/90-initramfs.sh` | Remet ton logo dans l'écran de démarrage |
| `Containerfile` | La recette de l'image |
| `.github/workflows/build.yml` | Bâtit les 3 éditions chaque jour sur GitHub |
| `.github/workflows/build-disk.yml` | Fabrique les ISO d'installation (sur demande) |

## Bâtir l'OS (une seule fois pour mettre en place)

1. Crée un dépôt **public** sur GitHub avec ces fichiers, nommé pareil que `IMAGE_NAME` (ex. `gearos`). Public = les bâtisses sont gratuites et le code source est publié.
2. Dans `image-template.env`, mets ton nom d'utilisateur GitHub dans `REPO_ORGANIZATION`.
3. Dans `branding.env`, mets le nom de ton OS. Mets le même identifiant dans `OS_ID` et `IMAGE_NAME`.
4. Crée la clé de signature (sur un PC avec cosign) :
   ```
   COSIGN_PASSWORD="" cosign generate-key-pair
   ```
   Mets le contenu de `cosign.key` dans un secret GitHub nommé `SIGNING_SECRET`
   (Settings > Secrets and variables > Actions). Mets `cosign.pub` dans le dépôt.
   **Ne mets jamais `cosign.key` dans le dépôt.**
5. Pousse les fichiers. L'onglet **Actions** bâtit les 3 images (environ 30 à 60 minutes).
6. Dans **Actions > Bâtir les ISO d'installation > Run workflow**, lance la fabrication des ISO.
   Elles apparaissent en bas de la page du workflow, dans **Artifacts**.
7. Vérifie que les images sont publiques : sur ta page GitHub, **Packages**, chaque image, **Package settings**. Si c'est écrit Private, choisis **Change visibility > Public**.
   Sinon les PC de tes amis ne pourront pas télécharger les mises à jour.

## Faire la clé USB

Sur Windows : télécharge l'ISO, puis écris-la sur une clé USB de 16 Go ou plus
avec **Rufus** (choisis le mode « DD » quand il le demande) ou **balenaEtcher**. La clé est effacée.

Il y a deux sortes de clés :

- **Clé d'installation** (`GearOS-installation.iso`) : une seule pour tous les PC (AMD, Intel, NVIDIA).
- **Clé d'essai** (`GearOS-Essai-*.iso`) : démarre GearOS sans rien toucher au disque. Prends celle qui va avec ta carte graphique
  (NVIDIA-RTX pour RTX et GTX 16xx, NVIDIA-GTX pour GTX 900/10xx, AMD-Intel sinon).
  **Secure Boot doit être désactivé dans le BIOS** pour la clé d'essai.

## Installer sur un PC

Avant : fais une copie de tes fichiers importants. Si Windows utilise BitLocker, note ta clé de récupération
(aka.ms/myrecoverykey) : le BIOS peut la demander après l'installation.

1. Branche la clé, redémarre, choisis la clé dans le menu de démarrage (souvent F12, F11, F8 ou Échap).
2. Choisis ta langue, puis **1) À côté de Windows** ou **2) Remplacer Windows**.
   « Remplacer » efface **tout le disque** (Windows et tous les fichiers) : il faut taper EFFACER pour confirmer.
3. L'écran « Résumé de l'installation » s'ouvre. Rien n'est écrit sur le disque avant le bouton **Commencer l'installation**.
   - **Heure et date** : choisis ta ville, puis **Terminé**.
   - **Création de l'utilisateur** : ton nom et ton mot de passe. Coche « privilèges d'administration » si ce n'est pas déjà fait. **Terminé**.
   - « Compte root » peut rester désactivé.
   - **Commencer l'installation** (environ 10 à 20 minutes), puis **Redémarrer**. Retire la clé.
4. **Écran bleu « Perform MOK management »** (seulement si Secure Boot est activé, au premier redémarrage) :
   c'est le PC qui demande d'accepter la clé de GearOS. Il est en anglais et il faut le faire dans les 5 minutes :
   - flèche du bas sur **Enroll MOK**, Entrée
   - **Continue**, Entrée
   - **Yes**, Entrée
   - mot de passe : `gearos` (rien ne s'affiche quand tu tapes), Entrée
   - **Reboot**, Entrée
   Si l'écran disparaît avant la fin, redémarre le PC : il revient, avec un compte à rebours de 10 secondes.
   Appuie sur une touche avant la fin du compte à rebours pour ouvrir le menu.
   Si tu choisis **Continue boot** par erreur, GearOS ne démarre pas : redémarre et recommence.
5. Au premier démarrage, connecte-toi avec ton compte. Les applis s'installent toutes seules (il faut Internet).
6. Avec « À côté de Windows », le menu au démarrage permet de choisir GearOS ou Windows.
   Si Windows n'y est pas, le menu de démarrage du PC (F12, F11, F8 ou Échap) a toujours « Windows Boot Manager ».

## Mises à jour

- Chaque jour, GitHub rebâtit ton OS par-dessus la dernière version de Bazzite.
- Les PC installés téléchargent la nouvelle version en arrière-plan et l'appliquent au prochain redémarrage.
- Si quelque chose brise : au démarrage, choisis l'entrée précédente dans le menu.

## Ce que l'OS ne peut pas faire

- **Jeux avec anti-triche au niveau du système** : Fortnite, Valorant, League of Legends, Call of Duty, Battlefield 6, GTA Online. Ils ne démarrent pas sur Linux.
- **Microsoft Office** : seulement la version web (office.com). LibreOffice est une alternative gratuite.
- **Adobe** (Photoshop, Premiere, etc.) : ne roule pas. Alternatives : GIMP, Krita, Kdenlive, DaVinci Resolve.
- **Application Xbox / Game Pass PC** : ne roule pas.
- La plupart des jeux Steam roulent grâce à Proton. Pour vérifier un jeu : https://www.protondb.com

## Licence

Le code de ce dépôt est sous licence Apache-2.0 (voir `LICENSE` et `NOTICE`).
Les sources des logiciels inclus sont listées dans `SOURCES.md`.
Cet OS n'est ni produit ni approuvé par Bazzite, Universal Blue ou Fedora.
