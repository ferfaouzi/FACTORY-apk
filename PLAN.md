# Plan et backlog

Priorités : P0 indispensable, P1 important, P2 ensuite.

## Phase 0, inspection : terminée
Voir [AUDIT.md](AUDIT.md).

## Phase 1, MVP Android : livrée, à valider sur un vrai téléphone
Voir [STATUS.md](STATUS.md) pour le détail testé et non testé.

- P0 : essai sur au moins un téléphone Android réel (voix, micro, galerie, partage TikTok)
- P1 : couvertures (3 propositions par vidéo)
- P1 : dictionnaire tunisien personnel et transcription latine
- P2 : import de fichiers SRT/VTT, sauvegarde et restauration des projets

## Phase 2, IA connectée
- P0 : API FastAPI, PostgreSQL, file de tâches, `docker-compose.yml`, authentification (aucun serveur n'existe encore, donc aucun fichier Compose factice)
- P0 : fournisseurs image, vidéo et voix, avec estimation et accord avant dépense
- P1 : Character Studio, budgets par jour et par vidéo, devises TND/EUR/USD

## Phase 3, TikTok officiel
- P0 : OAuth côté serveur, brouillon (`video.upload`), Share Kit
- P1 : publication directe (`video.publish`), après l'examen de TikTok
- Voir [docs/TIKTOK.md](docs/TIKTOK.md) pour les conditions

## Phase 4, automatisation
Trend Radar (sources autorisées, import CSV), calendrier, notifications, Auto Factory avec pause et arrêt.

## Phase 5, apprentissage
Statistiques saisies, importées ou fournies par TikTok, comparaisons, rapports PDF/CSV.

## Phase 6, plateformes
Windows, Web, synchronisation.
