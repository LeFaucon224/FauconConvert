# Faucon Convert

Logiciel macOS natif (Swift 6, SwiftUI) qui convertit des vidéos et extrait leur son, avec FFmpeg inclus dans l'application. Éditeur : LeFaucon.

La référence complète est `docs/CAHIER_DES_CHARGES.md`. La lire en entier avant de commencer.

## Règles à toujours respecter
- Suivre le « Plan de développement » dans l'ordre, une étape à la fois. À la fin de chaque étape : compiler, lancer les tests, résumer ce qui est fait et expliquer comment l'essayer, puis attendre l'accord avant l'étape suivante.
- Reproduire les écrans de `docs/design/` (01 à 10). Les couleurs sont dans le cahier des charges.
- Cible : macOS 12.0 et plus, Apple Silicon et Intel. Respecter la section « Compatibilité avec macOS 12 » : ni SwiftData, ni `@Observable`, ni `NavigationSplitView`, ni `NavigationStack`, ni `Grid`, ni `dropDestination`.
- Projet Xcode créé avec XcodeGen (`project.yml`), jamais modifié à la main.
- FFmpeg en LGPL : jamais `--enable-gpl`, `--enable-nonfree`, libx264 ou libx265. Ne pas télécharger de binaire tout prêt.
- Lancer FFmpeg avec `Process` et un tableau d'arguments, jamais via un shell.
- Ne jamais modifier, écraser ou supprimer le fichier d'origine.
- Aucune connexion réseau dans l'application.
- Logo de l'entreprise : `docs/design/lefaucon-logo.svg`, à reprendre tel quel. Ne jamais le remplacer par l'icône de l'application (`docs/design/icone-application.svg`).
- Le nom « Faucon Convert » est provisoire : le définir à un seul endroit.
- Textes de l'interface en français dans `Localizable.xcstrings`. Code et noms de variables en anglais.
- Répondre en français, avec des mots simples.

## Environnement de travail
- Alexandre teste sur un Mac de 2015 (Intel) sous macOS 12 Monterey. Il n'a pas Xcode et ne peut pas installer une version récente. Ne jamais lui demander de compiler ou de lancer une commande Xcode.
- La session tourne en ligne, sans Xcode. Toute compilation passe par GitHub Actions (`.github/workflows/build.yml`).
- Ne jamais annoncer qu'une étape est terminée tant que la compilation GitHub n'est pas réussie. Si elle échoue, lire le journal, corriger et recommencer.
- `build.yml` : compiler sur `macos-26`, tester aussi sur `macos-26-intel`, choisir explicitement un Xcode 26 présent sur la machine. Vérifier les versions actuelles des actions GitHub.
- Mettre FFmpeg en cache et ne le recompiler que si `Scripts/build-ffmpeg.sh` change. Si le dépôt est privé, économiser les minutes : regrouper les modifications avant d'envoyer.
- Chaque compilation publie en Artifacts : le `.dmg`, les captures des écrans et le journal des tests.
- Contrôler dans `build.yml` : `lipo -info` (arm64 et x86_64), `otool -L` (aucune bibliothèque Homebrew) et version minimale 12.0 pour l'application, ffmpeg et ffprobe.

## Première étape
Demander seulement l'identifiant de l'application (exemple : `com.lefaucon.fauconconvert`), puis mettre en place `build.yml` et une fenêtre simple. Le but est d'obtenir au plus vite un `.dmg` qui s'ouvre sous Monterey.
À la fin de chaque étape, expliquer à Alexandre où télécharger le `.dmg` et quoi vérifier.
