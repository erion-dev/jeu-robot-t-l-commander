# Consignes du projet

- Répondre en français, simplement.
- Le code de `src/` est la source du jeu ; Rojo le construit (versions dans `rokit.toml`).
- Envoi vers Roblox : `python3 tools/publish.py` (version enregistrée). `--publish` met en ligne :
  seulement si l'utilisateur le demande. `--dry-run` ne fait que construire.
- Cible dans `tools/roblox.json`. Ne jamais envoyer sur Moui Barley (bloqué dans `publish.py`).
- La clé est la variable `ROBLOX_API_KEY` : ne jamais l'afficher ni l'écrire dans un fichier.
- Le joueur contrôle les mouvements de son robot ; le serveur vérifie vitesse et position et décide
  seul des dégâts, des victoires et des gains.
- Le jeu doit marcher sur téléphone, PC et manette.
