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
- Modèle d'origine (`assets/source/arachnide.glb`) : créé par un proche du créateur du jeu, utilisé avec son accord.
- La tourelle et le canon sont modélisés par `tools/modeles/canon.py` ; les textures (`assets/textures/`, jeux
  Tronc et Pattes) sont peintes par `tools/modeles/peinture.py`. Retoucher la peinture seule :
  `arachnide.py --repeindre`, puis `envoyer_modele.py Arachnide` (le dépliage change avec la forme).
  L'envoi écrit aussi `assets/Surfaces.model.json` (`--textures` : textures seules).
- Caméra : `Regard.point` place le centre de l'écran au-dessus du robot vu de la caméra (vers le haut de l'image, pas vers le ciel) : le viseur n'est jamais dans le
  robot, à aucun angle ni zoom (mesuré dans `reglages.test.luau`).
- Visée : `Visee.luau` (pur) oriente la tourelle et le canon sans dépendre de la tête ; `ViseeController` gère
  la caméra (vue de derrière seulement) et le viseur ; `ViseeService` transmet la visée aux autres joueurs.
- Tête réduite en jeu (`EchelleTete`, sans refaire le modèle).
- Une seule patte est modélisée : `D` et `G` sont des miroirs exacts, réutilisés 4 fois chacun.
- Animation calculée sur chaque écran (`Demarche`, `Cinematique` : purs) ; le serveur n'a que la `Racine`
  invisible. Réglages dans `Arachnide.luau`.
- Tests (`lune run`) : `dev/tests/demarche.test.luau`, `assemblage.test.luau`, `combat.test.luau`, `gestes.test.luau`, `cartes.test.luau`,
  `murs.test.luau`, `reglages.test.luau`, `viseur.test.luau`, `menu.test.luau`, `film.test.luau`, `cinematique.test.luau`, `entree.test.luau`, `arrivee.test.luau`, `partie.test.luau`, `modes.test.luau`, `interface.test.luau`, `pilote.test.luau`, `emotes.test.luau`, `garage.test.luau`, `voyage.test.luau`, `pieces.test.luau`, `carcasse.test.luau`, `vitre.test.luau`, `chute.test.luau`, `vote.test.luau`, `surchauffe.test.luau`, `demolition.test.luau`, `geant.test.luau`, `chasse.test.luau`, `pieges.test.luau`, `capacites.test.luau`, `equilibre.test.luau`, `effets.test.luau`, `modeles.test.luau` et `appareil.test.luau`. `dev/tests/lib/load` charge un module du jeu hors de Roblox ; `lib/faux` lui donne un faux monde (corps, physique, rayons).
  Aperçu animé sans Studio : voir l'en-tête de `tools/modeles/apercu.py`.
- Types : `rojo sourcemap` puis `luau-lsp analyze` avec les définitions Roblox.

## Cartes
- Un hangar (`Hangar`, où l'on arrive à pied) et onze arènes : `Arene`, `Casse`, `Fonderie`, `Entrepot` (sous-sol de béton sans fin, création originale), `Abysses` (base au fond de l'océan),
  `Niveau0` (bureaux jaunes sans fin, création originale), `Banquise` (brise-glace pris dans la glace), `Gare` (métro abandonné),
  `Usine` (on y fabrique les robots), `Tempete` (plateforme en mer, la nuit, sous l'orage) et `Lune` (base lunaire). Une carte = un module de `src/shared/Cartes/`
  écrit avec `Plan` (pur) : blocs, pièces du décor, robots géants, lampes, départs, places de pilotes, largages d'armes, ambiance. L'ajouter
  aussi dans `Liste` et, pour y aller, donner un portail au hangar.
- Taille : arènes doublées deux fois à la demande de l'utilisateur, 135 000 studs² où marcher ou plus. Les éléments doivent grandir avec elles, sinon ils semblent trop petits.
- Portails du hangar : `PORTAILS` dans `Hangar.luau`, en arc au fond. Celui du milieu, bleu et plus grand, n'a pas de `Vers` : le traverser ouvre le menu des modes (`MenuController.guetter`).
  `Plan.traverse` dit si l'on a passé un portail, pour le serveur comme pour l'écran.
- `Carte.Enclos` : là où un robot peut être (cercle ou rectangle). `Plan.dedans` et `Plan.ramener` s'en servent partout : écran, `RobotService`, `CarteService`,
  objets. Les barrières invisibles sont dans `workspace.Barrieres.<carte>` : elles arrêtent les corps, pas les tirs. Le test vérifie que l'enceinte n'a aucun trou.
- Murs : `Murs` (pur, exact) connaît tous les blocs et le contour d'une carte. Tout ce qui bouge passe par lui (`Conduite`, IA, dash à pied, contrôle du serveur) : `aller` (jusqu'où, sans
  jamais traverser), `degager` (sortir d'un mur), `libre`. Ne jamais se fier à `Blockcast` pour ça : il ignore un mur qu'on touche déjà, et on sortait de la carte.
  `murs.test.luau` lance des centaines de dashs et de parties du vrai code dans chaque carte ; à relancer dès qu'on touche au mouvement ou à une carte, avec plusieurs tirages (3e argument) : les
  cas rares ne sortent qu'une fois sur des milliers. Deux règles en viennent : un corps bien placé ne prend jamais une sortie plus lointaine que son pas (elle est de l'autre côté du mur), et un
  robot qui retombe entre deux murs trop proches reste posé dessus (`Conduite`).
