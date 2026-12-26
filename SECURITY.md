# Sécurité

## Mesures en place
- Aucune clé API ni secret TikTok dans le code ou l'APK.
- Clé de l'IA de texte saisie par l'utilisateur et chiffrée par `flutter_secure_storage` (Android Keystore).
- HTTPS obligatoire vers le service d'IA, sauf serveur local.
- La clé n'apparaît ni dans les messages d'erreur ni dans la base.
- Fichiers importés : format vérifié par leur contenu, 500 Mo au plus, copiés sous un nom aléatoire dans le dossier privé.
- Images importées redessinées, ce qui retire leurs métadonnées, dont la position GPS. Les vidéos importées gardent les leurs, mais le MP4 exporté est réencodé.
- FFmpeg reçoit une liste d'arguments, jamais une ligne de commande assemblée.
- Sauvegarde automatique Android désactivée.

## Clés de signature
- `apps/mobile/android/app/debug.keystore` est une clé de débogage publique. Elle permet de mettre à jour l'APK debug sans perdre les projets. Ne publie jamais un APK signé avec elle.
- La clé de publication vient des variables `VF_KEYSTORE*` (voir `.env.example`) et ne doit jamais être versionnée.

## Limites
- La base SQLite n'est pas chiffrée ; elle est protégée par l'isolation d'Android.
- Aucun audit externe n'a été fait.

## Signaler un problème
Écris au propriétaire du dépôt en privé, sans ouvrir de ticket public.
