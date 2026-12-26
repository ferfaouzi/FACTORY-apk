# État du projet

Version 1.0.0 (code 1), APK debug, 26 décembre 2026.

« Testé » veut dire exécuté réellement, avec un résultat constaté. L'émulateur
est un Android 11 x86_64 sans Internet et sans accélération matérielle.

## Terminé

| Fonction | Preuve |
|---|---|
| APK debug compilé et signé avec une clé de test | Compilation, installation et mise à jour sur l'émulateur |
| Démarrage, tableau de bord, navigation | Émulateur, tests d'écran |
| Interface arabe et tunisienne de droite à gauche, français, anglais | Émulateur (tunisien), tests d'écran |
| Projets, scénario et storyboard modifiables | Émulateur, tests |
| Catégories modifiables, idées et scénarios par modèles hors ligne, score expliqué | Tests automatiques |
| Montage FFmpeg : scènes, transitions, sous-titres arabes, musique originale | Émulateur et Linux |
| Bibliothèque FFmpeg arm64 de l'APK, celle des vrais téléphones | Exemple complet monté avec un simulateur de processeur ARM, image correcte |
| Reprise d'un montage après la fermeture de l'application | Émulateur |
| Conservation des projets après arrêt forcé et mise à jour | Émulateur |
| Lecture du MP4 dans l'application | @LECTURE@ |
| Ouverture du partage Android | @PARTAGE@ |
| Exemple tunisien de 30 secondes en 720 x 1280 | MP4 produit sur Linux avec le même code de montage |

Tests automatiques : 41 réussis sur 41. `flutter analyze` : aucun problème.

### Particularité de l'émulateur

L'émulateur x86_64 sans accélération produit des couleurs fausses à l'encodage
x264. La même bibliothèque lancée sur le vrai processeur de la machine donne une
image correcte, ainsi que la version arm64. Le défaut vient donc du processeur
simulé, pas du montage. À confirmer sur un téléphone.

## En cours

Rien.

## Bloqué

- Exécution du workflow GitHub Actions : aucun dépôt GitHub n'est encore choisi.
- Publication par l'API TikTok : il faut un compte développeur, un serveur et l'examen de TikTok. Voir [docs/TIKTOK.md](docs/TIKTOK.md).

## Non testé

Ces fonctions sont codées mais n'ont pas été essayées sur un appareil :

- téléphone Android réel, donc performances réelles
- import de photos et vidéos par le sélecteur Android
- voix du téléphone et enregistrement au micro
- enregistrement dans la galerie
- export final en 720p et 1080p sur Android (l'aperçu rapide a été testé)
- réception de la vidéo par l'application TikTok
- IA de texte avec un vrai fournisseur (testée avec un serveur local simulé)

## Non réalisé

- Trois propositions de couverture par vidéo
- Images, vidéos et voix générées par IA, Character Studio
- Serveur, donc pas de `docker-compose.yml` : un fichier vide serait trompeur
- Trend Radar, calendrier, automatisation, statistiques, Windows et Web

Dans l'application, l'écran « Plus » indique ces modules comme non disponibles.

## Prochaine action

Installer l'APK sur un vrai téléphone et essayer l'exemple tunisien, une photo
importée, une voix enregistrée au micro, puis le partage vers TikTok.