- Particularités (demande de l'utilisateur : une par arène, dite dans le vote et à l'arrivée par `Texte`). Règles dans `Cartes/Pieges` (pur, le même calcul pour le serveur, la conduite et les écrans) :
  tremplins (Arene), barils qui explosent (Casse), lave qui brûle (Fonderie), panne de courant (Entrepot), eau (Abysses), passages d'un mur à l'autre (Niveau0), glace (Banquise, `Glisse`), métro
  (Gare, `Train`), tapis qui emportent et presses qui écrasent (Usine, `Tapis`, `Presses`), foudre annoncée par un cercle au sol (Tempete, `Foudre`), presque pas de pesanteur (Lune, `Turbo.Lune`, `Combat.ChuteLune`). `PiegeService` décide des dégâts, `PiegesController`, `TrainController` et `EffetsCarte` montrent. Panne, train, tapis et presses suivent l'heure du serveur. Les robots IA évitent la lave, la voie,
  les presses et les cercles de la foudre (`Pieges.ecart`). Un piège prévient toujours, et ne tue pas d'un coup un robot intact.
  Nouvelle arène : lui en donner une, son portail (`PORTAILS`), sa photo (`Habillage.ARENES`, `tools/interface.py --photos`) et, si besoin, son lot de pièces (`usine.py`, `tempete.py`, `lune.py`). `pieges.test`.
- `CielCarte` (client) : ce qu'il y a au-delà d'une carte. `Ciel` « Etoiles » (ciel noir, `Terre`) ou « Orage » (nuages bas, éclairs au loin, tonnerre), `Mer` (eau du terrain, dessinée sur cet écran seulement). Ailleurs, le ciel
  ordinaire revient seul. Images : `tools/effets.py`.
- Un muret invisible (`Plan.barriere`) ne compte pas pour `Relief` : une enceinte a aussi besoin d'un vrai bloc d'au moins 2 studs d'épais. Au plus 620 000 triangles par carte ; un robot géant du décor en vaut 40 000.
- `Toits` : deux hauteurs de plafond (Entrepot, Niveau0). Choix de l'utilisateur : le haut plafond seulement en combat de boss, bas le reste du temps (`Plan.lever`, attribut `Leve`, `DecorController`).
- `Sol` (Neige, Terre, Eau, Moquette, Flaque, Poudre) : couleur de la poussière et bruit des pas. `Ambiance.Echo` : écho du lieu (`SonController.ambiance`) ; `Ambiance.Rayons` : rayons du soleil.
- `Eau` : carte sous l'eau (`Turbo.Eau` : sauts plus hauts et chutes plus lentes ; lumière, reflets et bulles par `DecorController.noyer`). Décor des abysses : `tools/modeles/abysse.py`, puis
  `envoyer_modele.py Abysse`. Ce qui nage (baleine, poissons) et leurs queues : `Cartes/Nage.luau` (pur). Dans `Plan`, une « Queue » se pose juste après son corps.
