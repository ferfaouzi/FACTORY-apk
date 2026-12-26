# Architecture

## Vue d'ensemble

La phase 1 est une application Flutter autonome. Aucun serveur n'est nécessaire
pour créer, monter, exporter et partager une vidéo.

```
apps/mobile/lib
├── domain/      règles pures : modèles d'idées, score, scènes, sous-titres, qualité
├── data/        SQLite (Drift), import des médias, passages idée → projet, rendus
├── providers/   ContentProvider : modèles hors ligne et LLM distant ; voix du téléphone
├── render/      texte arabe, illustrations, musique, commandes FFmpeg
├── core/        état Riverpod, langues
└── ui/          thèmes, routes GoRouter, écrans
```

Les dossiers `backend/`, `packages/` et `infrastructure/` du cahier des charges
n'existent pas encore : ils seront créés avec le code qui les remplit (phase 2).

## Choix principaux

| Sujet | Choix | Raison |
|---|---|---|
| Montage | FFmpeg embarqué (`ffmpeg_kit_flutter_new_min_gpl`) | Vrai rendu H.264/AAC sur le téléphone, hors ligne |
| Sous-titres | Dessinés par Flutter en images transparentes, puis superposés | Lettres arabes liées et ordre RTL corrects, même résultat dans l'aperçu et dans la vidéo |
| Reprise | Un fichier par scène, nommé d'après l'empreinte de son contenu | Un export coupé reprend aux scènes manquantes ; une retouche ne recalcule que ce qui en dépend |
| Transitions | Jouées depuis la dernière image de la scène précédente | Mémoire constante, quelle que soit la longueur du projet |
| Musique, bruitages, illustrations | Calculés par le code de l'application | Contenus originaux, sans droits de tiers |
| IA de texte | Format « chat completions », adresse et clé saisies par l'utilisateur | Aucun fournisseur imposé, aucune clé dans l'APK |

## Chaîne de rendu

1. Chaque scène : recadrage, couleurs, mouvement, sous-titres, transition d'entrée, encodage.
2. Assemblage des scènes sans réencodage.
3. Son : voix, son des vidéos, bruitages, musique abaissée sous la voix, normalisation à -14 LUFS.
4. Écriture dans un fichier temporaire, puis renommage. Un MP4 présent est donc complet.

L'avancement affiché vient du temps réellement encodé par FFmpeg.

## Base de données

Tables présentes : settings, categories (domaines et sous-catégories), ideas (score
inclus), projects (scénario et réglages de montage inclus), scenes, media_assets,
render_jobs, quality_reports, cost_entries, audit_logs. Identifiants UUID, dates,
clés étrangères et index.

Tables reportées avec leur module : characters, trend_sources, trend_items,
social_accounts, publications, publication_attempts, analytics_snapshots,
experiments, notifications, consent_records.

Toute évolution du schéma augmentera `schemaVersion` et ajoutera une migration testée.
