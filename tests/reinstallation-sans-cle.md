# Validation : remplacer GearOS sans réinstaller Windows

Ce document décrit une validation à construire. Le test portable existant couvre l'installation
neuve en espace libre et ne valide pas ce scénario. Ne pas exécuter l'installateur actuel pour
remplacer un GearOS installé sur un disque partagé et sans espace non alloué suffisant.

## Scénario de référence

1. Préparer une VM UEFI avec Secure Boot activé, Windows démarrable et un fichier témoin dans
   Windows. Conserver un instantané de la VM et relever la table GPT, le hachage du fichier témoin
   et les entrées de démarrage. Garder EFI, MSR, Windows, récupération et tout volume utilisateur.
2. Installer GearOS à côté de Windows avec les volumes GEARBOOT/GEARDATA. Vérifier que les deux
   systèmes démarrent. Puis créer un fichier témoin dans GearOS.
3. Depuis Windows, préparer uniquement les volumes GEARBOOT/GEARDATA existants avec une image
   d'essai distincte dont les empreintes ont été vérifiées avant toute écriture, sans toucher
   à C:, à BitLocker ni à l'hibernation. Ne pas remplacer le canal stable pour le test.
4. Dans l'environnement d'installation, confirmer explicitement le remplacement de GearOS.
   Identifier le disque source à partir de GEARDATA et reconnaître le déploiement GearOS existant
   par inspection en lecture seule des systèmes de fichiers. Le type GPT Linux et les numéros de
   partitions seuls ne prouvent jamais l'appartenance à GearOS. Refuser une disposition ambiguë,
   un disque différent, une empreinte incohérente ou plusieurs installations candidates.
5. Vérifier que seuls les systèmes de fichiers de démarrage et racine de GearOS sont remplacés.
   L'ESP partagée peut recevoir des fichiers GearOS sans être reformatée et sans modifier les
   fichiers EFI de Microsoft. Empêcher le basculement vers un mode qui efface le disque.
6. Tester un vrai démarrage de Windows et vérifier le fichier témoin, la récupération, l'EFI
   Microsoft et les entrées de démarrage. Tester ensuite Connexion → bureau → redémarrage sous
   GearOS. Consigner les durées et le SHA de l'image.
7. Tester les refus : mauvais disque, autre Linux, aucun GearOS, disposition ambiguë, paquet
   incomplet, annulation et interruption de la préparation. Les partitions et le démarrage
   avant confirmation doivent rester intacts.

## Livraison

Aucun script d'écriture sur le poste réel avant validation de ce scénario et information
explicite sur la perte des données dans GearOS. Le mode Windows doit pouvoir préparer un
démarrage ponctuel sans imposer un redémarrage immédiat. Ne pas désactiver Secure Boot ou
BitLocker pour contourner un refus.
