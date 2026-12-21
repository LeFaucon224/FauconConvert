# Faucon Convert : cahier des charges

22 décembre 2026 · LeFaucon

## Présentation et périmètre

Faucon Convert est un logiciel macOS qui convertit des vidéos MOV en MP4 et dans d’autres formats, et qui extrait le son d’une vidéo. Tout se passe sur le Mac : aucune vidéo n’est envoyée sur Internet, aucun compte n’est demandé.

**Éditeur :** LeFaucon, Alexandre Nyankoye Haomou, Guinée. **Nom :** « Faucon Convert » est provisoire et doit rester modifiable à un seul endroit du projet.

**Dans la version 1.0 :**

- Convertir une ou plusieurs vidéos, ou un dossier entier
- Compresser, découper et fusionner des vidéos
- Extraire le son, ou retirer le son d’une vidéo
- Historique, réglages et page À propos
- Interface en français, prête à être traduite en anglais

**Hors de la version 1.0 :** Windows, Mac App Store, montage avancé, sous-titres, téléchargement de vidéos depuis Internet et mise à jour automatique.

## Prérequis

Aucun Xcode n’est à installer sur le Mac. Claude Code écrit le code en ligne, GitHub compile le logiciel sur ses propres Mac, et le résultat se teste sur un Mac de 2015 sous macOS 12 Monterey.

### Pour développer