- `Carte.Zone` : centre du cercle à tenir (mode Roi de la zone), libre sur 10 studs. Il faut au moins 12 places pour poser des robots (départs et largages). Vérifié par `partie.test`.
- `Plafond` : carte fermée (les armes tombent de plus bas). Lampe `Tube`, `Clignote` : tube lumineux, en fin de vie ; un tube haut éclaire jusqu'au sol grâce à `DESCENTE`
  (`DecorController` : Roblox n'éclaire pas à plus de 60 studs), et ne tombe jamais avec le décor ; `Bloc.Reflet` : flaque ; `Ambiance.Son` : bruit de fond (un nom de `Sons`).
- Hauteurs (testées) : un robot passe par-dessus jusqu'à 2,6 studs (`Plan.Marche`) ; un abri fait 4,6 ou plus (`Plan.Couvert`) ; rien entre les deux.
- `CarteService` (serveur) construit tout dans `workspace.Arene.<carte>`, à 3000 studs l'une de l'autre, et déplace les joueurs (attribut `Carte`
  du joueur et des robots ; portails, événement `RetourHangar`). Un robot n'existe que dans une arène. Les pièces du décor y sont des boîtes
  invisibles (`Contour`) ; `DecorController` pose les vraies formes, lampes, ciel et portails sur chaque écran, seulement pour la carte où l'on est.
- Chargement (l'utilisateur a vu deux robots mélangés, des customisations très lentes et des cartes réduites à leur sol : la version 0.34.0 attendait 15 s, à chaque robot et à
  chaque décor, un modèle qui n'arrivait pas). Règles :
  - Personne n'attend un modèle 3D avec `WaitForChild` : toujours `Modeles` (client). `Modeles.la` n'attend jamais ; `attendre` compte une seule fois pour toute la partie ; `guetter`
    refait le robot ou le décor quand le modèle arrive en retard ; `telecharger` va chercher formes et peintures d'avance (le garage dès que le hangar est ouvert, une carte dès le vote).
  - `AnimationController.rhabiller` : l'ancien robot reste entier jusqu'à ce que le neuf soit prêt, puis l'un remplace l'autre dans la même image ; seul le dernier clic compte.
  - `ModeleService` charge en premier, réessaie toujours, annonce `Absent` après trois échecs, et retrouve par sa place une pièce mal nommée (`Assemblage.apparier`). Dans un GLB, chaque
    forme porte le nom de sa pièce (`envoyer_modele.py` y veille).
  - On n'ouvre une carte qu'une fois son décor téléchargé, derrière l'écran de chargement (`src/premier/Ecran`, dans ReplicatedFirst : montré avant tout le reste ; ses mots n'apparaissent
    qu'après 0,35 s) ; 25 s au plus au lancement, 12 s en voyage.
  - Peintures : 2048 points seulement pour l'arachnide et les décors, 1024 ailleurs et pour tous les reliefs (`envoyer_modele.py` les réduit).
  - Tests : `modeles.test` (noms changés, pièce perdue, pannes), `voyage.test` (modèle en retard, absent, lent), `geant.test echange` (changer de robot : une seule image à chaque instant).
- Écran du voyage : court (0,6 s au plus quand tout est là, `voyage.test`). `DecorController` construit le décor d'avance et par petits paquets (`preparer` : dès qu'on lance une partie ou qu'on approche d'un
  portail), et l'écran se rouvre dès qu'on est arrivé (`Liste.dessus`, qui suit la taille de la carte : jamais de distance écrite en dur). Un décor en panne ne laisse jamais l'écran noir.
- `Relief` (pur) : où l'on peut marcher et par où passer ; le robot IA s'en sert (un par arène, `Niveau_<carte>`), le test aussi.
- Décor : `python3 tools/modeles/decor.py` (`--formes image.png` : sans textures, rapide) puis `envoyer_modele.py Decor`. Les géants de la fonderie : `tools/modeles/forge.py`, puis
  `envoyer_modele.py Forge` (chargés seulement dans une carte qui s'en sert). Métal en fusion : `Plan.canal` (rigole), `Plan.chute` (coulée), `c.Gerbes` (étincelles ; `Coup` : au choc du pilon). Matières qui se répètent :
  `tools/matieres.py` puis `envoyer_modele.py --matieres` (donne `assets/variantes`, teintées par la couleur des blocs).
- Lune : trois jeux de textures (`Lune_Roche`, `Lune_Base`, `Lune_Engins`), un par sorte de pièces : la fiche dit lequel (`Jeu`), `ModeleService` le suit. `decor.elaguer` retire les faces cachées avant de peindre.
  Marques au sol (traces de roues, pas, poussière, suie, rais des cratères) : `Plan.marque`, un Decal sur une plaque invisible, sans collision. Cuisson complète : une dizaine de minutes, à lancer en arrière-plan.
- Aperçu sans Studio : `lune run dev/tests/cartes.test.luau cartes.json` puis `tools/modeles/apercu_carte.py`.

## Paramètres
- Liste, limites et valeurs de départ : `src/shared/Reglages/Preferences.luau` (pur, testé). `PreferencesService` les valide et les garde (DataStore
  `Preferences_v1`) ; `PreferencesController` les donne aux autres (`valeurs`, `surChangement`) ; `ReglagesController` est le menu (P, engrenage).
- Une action du jeu se branche avec `PreferencesController.lier("Action", ...)`, jamais directement sur une touche, et le nom de sa touche à l'écran vient
  de `indice` ou `nomDe`. Nouvelle action : l'ajouter dans `Preferences.Actions`. Menu ou film ouvert : `bloquer(nom, oui)`.
  Les touches sont nommées par leur place sur un clavier QWERTY : la touche A d'un clavier français est `Q`. Changer une touche de départ : prévoir les réglages déjà
  gardés (`DEPLACEES`), sinon les anciens joueurs ne la reçoivent jamais.
- Tous les sons passent par `SonController` (groupe `PreferencesController.sons()`, volume). Sensibilité du stick et du doigt : `Regard`.
- Viseur : `Viseur` (pur, testé) donne le dessin de chaque forme, le code à partager (`MR1...`), le hasard et la lecture d'un lien d'image ; `Reticule` le montre, en jeu
  et dans le menu. Nouvelle forme, couleur ou option : toujours à la fin des listes (`Formes`, `Couleurs`, `ORDRE`), sinon les codes déjà donnés changent de sens.
  Trois viseurs gardés par joueur (`ViseursGardes`), modèles tout faits, couleur sur un ennemi, halo, contour, pulsation, recul.
  Image d'un joueur : montrée par `rbxthumb` (un décal ne marche pas avec `rbxassetid`), vérifiée par `mettreImage`, vue par lui seul ; un point la remplace tant qu'elle n'est
  pas là. Galerie : `tools/viseurs.py` puis `envoyer_modele.py --viseurs`.
- Menu sans Studio : `dev/tests/menu.test.luau` fait tourner le vrai code sur un faux écran (`lib/ecran`) et appuie sur tout ; image avec `tools/apercu_menu.py`.
- À pied : `MarcheController` (course, dash, traînée de tous les joueurs qui dashent). `CarteService` suit le trajet entre deux regards : un dash ne saute pas un portail.

## Pilote
- Dans une arène, on est dans son robot (attribut `Poste` : siège et manches de `modifs.py`), et on ne le quitte que détruit. `PosteController` assoit le personnage de chaque joueur
  sur chaque écran (`Pilote.asseoir`, pur : mains sur les manches, quel que soit le corps) ; le serveur, lui, le garde ancré au bord. La télécommande ne sert plus qu'à la cinématique.
- Vitre (`Combat.Vitre`, attribut `Vitre` du robot, pièces `Vitre_*` de `modifs.py`) : elle entoure le pilote et se vise comme une patte. Cassée, tout ce qui touche à cet endroit tue le
  pilote dans son robot, et une pince vide l'en sort ; le robot reste là, vide. La salve qui la casse ne tue pas (`Repit`). Demande de
  l'utilisateur : elle ne doit pas casser facilement (huit coups de pince dans le dos, trois salves de laser, quel que soit le canon). `vitre.test`.
- Robot détruit : le pilote en est éjecté et marche dans l'arène, sans courir ; son dash y revient toutes les 5 s seulement, sinon il serait irrattrapable (`PiloteService`, attributs en tête du
  fichier). N'importe quelle pince peut l'attraper, le balancer et le lancer sans le blesser ; il peut se débattre. `SortieController` : notre écran donne seulement sa vitesse à notre corps.
- Choix de l'utilisateur : son robot neuf ne vient que quand le robot qui l'a fait sortir (attribut `Chasseur`, un nom qui survit à ses robots) l'a tué, d'un seul coup, de n'importe quelle
  façon dont un robot blesse : aussi piétiné par un robot qui marche (`Pilote.Pietine`), ou lancé trop fort contre quelque chose (`Pilote.Fracasse`). Toute nouvelle attaque doit donc appeler `PiloteService.faucher` (dans `CombatService` : `ligne`, `souffler`). Si plus personne ne peut le tuer (chasseur détruit
  ou parti, robot détruit tout seul), le robot neuf vient en 8 s. Modes à une vie : 30 s à pied au plus, puis il regarde. Un robot IA chasse sa victime, en courant même au niveau facile.
- Chute et mort : `ChuteController` remplace le corps, sur chaque écran, par un double articulé (`Film/Poupee`, pur ; `Double`) que la physique fait tomber ; mort, il reste au sol. Le vrai
  personnage est caché et le suit. `Sang` : gouttes, taches et flaque, dessinées et sans gore ; réglage « Sang quand un joueur est tué ». Roblox demande de déclarer le sang dans le questionnaire
  de l'expérience (Maturity & Compliance) : à refaire si le sang change. `chute.test`.
- Carcasse : à pied, près d'une épave, G (croix bas ; PILOTER au doigt) la remet en marche (`RobotService`, événement `Carcasse`) : mêmes pièces, mêmes couleurs, au moins 4 pattes (reprises
  autour s'il en manque), peu de vie et pas de bouclier (`Combat.Carcasse`), la sienne seulement 7 s après en être sorti (`Sienne`), attribut `Carcasse`, elle fume. Détruite, elle explose pour de bon et ne rapporte ni point ni série. C'est aussi la seule façon de
  revenir dans un mode à une vie (`Pietons` dans `Modes.juger`). L'épave d'un pilote encore à pied ne disparaît pas toute seule. Les robots IA n'en prennent pas.
- Tests : `pilote.test` (poses, mains, pince), `partie.test Pilotes <carte>` (éjections, prises, lancers et émotes par les vrais services), `carcasse.test` (qui tue, comment, quand
  vient le robot neuf, la carcasse), `chasse.test <carte>` (chaque niveau de robot IA rattrape un fuyard).

## Modifications, couleurs et garage
- `Modifs` (pur) : ce qu'on monte (outil de chaque bras, canon, turbos, blindage), ce que ça change, et les couleurs (coque, mécanique, lumières). Chaque pièce a un plus et un moins ;
  tout est gratuit. Le choix est un texte (`ecrire`, `lire` : toujours valide) dans l'attribut `Equipement` du robot ; l'outil de chaque patte est dans `Outils`, car une patte arrachée
  garde le sien. Une patte reprise à un autre robot reste exactement la sienne : outil, blindage, couleurs (attribut `Patte<i>` : l'équipement d'où elle vient ; `pieces.test`). Un outil ne saisit rien : sans pince, on n'arrache pas. Nouvelle pièce : à la fin des listes, avec sa forme dans `modifs.py`, son icône et son texte.
- Formes : `python3 tools/modeles/modifs.py` puis `envoyer_modele.py Modifs`. `RobotPieces` les monte. Les couleurs multiplient une peinture sans teinte (textures `_Nue`) ;
  les métallisées (`Teinte.Metal` : or, bronze...) une peinture polie (`_Chrome`, `peintures.py`, `envoyer_modele.py --chromes`). Le noir est un vrai noir (7, 7, 9).
- Trois robots (`Modifs.Chassis`, emplacement « Robot » du garage), même squelette et même DA : l'arachnide lance un filet, le scorpion un harpon, le crabe ferme sa carapace (`Capacites`, pur ;
  `CapaciteService` ; `CapaciteController` ; touche R, R3, SPÉCIAL au doigt). Formes : `python3 tools/modeles/chassis.py` (long : en tâche de fond) puis `envoyer_modele.py Chassis`. `capacites.test`.
  Équilibre : `equilibre.test Chassis Scorpion Crabe 24 4` ; aucun ne doit gagner plus de deux duels sur trois. Pareil pour les canons.
