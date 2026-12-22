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

## Robot arachnide
- Modèle : `python3 tools/modeles/arachnide.py` reconstruit `assets/models/Arachnide.glb` et
  `ArachnideFiche.luau` depuis `assets/source/arachnide.glb`, puis `python3 tools/envoyer_modele.py Arachnide`
  l'envoie sur Roblox (nouvel id dans `src/shared/Assets.luau`). Toujours refaire l'envoi avec la fiche.
- `assets/source` et `assets/models` ne sont pas dans le dépôt (public ; licence du modèle à confirmer) : demander
  le fichier d'origine à l'utilisateur pour reconstruire.
- Une seule patte est modélisée : `D` et `G` sont des miroirs exacts, réutilisés 4 fois chacun.
- Animation calculée sur chaque écran (`Demarche`, `Cinematique` : purs) ; le serveur n'a que la `Racine`
  invisible. Réglages dans `Arachnide.luau`.
- Tests : `lune run dev/tests/demarche.test.luau` et `lune run dev/tests/assemblage.test.luau`.
  Aperçu animé sans Studio : voir l'en-tête de `tools/modeles/apercu.py`.
- Types : `rojo sourcemap` puis `luau-lsp analyze` avec les définitions Roblox.
