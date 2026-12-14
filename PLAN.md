# Plan — GearOS, ton OS de jeu

## C'est quoi

Un OS gratuit à ton nom, que tu installes et que tu donnes à ton monde à la place de Windows.
Il démarre sur un bureau KDE (ressemble à Windows), avec Steam, Proton et Lutris déjà installés.
Personne n'a besoin d'une clé Windows.

## La base choisie : Bazzite

On ne part pas de zéro. Ton OS est une couche par-dessus **Bazzite**, un Linux de jeu gratuit
lui-même bâti sur Fedora. Ta couche change le nom, les logos, le fond d'écran, l'écran de démarrage
et la liste d'applis. Tout le reste (pilotes, correctifs pour les jeux, sécurité) vient de Bazzite
et se met à jour tout seul.

Pourquoi Bazzite plutôt qu'autre chose :

- **Ta 1080 Ti** : NVIDIA a arrêté le support des GTX 900 et GTX 10xx après son pilote 580.
  Bazzite garde une édition avec ce pilote 580 pour ces cartes, alors que d'autres distributions
  comme Bluefin et Aurora l'abandonnent. SteamOS officiel ne supporte toujours pas NVIDIA sur PC.
- **Ta future RTX 5060** : couverte par l'édition NVIDIA RTX (pilote NVIDIA ouvert, le plus récent).
- **Les PC de tes amis** : une édition AMD/Intel couvre le reste.
- **Toi, développeur solo** : la recette tient dans une dizaine de fichiers. GitHub la rebâtit chaque
  jour gratuitement. Tu n'as pas de serveur à gérer.
- **Système « immuable »** : on ne peut pas briser le système en installant n'importe quoi.
  Si une mise à jour brise, on revient en arrière au démarrage.

Ce qui a été écarté :

- **Bâtir un Linux de zéro** : des mois de travail, et tu devrais suivre toi-même chaque faille de sécurité.
- **Arch ou Ubuntu modifiés** : faisable, mais tu devrais gérer toi-même les mises à jour de tes amis.
- **SteamOS officiel** : pas de support NVIDIA sur PC pour l'instant.

## Comment c'est bâti

```
Dépôt GitHub (tes fichiers)
   │  chaque jour, GitHub Actions
   ▼
3 images d'OS sur ghcr.io  ──►  les PC installés se mettent à jour à partir de là
   │  sur demande
   ▼
3 ISO d'installation  ──►  clé USB  ──►  installation chez tes amis
```

## Ce que ça coûte

0 $. GitHub bâtit et héberge gratuitement pour un dépôt public.

## Ce que ça ne fera pas

- Jeux avec anti-triche système : Fortnite, Valorant, League of Legends, Call of Duty, Battlefield 6, GTA Online.
- Microsoft Office (seulement la version web), Adobe, application Xbox / Game Pass PC.
- Pour toi : Blender roule très bien. Unreal Engine roule sur Linux, mais c'est moins rodé que sur Windows.

## Légal

- Ton OS est gratuit et tu peux le donner librement.
- Le code du dépôt est public (licence Apache-2.0), ce qui couvre la publication des sources.
- Les noms et logos de Bazzite et de Fedora sont retirés de ce qu'on voit à l'écran, et remplacés par les tiens.
  Le fichier `NOTICE` dit d'où vient le code, comme la licence le demande.
- Le nom de ton OS ne doit pas ressembler à un nom déjà pris (Bazzite, SteamOS, Fedora, etc.).

## Étapes

1. ✅ Base choisie et projet monté (ce dossier).
2. ✅ Nom : GearOS, logo engrenage avec une manette.
3. ✅ Applis en plus : Heroic, Discord, OBS Studio, Blender, Google Chrome.
4. ⏳ Ton compte GitHub, où l’OS sera bâti.
5. Mettre le dépôt sur GitHub et lancer la première bâtisse.
6. Fabriquer l'ISO et la clé USB.
7. Tester sur un PC (le tien ou un vieux PC) avant de le donner à quelqu'un.

## Bon à savoir

- Le premier test peut se faire sur une clé USB ou un disque à part, sans toucher à ton Windows.
- Pour un mode console (démarre direct dans Steam comme un Steam Deck), Bazzite a aussi des éditions
  « deck ». On peut en ajouter une plus tard.