- Canons à balles : Autocanon, Pompe, Precision (`Balles` dans `Modifs.Canons`) ; les autres tirent au laser. Couleur des tirs : zone `Laser` des couleurs (« Tirs » au garage), pour le laser comme pour
  les traçantes ; elle suit partout par `EffetsController.teinte`.
- Métallisées : l'utilisateur les trouvait ternes. Les reflets sont peints dans la texture `_Chrome`, et `EclatController` promène une petite lampe entre la caméra et le robot : Roblox éclaire mal le métal
  dans une carte fermée.
- Garage : dans le hangar, à gauche (`Carte.Garage` : plateau et plaque au sol). `GarageController` montre sur chaque écran le robot de son joueur (modèle local `RobotGarage`, attributs
  `Film` et `Socle`), l'ouvre quand on marche sur la plaque ou par le bouton du haut, et garde le choix dans la préférence `Robot`. Il sert au prochain robot. Les robots IA en tirent
  un au hasard. `garage.test` appuie sur tout.

## Émotes
- `Emotes` (pur) : poses des robots, calculées ; à pied, celles de Roblox. Roue (V, Y à la manette, bouton du haut) : `EmoteController`. `EmoteService` les donne aux autres et les arrête dès
  que le robot bouge, agit ou est touché. Un robot IA fête une destruction. `emotes.test` : chaque pince arrive où elle doit, rien n'entre dans le sol, aucun saut.

