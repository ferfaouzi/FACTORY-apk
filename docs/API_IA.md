# Configurer l'IA de texte

Facultatif : les idées et scénarios par modèles fonctionnent sans IA.

Dans Paramètres, remplis :

- **Adresse du service** : l'adresse de base d'un service compatible « chat completions », sans `/chat/completions`.
- **Nom du modèle** et **clé API**, donnés par le service.
- **Prix** par million de tokens, lus sur la page de tarifs du service.
- **Limite par mois** : les nouveaux appels sont bloqués une fois l'estimation atteinte.

Chaque appel demande ton accord. L'estimation dépend des prix saisis et de la consommation annoncée par le service : la facture du service fait foi. Fixe aussi une limite de dépense chez lui.

Cette connexion a été testée avec un serveur simulé, pas encore avec un vrai service.