| Élément | Rôle | À faire |
| --- | --- | --- |
| Navigateur récent (Chrome ou Firefox) | Ouvrir GitHub et Claude Code | Rien si déjà installé |
| Compte GitHub gratuit | Garder le code et compiler | Créer un compte sur [github.com](https://github.com) |
| Claude Code sur le web | Écrire le code | Ouvrir [claude.ai/code](https://claude.ai/code) ; il faut un forfait [Pro, Max, Ultra ou Team](https://code.claude.com/docs/en/claude-code-on-the-web), ou Enterprise avec un accès à Claude Code |
| Application GitHub de Claude | Donner à Claude l’accès au dépôt | [Installer l’application](https://github.com/apps/claude) sur le dépôt du projet |
| Mac sous macOS 12 Monterey | Tester le logiciel | Télécharger le `.dmg` après chaque étape |

**Dépôt public ou privé.** Public : compilations gratuites et illimitées, mais tout le monde peut lire le code. Privé : code caché, environ 200 minutes de compilation Mac par mois avec le compte gratuit.

### Outils utilisés sur les Mac de GitHub

| Outil | Rôle |
| --- | --- |
| Machine `macos-26` | Compiler le logiciel et créer le `.dmg` |
| Machine `macos-26-intel` | Lancer les tests sur un processeur Intel |
| Xcode 26 | Compilateur Swift, déjà présent sur ces machines |
| XcodeGen | Créer le projet Xcode depuis `project.yml` |
| nasm, pkg-config, cmake, autoconf, automake, libtool, meson | Compiler FFmpeg et ses bibliothèques |

Le fichier `.github/workflows/build.yml` installe ces outils tout seul. Il n’y a rien à faire à la main.

Sources : [machines GitHub](https://docs.github.com/en/actions/reference/runners/github-hosted-runners), [facturation GitHub Actions](https://docs.github.com/en/billing/concepts/product-billing/github-actions), [Claude Code sur le web](https://code.claude.com/docs/en/claude-code-on-the-web), [versions de Xcode](https://developer.apple.com/support/Xcode/).

### Pour utiliser le logiciel

| Élément | Minimum |
| --- | --- |
| Système | macOS 12 Monterey |
| Processeur | Apple Silicon (M1 et suivants) ou Intel |
| Mémoire | 8 Go |
| Disque | 300 Mo pour le logiciel, plus la place des vidéos créées |
| Autre logiciel | Aucun : FFmpeg est inclus dans l’application |

## Technologies

Le logiciel est une application Mac native en Swift et SwiftUI, avec FFmpeg inclus comme moteur de conversion. Ce choix donne une application légère, au look Mac, qui se sert de la puce vidéo du Mac.

| Besoin | Technologie |
| --- | --- |
| Langage | Swift 6 |
| Interface | SwiftUI limité aux fonctions de macOS 12, avec AppKit pour compléter |
| Mise à jour des écrans | `ObservableObject` et `@Published` |
| Conversion | [FFmpeg 9.1](https://ffmpeg.org/download.html) et ffprobe, inclus dans l’application |
| Encodage H.264 et H.265 | VideoToolbox |
| Encodage AAC | AudioToolbox |
| Lecture et aperçu | AVFoundation et AVKit |
| Forme d’onde du son | FFmpeg vers PCM, puis dessin avec SwiftUI Canvas |
| Historique | Fichier JSON dans Application Support |
| Réglages | UserDefaults |
| Notifications de fin | UserNotifications |
| Tests | Swift Testing et XCUITest |
| Compilation | GitHub Actions |
| Installation | Image disque `.dmg` |

### Licence de FFmpeg

FFmpeg doit être compilé en version LGPL, sans `--enable-gpl` ni `--enable-nonfree`. Les bibliothèques libx264 et libx265 sont donc interdites : elles feraient passer l’ensemble sous licence GPL. VideoToolbox les remplace.

- Créditer FFmpeg dans la page À propos et sur la page de téléchargement
- Mettre à disposition le code source exact de FFmpeg et sa ligne de configuration
- Ne pas utiliser de binaire FFmpeg trouvé tout prêt : beaucoup sont en GPL

Source : [page juridique de FFmpeg](https://ffmpeg.org/legal.html). Cette page signale aussi que les formats comme H.264 peuvent être couverts par des brevets dans certains pays. À vérifier avec un juriste avant une vente.

## Fonctions détaillées et formats

Le fichier d’origine n’est jamais modifié ni supprimé : chaque outil crée un nouveau fichier.

**Formats acceptés en entrée :** MOV, MP4, M4V, MKV, AVI, WebM, FLV, WMV, 3GP, MPG, TS.

### Formats créés

| Format | Vidéo | Son | Usage |
| --- | --- | --- | --- |
| MP4 (par défaut) | H.264 ou H.265 | AAC | Lu partout |
| MOV | H.264 ou H.265 | AAC | Logiciels Apple |
| MKV | Copie, H.264 ou H.265 | Copie ou AAC | Archivage |
| WebM | VP9 | Opus | Sites web |
| AVI | MPEG-4 | MP3 | Anciens lecteurs |
| GIF | Palette de 256 couleurs | Aucun | Courte animation, 30 s maximum |
| MP3 | Aucune | 128, 192 ou 320 kb/s | Lu partout |
| M4A, AAC | Aucune | 128 ou 256 kb/s | Appareils Apple |
| WAV | Aucune | PCM 16 ou 24 bits | Montage |
| FLAC | Aucune | Sans perte | Archivage du son |
| OGG | Aucune | Vorbis | Format libre |

### Convertir

- Ajouter des vidéos par glisser-déposer, par le bouton, ou par « Ouvrir avec » dans le Finder
- Un dossier déposé est parcouru, sous-dossiers compris ; les fichiers non vidéo sont ignorés
- Chaque ligne montre miniature, nom, durée, résolution, taille, format de sortie et état
- États : En attente, En cours (avec pourcentage), En pause, Terminé, Échec, Annulé
- Le format choisi à droite s’applique aux vidéos sélectionnées, ou à toutes si rien n’est sélectionné
- Réglages : résolution (original, 4K, 1080p, 720p, 480p), codec, qualité, son
- L’image n’est jamais agrandie au-delà de sa taille d’origine
- L’option « Extraire aussi le son en MP3 » crée les deux fichiers

**Conversion directe.** Quand le format de sortie accepte les codecs d’origine, le logiciel copie la vidéo sans la recompresser. Il le fait seulement si résolution, codec et qualité sont restés sur « original ». Si seul le son est incompatible, il convertit uniquement le son.

### Compresser

- Trois niveaux : Légère, Équilibrée, Forte
- Ou une taille maximale à atteindre, en Mo
- Taille finale estimée affichée avant de lancer
- Si la taille demandée donnerait une image trop dégradée, le logiciel prévient et propose une résolution plus basse

### Découper

- Aperçu vidéo, frise d’images et deux poignées pour le début et la fin
- Saisie possible des temps au format `hh:mm:ss`
- Coupe rapide sans perte (proche de l’image clé) ou coupe précise (avec recompression)

### Fusionner

- Au moins deux vidéos, ordre modifiable à la souris
- Même codec, taille et cadence : assemblage direct, sans perte
- Sinon : recompression à la taille de la première vidéo, avec bandes noires si besoin

### Extraire le son

- Aperçu, forme d’onde et choix de la partie à garder
- Équilibrage du volume et fondu au début et à la fin, facultatifs
- S’il y a plusieurs pistes sonores, l’utilisateur choisit la piste
- Une vidéo sans son affiche « Cette vidéo n’a pas de son »

### Retirer le son

- Crée une copie muette, sans recompresser l’image

### Historique

- Date, fichier, opération, format, taille avant et après, état
- Actions : afficher dans le Finder, refaire, retirer de la liste, tout effacer
- Effacer l’historique ne supprime aucun fichier

### Règles de gestion

| N° | Règle |
| --- | --- |
| RG1 | Dossier de sortie par défaut : `Films/Convertis` ; `Musique/Extraits` pour le son |
| RG2 | Si le nom existe déjà, ajouter `  (2) `, `  (3) `… ; ne jamais écraser |
| RG3 | Écrire dans un fichier temporaire, puis le renommer une fois terminé |
| RG4 | En cas d’annulation ou d’échec, supprimer le fichier temporaire |
| RG5 | Vérifier l’espace disque avant de lancer ; bloquer s’il manque de la place |
| RG6 | Conversions en même temps : 1 par défaut sur Mac Intel, 2 sur Apple Silicon ; réglable de 1 à 4 |
| RG7 | L’échec d’une vidéo n’arrête pas les autres |
| RG8 | Empêcher la mise en veille du Mac pendant une conversion |
| RG9 | Demander confirmation avant de quitter si une conversion est en cours |
| RG10 | Garder la rotation, la date de création et les couleurs de la vidéo d’origine |
| RG11 | Aucune connexion réseau, aucune collecte de données |

### Messages d’erreur

| Cas | Message affiché |
| --- | --- |
| Fichier abîmé | Ce fichier est illisible ou incomplet. |
| Format inconnu | Ce format n’est pas pris en charge. |
| Disque plein | Il manque {taille} sur le disque. Libérez de la place ou changez de dossier. |
| Dossier interdit | Impossible d’écrire dans ce dossier. Choisissez-en un autre. |
| Échec de conversion | La conversion a échoué. Réessayez avec un autre codec. |

Un bouton « Détails » affiche le journal technique et permet de le copier.

## Écrans et charte graphique

Le logiciel suit le design A « Atelier » : menu à gauche, travail au centre, réglages à droite.

### Charte graphique

| Élément | Valeur |
| --- | --- |
| Bleu principal (boutons, sélection) | `#1F5FD6` |
| Bleu clair (encadrés) | `#E6EEFC` |
| Texte | `#1B1F27` |
| Texte secondaire | `#5C6473` |
| Fond du centre | `#FFFFFF` |
| Fond du menu | `#EFF2F6` |
| Fond des réglages | `#F8F9FB` |
| Bordures | `#E1E6ED`, `#C9D0DB` pour les champs |
| Succès | `#1B7340` |
| Erreur | `#B3261E` |
| Police | San Francisco, la police du système |
| Tailles | Titre 20, sous-titre 15, texte 14, détail 13, étiquette 12 |
| Arrondis | Cartes 10, boutons 8 ou 9 |
| Icônes | SF Symbols |
| Fenêtre | 1280 × 800 au départ, 1040 × 680 minimum |

### Règles d’interface

- Bouton principal bleu en bas à droite, avec l’action et le format : « Convertir en MP4 »
- Mode clair dans la version 1.0 ; couleurs centralisées pour ajouter le mode sombre plus tard
- Utilisable au clavier et avec VoiceOver
- Raccourcis : ⌘O ajouter, ⌘↩ lancer, ⌘. arrêter, ⌫ retirer de la liste, ⌘, réglages

### Page À propos

- Logo officiel LeFaucon (tête de faucon pèlerin), repris à l’identique depuis `docs/design/lefaucon-logo.svg` ; ne jamais le remplacer par l’icône de l’application
- « LeFaucon · Studio d’applications · Guinée »
- Fondateur : Alexandre Nyankoye Haomou
- Suggestions d’amélioration : alexandrehaomou999@gmail.com
- Version du logiciel, crédit FFmpeg, texte de la licence LGPL et lien vers les sources

### Maquettes

Les dix écrans sont à reproduire fidèlement. Les noms de fichiers et les paysages sont des exemples.

**Le nom de chaque écran est écrit sous son image.**

![Accueil](design/01-Accueil.png)

**Écran 1 : Accueil, sans vidéo**

![Convertir](design/02-Convertir.png)

**Écran 2 : Convertir**

![Compresser](design/03-Compresser.png)

**Écran 3 : Compresser**

![Découper](design/04-Decouper.png)

**Écran 4 : Découper**

![Fusionner](design/05-Fusionner.png)

**Écran 5 : Fusionner**

![Extraire le son](design/06-ExtraireSon.png)

**Écran 6 : Extraire le son**

![Retirer le son](design/07-RetirerSon.png)

**Écran 7 : Retirer le son**

![Historique](design/08-Historique.png)

**Écran 8 : Historique**

![Réglages](design/09-Reglages.png)

**Écran 9 : Réglages**

![À propos](design/10-APropos.png)

**Écran 10 : À propos**

## Architecture et moteur de conversion

L’interface ne parle jamais directement à FFmpeg : elle ajoute des tâches à une file, et le moteur les exécute dans des processus séparés. Si FFmpeg plante, le logiciel reste ouvert.

![Architecture](design/architecture.png)

### Organisation du code

```
FauconConvert/
├── CLAUDE.md
├── .github/workflows/         # build.yml : compilation et tests
├── project.yml               # projet Xcode (XcodeGen)
├── App/                      # démarrage, fenêtre, menus, raccourcis
├── Features/
│   ├── Convert/  Compress/  Trim/  Merge/
│   ├── ExtractAudio/  RemoveAudio/
│   └── History/  Settings/  About/
├── Core/
│   ├── Models/               # MediaFile, ConversionJob, OutputPreset
│   ├── Engine/               # FFmpegRunner, FFprobeService, CommandBuilder
│   ├── Queue/                # JobQueue (actor)
│   └── Storage/              # HistoryStore (JSON), AppSettings, OutputNamer
├── DesignSystem/             # couleurs, boutons, cartes
├── Resources/                # icône, logo, Localizable.xcstrings
├── Scripts/                  # build-ffmpeg.sh, build-app.sh, make-dmg.sh
├── Tests/                    # unitaires, intégration, interface
└── docs/                     # cahier des charges, maquettes
```

### Données principales

| Modèle | Champs |
| --- | --- |
| `MediaFile` | adresse, nom, taille, durée, largeur, hauteur, cadence, codec vidéo, pistes son, HDR, rotation |
| `ConversionJob` | identifiant, fichiers source, opération, réglages, état, progression, temps restant, fichier créé, erreur |
| `OutputPreset` | format, codec vidéo, codec son, résolution, qualité, débit son |
| `HistoryEntry` | date, opération, source, sortie, taille avant, taille après, durée, état |

### Commandes FFmpeg de référence

Les arguments sont passés un par un à `Process`, jamais dans une ligne de shell : un nom de fichier avec espaces ou accents doit fonctionner.

| Opération | Arguments |
| --- | --- |
| Conversion directe vers MP4 | `-map 0:v:0 -map 0:a? -c copy -movflags +faststart` ; ajouter `-tag:v hvc1` pour du H.265 |
| MP4 H.264 | `-c:v h264_videotoolbox -allow_sw 1 -b:v {débit} -pix_fmt yuv420p -c:a aac_at -b:a 256k -movflags +faststart` |
| MP4 H.265 | `-c:v hevc_videotoolbox -allow_sw 1 -b:v {débit} -tag:v hvc1 -c:a aac_at -b:a 256k -movflags +faststart` |
| WebM | `-c:v libvpx-vp9 -crf 32 -b:v 0 -row-mt 1 -c:a libopus -b:a 128k` |
| AVI | `-c:v mpeg4 -q:v 4 -c:a libmp3lame -b:a 192k` |
| GIF | `-vf fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse` |
| Son en MP3 | `-vn -c:a libmp3lame -b:a 320k` |
| Son en WAV, FLAC, OGG | `-vn -c:a pcm_s16le`, `-vn -c:a flac`, `-vn -c:a libvorbis -q:a 6` |
| Retirer le son | `-map 0:v:0 -c copy -an` |
| Coupe rapide | `-ss {début} -to {fin} -i {fichier} -c copy` |
| Équilibrer le volume | `-af loudnorm=I=-16:TP=-1.5:LRA=11` -ar 48000 |

Ces commandes sont un point de départ : les tests automatiques doivent les valider avec la version de FFmpeg compilée.

### Points techniques à respecter

- **Analyse :** `ffprobe -v error -print_format json -show_format -show_streams`
- **Progression :** lancer avec `-progress pipe:1 -nostats` et comparer `out_time_us` à la durée
- **Taille visée :** débit vidéo = (taille × 8 ÷ durée) − débit du son, avec 3 % de marge
- **Pause et arrêt :** `SIGSTOP` et `SIGCONT` pour la pause ; `SIGTERM`, puis `SIGKILL` après 3 secondes, pour l’arrêt
- **Vidéos HDR de l’iPhone :** garder le H.265 10 bits par défaut ; pour du H.264, convertir les couleurs avec `zscale` et `tonemap`
- **Son PCM dans un MOV :** copier l’image et convertir seulement le son en AAC
- **Concurrence :** `JobQueue` est un `actor` ; l’interface se met à jour sur `@MainActor`, dix fois par seconde au maximum

### Compatibilité avec macOS 12

La cible de compilation est `MACOSX_DEPLOYMENT_TARGET = 12.0`, pour l’application comme pour FFmpeg et ses bibliothèques.

| À ne pas utiliser | Demande | À la place |
| --- | --- | --- |
| SwiftData, `@Observable` | macOS 14 | Fichier JSON, `ObservableObject` |
| `NavigationSplitView`, `NavigationStack` | macOS 13 | `HStack` avec trois colonnes |
| `Grid`, protocole `Layout` | macOS 13 | `LazyVGrid`, `HStack`, `VStack` |
| `dropDestination`, `Transferable` | macOS 13 | `onDrop` |
| SF Symbols récents | macOS 13 et plus | Symboles de la version 3, ou icônes SVG du projet |

**Mac de 2015 :** H.264 est le codec par défaut. Le H.265 n’a pas d’encodeur matériel sur ces Mac : le logiciel essaie l’encodage logiciel, prévient que ce sera long et propose H.264 en cas d’échec. La conversion directe reste rapide, car elle ne recompresse rien.

## Installation et distribution

L’utilisateur télécharge un fichier `.dmg`, l’ouvre et glisse Faucon Convert dans Applications. Rien d’autre n’est à installer.

### Deux façons de distribuer

|  | Sans abonnement | Avec Apple Developer Program |
| --- | --- | --- |
| Prix | Gratuit | [99 USD par an](https://developer.apple.com/support/compare-memberships) |
| Sur ton propre Mac | Fonctionne | Fonctionne |
| Chez les autres | macOS bloque la première ouverture | S’ouvre après une simple confirmation |
| Signature | Locale (`codesign --sign -`) | Certificat Developer ID et validation par Apple |

Commencer sans abonnement pour les tests, puis le prendre avant de publier le logiciel.

**Première ouverture sans abonnement, sous Monterey :** dans Applications, maintenir la touche Contrôle, cliquer sur Faucon Convert, choisir Ouvrir, puis confirmer ([aide Apple](https://support.apple.com/en-asia/guide/mac-help/mh40617/12.0/mac/12.4)).

**Sous les macOS récents :** ouvrir le logiciel une fois, fermer l’alerte, puis aller dans Réglages Système › Confidentialité et sécurité et cliquer sur « Ouvrir quand même » ([aide Apple](https://support.apple.com/en-au/102445)).

### Fabriquer l’installateur

GitHub exécute ces étapes à chaque modification du code :

1. `Scripts/build-ffmpeg.sh` compile FFmpeg et ffprobe pour Apple Silicon et Intel, puis les réunit avec `lipo`. Le résultat est gardé en cache pour ne pas recommencer à chaque fois.
2. Les tests se lancent sur Apple Silicon et sur Intel.
3. `Scripts/build-app.sh` compile l’application pour les deux processeurs et place les deux programmes dans `Contents/Helpers`.
4. Le script signe d’abord ffmpeg et ffprobe, puis l’application, avec le Hardened Runtime.
5. `Scripts/make-dmg.sh` crée `FauconConvert-1.0.dmg` avec le raccourci vers Applications.
6. Le `.dmg` est ajouté aux fichiers de la compilation (Artifacts), avec des captures des écrans.
7. Avec l’abonnement Apple : envoi à Apple avec `xcrun notarytool submit --wait`, puis `xcrun stapler staple` ([guide Apple](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)). Les certificats sont rangés dans les secrets GitHub, jamais dans le code.

**Pour récupérer le logiciel :** sur GitHub, ouvrir l’onglet Actions, choisir la dernière compilation réussie, descendre à Artifacts, télécharger, décompresser et ouvrir le `.dmg`.

### Configuration de FFmpeg

```
export MACOSX_DEPLOYMENT_TARGET=12.0
./configure --disable-doc --disable-ffplay --disable-network \
  --enable-videotoolbox --enable-audiotoolbox \
  --enable-libmp3lame --enable-libvpx --enable-libopus \
  --enable-libvorbis --enable-libzimg
```

Les bibliothèques ajoutées sont liées en statique, pour que rien ne dépende de Homebrew sur le Mac de l’utilisateur. Le script contrôle ce point avec `otool -L`.

## Plan de développement, tests et recette

Claude Code avance étape par étape. À la fin de chacune, GitHub compile sans erreur, les tests passent et le `.dmg` s’essaie sur le Mac sous Monterey.

| Étape | Contenu | Terminé quand |
| --- | --- | --- |
| 1. Base | Compilation GitHub, \`.dmg\` d’essai, fenêtre, menu, couleurs, icône | Le logiciel s’ouvre sous Monterey, comme sur la maquette |
| 2. FFmpeg | Script de compilation, analyse des vidéos | Les informations d’un MOV s’affichent |
| 3. MOV vers MP4 | Conversion directe et avec recompression, progression, annulation | Un MOV d’iPhone devient un MP4 lisible |
| 4. File d’attente | Plusieurs vidéos, dossiers, pause, erreurs | Dix vidéos passent, même si une échoue |
| 5. Autres formats | MKV, WebM, AVI, MOV, GIF | Tous les formats vidéo sont testés |
| 6. Son | Extraire et retirer le son, forme d’onde | Les six formats de son sont testés |
| 7. Outils | Compresser, découper, fusionner | Les trois écrans fonctionnent |
| 8. Finition | Historique, réglages, À propos, clavier, VoiceOver | Tous les écrans suivent les maquettes |
| 9. Installation | Signature, `.dmg`, essai sur un autre Mac | Le logiciel s’installe sans autre outil |

### Tests

- **Unitaires :** commandes FFmpeg, noms de fichiers, calcul du débit, lecture de la progression
- **Intégration :** petites vidéos créées par FFmpeg (H.264, H.265, ProRes, son PCM, sans son, verticale, abîmée)
- **Interface :** ajouter, choisir un format, convertir, annuler
- **À la main :** sur le Mac de 2015, vraies vidéos d’iPhone, HDR, fichier de plus de 4 Go, noms avec accents, disque presque plein

### Critères d’acceptation de la version 1.0

- [ ] Un MOV H.264 ou H.265 devient un MP4 lu par QuickTime et VLC
- [ ] La conversion directe ne recompresse pas l’image
- [ ] Durée du fichier créé identique à l’original, à 0,1 seconde près
- [ ] Son et image restent synchronisés
- [ ] Une annulation ne laisse aucun fichier incomplet
- [ ] Le fichier d’origine reste intact dans tous les cas
- [ ] L’interface reste fluide avec 50 vidéos dans la liste
- [ ] Le logiciel s’installe et fonctionne sur un Mac de 2015 sous macOS 12, sans Xcode ni Homebrew
- [ ] `ffmpeg -version` ne contient ni `--enable-gpl` ni `--enable-nonfree`
- [ ] La page À propos affiche le logo officiel LeFaucon et le crédit FFmpeg

### À décider plus tard

- Nom définitif du logiciel
- Prise de l’abonnement Apple avant la publication
- Logiciel gratuit ou payant