## Interface
- Tout l'écran a la DA du robot, en net : acier sombre uni, coins coupés, traits fins orange ; plus de boulons ni de bandes rayées (« plus beau, plus clean »). `Habillage` (client) est le seul endroit
  qui connaît les couleurs, les polices (Rajdhani pour les titres, Barlow pour le reste, `grossir` règle la taille de chacune ; Gotham n'existe plus chez Roblox), les traits (`filet`), l'ouverture d'un menu
  (`surgir`), le bruit des boutons (`Bruit`), les plaques, boutons, jauges et icônes. Nouvel écran : passer par lui, jamais de
  `Frame` ou de bouton nu.
- Images : `python3 tools/interface.py` dessine `assets/interface/` (`--photos dossier` : vignettes des arènes), puis `envoyer_modele.py --interface [noms]`. `Schema` vient de
  `tools/modeles/apercu.py --schema`.
- Boutons du haut : leur place est dans `Habillage.Rangee` (`ranger`), sinon deux menus posent leurs boutons au même endroit. Écran tactile : `Habillage.doigt` donne la taille des
  boutons de droite et la place libre entre les pouces. Texte de longueur variable : `Habillage.ajuster`.
- `Annonce` : nom de la carte à l'arrivée, 2 s puis plus rien. Dans Roblox, rendre un texte transparent n'efface pas son contour (`UIStroke`) : tout passe par un `CanvasGroup`.
- `interface.test.luau` pose l'écran de combat sur PC, petit téléphone, téléphone et tablette : rien ne se recouvre ni ne dépasse. Image : `tools/apercu_menu.py`.

## Cinématique d'ouverture
- Scénario : `src/shared/Film/Ouverture.luau` (pur) dit pour chaque instant la caméra, le robot, le pilote, la télécommande, les lumières, les pauses où le
  joueur appuie (`Pauses`) et ce qui se déclenche (`Evenements`). Pose du personnage : `Posture` (tous les avatars R15, R6 simplifié).
- Première pause : l'écran d'accueil (« Appuie sur n'importe quelle touche »), seulement à l'arrivée dans le jeu. À chaque pause, n'importe quelle touche avance ; seul le bouton
  PASSER (en bas à droite ; B à la manette) saute tout.
- Cheveux et chapeaux : `Attaches.porter` (pur) trouve où tient un accessoire, soudé ou fixé par des contraintes (personnages récents). Ne jamais en supprimer un parce qu'on ne
  reconnaît pas sa fixation. `cinematique.test.luau` joue tout le film avec le vrai code sur un faux écran.
- `FilmController` la joue sur un seul écran, à l'arrivée au hangar (`DecorController.surArrivee`) ou depuis les paramètres, puis remet tout en place
  (`Plateau.jouer`). Le robot du film passe par `AnimationController.film` ; attribut `Film` sur son modèle.
- Télécommande : `tools/modeles/telecommande.py` puis `envoyer_modele.py Telecommande`.
- Aperçu sans Studio : en-têtes de `tools/modeles/apercu_carte.py` (`--film`) et `tools/modeles/apercu_film.py` (vidéo muette).

## Entrée du robot dans une arène
- Chaque fois qu'un joueur arrive dans une arène (jamais quand son robot est refait sur place : détruit, nouvelle manche), il tombe du ciel, s'écrase, se réveille, et la caméra finit sur la vue de jeu. Scénario pur :
  `src/shared/Film/Entree.luau` ; il cherche tout seul le côté et la distance où aucun mur ne gêne la caméra. `EntreeController` le montre, sur l'écran du pilote seulement.
- Serveur : `RobotService.entrer` met l'attribut `Entree` sur le joueur et gèle son robot, protégé, jusqu'à l'événement `Entree` ou 20 s. Une partie en attente l'attend, 20 s au plus (`PartieService`).
- L'image du robot suit une autre pièce pendant la scène (`AnimationController.detacher`) ; le vrai robot ne bouge pas. Réglage « Cinématiques » : non, pas de scène.
- `Plateau` : ce que partagent les deux scènes filmées (écran, PASSER, tout cacher puis tout remettre, caméra qui tremble, projecteurs). Une nouvelle scène passe par `Plateau.jouer`.
- Tests : `entree.test` (caméra, à chaque départ de chaque arène ; images pour `apercu_carte.py --film`), `arrivee.test` (vrai serveur et vrai écran, avec des doublures).

## Modes de jeu
- Règles pures dans `src/shared/Modes.luau` : combat libre, duel, équipes, battle royale, roi de la zone, chacun pour soi, combat de boss, survie. Nouveau mode : l'ajouter à `Modes.Liste`, à `Modes.juger`, et
  à `PartieVue` pour ce que dit l'écran ; le menu et les tests le prennent tout seuls.
- Vote par cycle, un pour tout le serveur : `Vote` (pur : choix, dépouillement), `VoteService` (compte, lance la partie, fiche `ReplicatedStorage.Scrutin`), `VoteController` (la barre du bas de l'écran).
  Le mode, puis l'arène parmi six tirées d'un paquet (toutes passent avant qu'une revienne), puis la partie, et on recommence tout seul (`Vote.Duree`). Personne ne vote : le cycle repart sans rien lancer.
  Demandes de l'utilisateur : la barre est en bas et se clique (chiffres au clavier aussi) ; jamais obligé de jouer (personne n'est déplacé) ; on rejoint d'un clic à tout moment, même sans avoir voté,
  sauf si le mode ne s'y prête pas (`Modes.arrivee` : battle royale lancé, duel entre deux joueurs) ; aucun robot IA si le vote n'en veut pas (`Niveau` 0). Seule la survie a toujours ses vagues.
  En combat, la barre se réduit à une pastille. `vote.test` joue des cycles entiers.
- `PartieService` (serveur) mène une partie par arène : attente, compte à rebours, jeu, pause, fin. Il choisit les camps, les places et le gagnant. Avec des robots IA, ils prennent les places
  vides et la rendent à un joueur qui arrive ; sans eux, la partie attend un adversaire (attribut `Manque`), et s'arrête s'il n'y en a plus. Qui arrive joue tout de suite si `Modes.entre` le
  permet, sinon à la manche ou à la vague suivante. Il écrit tout dans la fiche `ReplicatedStorage.Parties.<carte>` (attributs, liste en tête du fichier) ; les joueurs demandent par l'événement `Partie`.
  Il passe par `RobotService.arbitrer` (qui a droit à un robot, où, dans quel camp), `CombatService.surDestruction` et `IAService.guider` (où vont les robots IA).
- Attributs d'un robot : `Equipe` (0 : seul contre tous ; pas de dégâts entre alliés, `CombatService.ennemis`), `Gele` (compte à rebours, ou scène d'entrée : ni marche, ni coup, ni tir).
- Écran : `PartieVue` (pur) dit quoi montrer, `PartieController` l'affiche (scores, compte à rebours, résultat, caméra sur un autre robot quand on n'en a plus), `ZoneController` dessine le mur
  du battle royale et le cercle à tenir, `MenuController` est le menu du combat libre (arène et robot IA, sans attendre de partie). Bleu : avec nous ; rouge : contre nous (`PartieController.couleur`).
- Tests : `partie.test` joue des parties entières avec les vrais services sur un faux serveur (`lib/serveur` : temps, robots, rayons), un joueur qui se bat et des robots IA ;
  `lune run dev/tests/partie.test.luau <Mode> <Carte> <joueurs> <graine> <niveau IA, 0 sans>`, à relancer dès qu'on touche au combat, à l'IA ou aux modes. `modes.test` appuie sur tout le menu et lit les scores.

## Combat de boss
- Demande de l'utilisateur : un joueur tiré au sort (jamais un robot IA ; pas deux fois de suite dès trois joueurs) devient un robot géant contre cinq autres, et casse les éléments du décor sauf
  le sol. Il gagne après deux destructions par adversaire, ou s'il est debout à la fin du temps ; les autres gagnent en le détruisant. Règles et réglages : `Modes` (`butBoss`, `resistance`,
  `tirerBoss`) et `Taille` (pur : tout ce que change la taille). Équilibre mesuré avec `partie.test Boss <Carte> 1 <graine> <niveau>` : contre les robots IA
  extrêmes il gagne environ trois fois sur cinq, contre les autres presque toujours. Tout changement de sa force se remesure sur une douzaine de parties.
- Il enrage (`Taille.Geant.Rage`, attribut `Rage`) quand sa tête ou son corps est bas, jusqu'à la fin : plus rapide, plus fort, coups plus serrés. Aucun message : ses yeux, sa fumée, un rugissement et sa
  barre de vie le montrent. Il piétine ceux qui restent sous lui (`Taille.Geant.Pietine`).
- Son armure (demande : « plus intimidant ») : `python3 tools/modeles/boss.py` puis `envoyer_modele.py Boss` ; montée par `RobotPieces` quand `Taille` > 1 (`Modifs.Armure`). Elle a sa propre peinture, noire,
  et les couleurs du joueur ne la teintent pas (`Modifs.geant`) ; il garde ses outils et son canon. La vitre du pilote reste visible de dos : c'est là qu'on le vise. Ses lames montent plus haut que
  la vitre : `Regard.Crete` garde le viseur au-dessus (`reglages.test`). Feu, cheminées et cri : `EffetsController.brasier`, `attiser`, `rugir`.
- Attribut `Taille` d'un robot (absent : 1). Toute distance mesurée depuis un robot se multiplie par elle (`Taille.portee`, `Taille.ecart`) : nouvelle attaque ou nouvel effet, y penser. Le géant n'arrache
  et ne ramasse rien, et on ne lui arrache pas les pattes. À l'écran, `AnimationController` le calcule à taille normale dans un monde rétréci (`lieu`, `grand`, `petit`) ; il grandit devant tous (`pousser`).
- Décor : `Demolition` (pur) range chaque carte en éléments, avec les mêmes numéros sur le serveur et les écrans. Tiennent toujours : sol, marches, enceinte, gradins et plafonds, sinon on sort de la
  carte. `DemolitionService` décide (attribut `Casse` de `workspace.Arene.<carte>`, événement `CasseVue`), `EboulementController` fait tomber les morceaux et rend transparent, chez le géant seulement,
  ce qui se met entre sa caméra et lui. Un bloc cassé (`Bloc.Casse`) n'arrête plus personne dans `Murs` ; tout revient au début et à la fin d'une partie. Seul le géant casse, et seulement dans ce mode.
- Écran : la vie du géant est sous les scores (`PartieVue.Boss`, `PartieController.dessous` : où commence la suite).
- Tests : `demolition.test [carte]` (ce qui casse, ce qui tient, le géant ne sort jamais), `geant.test [carte]` (son image, son armure, sa rage, ses coups, les éboulements, la transparence), `partie.test Boss`.

## Combat
- Règles pures et testées dans `src/shared/Robots/` : `Combat` (dégâts, cadence, tirs valides), `Equilibre` (appuis,
  pattes perdues), `Conduite` (déplacement, joueurs et IA), `Cerveau` (décisions de l'IA).
- `CombatService` est le seul à changer la vie, les pattes et l'équilibre ; l'état passe par les attributs du
  robot (Tete, Corps, Pattes, PattesPourcent, Equilibre, Chute, Bloque, Protege, Detruit). Les écrans ne font que demander et montrer.
- Seule la tête cassée détruit le robot. Moins de pattes = plus lent ; il rampe tant qu'il lui en reste une.
- Bouclier : il s'use en bloquant et se recharge baissé (`Combat.Bouclier`, `CombatService.pare`, attributs `Bouclier`, `BouclierCasse`). Vidé, il se brise :
  le robot est sonné (`Etourdi` : ni marche, ni coup, ni tir) puis attend qu'il se recharge. Barre sous le viseur, dans `EtatRobot` et au-dessus des autres robots.
- Coup : la partie touchée dépend de la hauteur regardée (`Combat.zone`). Garde (F, L1) : `Combat.pare`, toute la moitié avant, et aussi le dessus quand on regarde vers le haut (`Combat.gardeHaute`).
- Écran : `EtatRobot` (pourcentages), `VisionController` (vue troublée, bords rouges près d'une grenade), `EffetsController` (effets), `AideController`
  (touches : liste à droite, H pour la cacher, et ce qu'on peut faire tout de suite). Choix de l'utilisateur : aucun message sur ce qui
  vient de se passer (patte perdue, coup bloqué...) ; seule la série en affiche.
- Pinces : `Combat.bras` choisit la patte qui agit ; `Demarche` reçoit les gestes (`Bras`) ; un coup est jugé au
  moment où il touche (`CombatService.porterCoup`, après `Contact`) ; `GesteVu` montre le geste, `CoupVu` la touche. Arracher (maintenir E, X) : l'attribut `Tend` garde la pince ouverte devant ; `Equilibre.saisissable` dit la
  patte touchée ; la prise dure `DureePrise` et échoue si on lâche ou si la cible s'éloigne. Chaque pince a un
  poignet (`Poignet`, modélisé dans `arachnide.py`) et deux mâchoires qui tournent sur ses charnières (`_Int`, `_Ext`,
  `Cinematique.machoire`, `Arachnide.Machoire.Charniere` = `CHARNIERE` du script) : rien ne doit flotter. Le tir est volontairement rare.
- Pattes arrachées : des objets jugés par le serveur (`MembreService`, règles dans `Membre`), une fiche par patte dans
  `workspace.Membres` ; `MembreController` les dessine. Patte en main : appui bref = massue, maintenir puis lâcher = lancer.
  La pince ouverte ramasse celles du sol. Elle finit par se briser.
- Armes au sol (épée, marteau, hache) : règles dans `Armes`, formes et textures par `tools/modeles/armes.py` (puis
  `envoyer_modele.py Armes`) ; elles sont rares (`Delai`). `MembreService` les fait tomber
  du ciel et les traite comme des pattes. Mouvements des trois coups de chaque arme : `Gestes` (pur, testé). Le troisième coup est propre à
  l'arme : croissant de plasma (`Plasma`), séisme qui renverse (`Seisme`), tourbillon qui coupe une patte (`Tourbillon`). Série : attribut `Eliminations`, remis à zéro avec le robot ; toutes les 3, une grenade
  (T, croix haut ; `Combat.Grenade`, `CombatService.sauter`). Elle se colle à ce qu'elle
  touche (`MembreService.coller`, état `Colle`), suit le robot touché, saute après `Colle` secondes et épargne son lanceur.
- Élan (`CombatService.elancer`) : il percute le robot devant (`Combat.Charge`) ; en tenant une patte (attribut `Tient`), il
  part en arrière et l'arrache d'un coup (`Combat.Dechirure`).
- Surchauffe (`Combat.Surchauffe`, attributs `Chaleur` et `Surchauffe`) : coups et lasers chauffent le robot ; dix coups sans s'arrêter, et il ne frappe ni ne tire plus pendant deux secondes
  environ. Demande de l'utilisateur : empêcher le spam sans handicaper. Tout le reste marche (bouger, bloquer, saisir, lancer, dash), une pause d'une seconde entre deux séries suffit à ne jamais
  surchauffer, et une attaque partie va au bout. Les robots IA y sont soumis aussi. Jauge « Chaleur » en bas (`Habillage.jauges`), vapeur et voyants rouges au canon. `surchauffe.test`.
- Touches citées ici : celles de départ, le joueur peut les changer.
- Le canon du joueur suit la souris sans retard (`Visee.avancer`, `direct`) et garde toujours le lacet de la caméra.
- Pas de réparation. On se remet une patte arrachée, à soi ou à un autre, telle quelle (G, croix bas) : `CombatService.remettre`, celle qu'on tient ou une au sol
  tout près (`Combat.Remise`), à la place vide la plus utile (`Equilibre.placeVide`).
- Robot détruit : il reste entier. Une à trois pattes tombent, le reste devient un objet `Epave` (pose dans `Epave`, pur) qu'on ramasse, avec
  lequel on frappe et qu'on lance. Il se porte à deux pinces, par les turbos (`AnimationController.porterADeux`, poses `Epave` de `Gestes`).
  Lancé, il explose au premier choc (`CombatService.eclater`, `Membre.Epave.Souffle`, `EffetsController.eclater`) : on ne le reprend pas. L'image du robot vivant passe à l'épave par `MembreController.quitter`.
- Pièces d'un robot à l'écran, vivant ou détruit : `RobotPieces`.
- Laser sur un robot : `AnimationController.encaisser` (éclat, secousse, point brûlant), `EffetsController.impactRobot`, croix du viseur
  (`ViseeController.marquer`) et recul (`Poussee`).
- Robot IA : en combat libre, absent au départ, un par arène (menu, événement `Invoquer`) ; dans une partie, plusieurs. Niveaux dans `Difficultes`.
- Course (maintenir Maj, R1 ; au doigt, un bouton qu'on allume) : `Arachnide.Course` fois plus vite, dans `Conduite` ; pas en garde, à terre ou une patte dans une pince. À pied, dans le hangar seulement.
  Les robots IA courent quand ils sont loin, sauf le niveau le plus facile.
- Dash (touche A d'un clavier français, B à la manette), deux façons, choix de l'utilisateur : le robot s'élance vraiment (`Turbo.dash` : 34 studs/s pendant 0,28 s, puis il freine), le joueur à pied du hangar fait un éclair
  (`Eclair`, pur : on est à l'arrivée d'un coup). Ne pas mettre l'éclair sur les robots : essayé, refusé. Les corps des robots n'ont aucune collision Roblox (`CanCollide` faux) : sol, murs,
  plafonds et autres robots sont calculés (`Murs`, `Conduite`), c'est ce qui empêche de sortir de la carte. `RobotService` tolère que l'annonce arrive après le mouvement (`ATTENTE_DASH`) :
  sinon il ramène un joueur honnête en arrière (testé : `partie.test.luau Elans`).
- Turbos (`Turbo`, pur) : saut (Espace, A), double saut (une fois par vol), vol en maintenant. `RobotService` vérifie la durée en l'air et
  la vitesse ; une barrière invisible au-dessus des murs garde les robots dans l'arène sans arrêter les tirs.
- Écraser : `CombatService.retomber` mesure lui-même la hauteur du saut (`ChuteMin` : il faut voler, un seul écrasement par saut) ; dégâts `Combat.Direct` (dessus) et `Combat.Onde` (autour).
- Laser : `Combat.salve` (chauffe, puis rafale ou rayon continu ; C, croix droite pour choisir). L'attribut `Canon` allume les
  résistances du canon chez tout le monde (orange : prêt). Le canon vise partout : un bras le pousse hors de la tête (`Visee`).
- Clic gauche (R2, COUP) : bref = coup ; maintenu = la pince reste ouverte devant pour saisir (`CombatController.attaquer`). E et X aussi.
- Pattes qui ne se croisent pas : garde côte à côte (`gestes`), pieds de chaque robot de son côté (`Voisins` dans
  `Demarche`), robots écartés de 9,5 studs (`Conduite.ecarter`). Mesuré dans `combat.test.luau`.
- Effets : un éclat bref, une forme nette, un reste qui s'efface. Feu et fumée : planches de 64 images (`Anime`). Recettes communes dans `EffetsController.Outils` (`gerbe` : traits brûlants, `dome` : bulle de
  choc). `effets.test` les joue tous, vérifie qu'ils rangent tout et donne ce que chacun coûte. Arc rouge ou bleu autour du viseur (`VisionController.indiquer`) : d'où vient le coup. Secousse : `VisionController.secouer` (jamais de lacet ni de site). Textures de `tools/effets.py`, feu et fumée de `tools/fumees.py` (simulation de fluide), marques au sol de `tools/marques.py`, envoyées par `tools/envoyer_modele.py --effets [noms]`. `Vif` (Brightness) : le cœur blanchit, la couleur rayonne. Pas de textures
  de particules de Roblox. Cratère : `EffetsController.atterrir`, visuel seulement (aucun effet sur la marche).
- Voir un effet sans Roblox : `lune run dev/effets_film.luau film.json impact foudre` (sans nom : la liste) puis `python3 tools/apercu_effets.py film.json sortie.png` : une ligne par effet, une case par instant.
  Une image neuve doit être envoyée avant d'être filmée (deux ids à 0 se confondent). Nouvel effet : lui ajouter une scène.
- Éclairs : `arc` (un trait vif, un filament pâle, le tracé change à mi-vie), `crepiter` (arcs qui longent l'objet), `foudre` (tronc brisé, branches, lueur ; frappe, creux, seconde frappe plus douce, jamais de clignotement).
  Tempête : `EffetsCarte.foudre` (avec `Ramure`, le dessin brûlé au sol) et `lointain` (éclair à l'horizon, appelé par `CielCarte`). Les trois images `Arc` commencent et finissent à mi-hauteur : elles s'enchaînent.
- Choix de l'utilisateur : effets petits et fins, robot gris et non blanc (le blanc éblouissait). Seuls les anneaux qui montrent la
  portée d'une attaque ont leur vraie taille (`anneau`, `zone`).
- Ombres : soleil à 15 h et `ShadowSoftness` dans `default.project.json` ; `OmbreController` ajoute des taches sous le corps et les pieds,
  car un téléphone ne calcule pas les vraies ombres ; les creux et dessous sont assombris dans la peinture.
- Fluidité : `Appareil.leger()` dit si l'appareil peine (téléphone, ou images trop lentes pendant quelques secondes ; réglage « Effets visuels »). Tout nouvel effet s'en sert (`LEGER`, tenu à jour par
  `Appareil.suivre`), et ne dessine pas ce qui est loin ou dans le dos (`visible`). Les robots loin ou derrière la caméra ne sont recalculés qu'une image sur deux ou trois.
- Zones touchées : parts invisibles `ZoneTete` et `ZonePatte1` à `8`, soudées à la racine.
- Sons : de vrais enregistrements (choix de l'utilisateur) de la bibliothèque Pro Sound Effects de Roblox, gratuite dans les jeux Roblox. Table `src/shared/Sons.luau` (couches, prises, volume,
  coupe) ; `SonController.jouer(nom, où, hauteur, force)`. `python3 tools/sons.py` vérifie ids et noms, `python3 tools/sons.py "mots"` cherche dans la bibliothèque. Jamais d'id inventé.
