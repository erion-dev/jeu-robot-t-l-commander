--!strict
-- Tous les sons du jeu. De vrais enregistrements de la bibliothèque Pro Sound Effects (compte vérifié 7462895450), que Roblox met à
-- disposition gratuitement dans les jeux Roblox : rien à envoyer, l'id suffit. Le commentaire de chaque couche dit ce qu'on entend ; recherche faite
-- dans le catalogue public le 23/12/2026. Vérifier les ids : python3 tools/sons.py.
-- Un son = une ou plusieurs couches jouées ensemble (l'attaque, le corps, la traîne). Dans une couche, `Ids` : des prises différentes du
-- même bruit, tirées au sort sans répéter la dernière ; `Force` : volume ; `Haut` : hauteur au hasard entre ces deux valeurs ; `Retard` : secondes
-- avant de partir ; `Fin` : coupé en fondu après ce temps.

export type Couche = { Ids: { number }, Force: number, Haut: { number }?, Retard: number?, Fin: number? }
-- `Loin` : distance où on ne l'entend plus. `Voix` : combien à la fois au plus. `Boucle` : tourne sans fin.
-- `Suit` : attaché à l'effet qui le joue, il s'arrête avec lui.
export type Son = { Couches: { Couche }, Loin: number?, Voix: number?, Boucle: boolean?, Suit: boolean? }

local Sons: { [string]: Son } = {
	-- ---- Les cartes (PiegesController)
	Lave = { Boucle = true, Loin = 140, Suit = true, Couches = { { Ids = { 9114542867 }, Force = 0.7, Haut = { 0.6, 0.6 } } } }, -- friture dans une poêle, ralentie
	LaveMord = { -- une patte touche le métal en fusion
		Loin = 160,
		Couches = {
			{ Ids = { 9119166424, 9119166199, 9119166195 }, Force = 0.7, Haut = { 0.7, 0.85 } }, -- viande saisie d'un coup, sifflement
		},
	},
	Meche = { Loin = 120, Voix = 3, Couches = { { Ids = { 9119165650 }, Force = 0.5, Haut = { 1.3, 1.5 }, Fin = 0.4 } } }, -- grésillement bref
	Baril = { -- un baril d'essence explose
		Loin = 420,
		Voix = 4,
		Couches = {
			{ Ids = { 9114362266, 9114363540, 9114361597 }, Force = 0.95, Haut = { 0.95, 1.08 } }, -- explosion sourde, débris légers
			{ Ids = { 9116546968, 9116889418 }, Force = 0.4, Haut = { 0.95, 1.1 }, Retard = 0.05, Fin = 2.2 }, -- tôle qui se déchire et retombe
			{ Ids = { 9126009589, 9126009582 }, Force = 0.6 }, -- caisson de basse
		},
	},
	Tremplin = { -- le ressort se détend, l'air part
		Loin = 170,
		Couches = {
			{ Ids = { 9113058196, 9113059828 }, Force = 0.65, Haut = { 0.9, 1 }, Fin = 1.2 }, -- coup de piston à air comprimé
			{ Ids = { 9125698534, 9125698551, 9125698566 }, Force = 0.4, Haut = { 1.05, 1.15 }, Fin = 1.6 }, -- mortier : choc de métal et sifflement
		},
	},
	Passage = { -- le mur s'ouvre
		Loin = 130,
		Couches = {
			{ Ids = { 9125724621, 9125724895 }, Force = 0.6, Haut = { 0.6, 0.7 } }, -- papier déchiré, ralenti
			{ Ids = { 9116422213 }, Force = 0.35, Haut = { 0.55, 0.65 } }, -- scintillement grave
		},
	},
	Panne = { -- le courant saute dans tout l'entrepôt
		Loin = 900,
		Couches = {
			{ Ids = { 9114543680 }, Force = 0.6, Haut = { 0.6, 0.6 }, Fin = 0.8 }, -- disjoncteurs
			{ Ids = { 9117872331, 9117872810 }, Force = 0.8, Haut = { 0.6, 0.65 } }, -- gros moteur qui s'arrête
		},
	},
	Courant = { -- il revient
		Loin = 900,
		Couches = {
			{ Ids = { 9117887138, 9117886786 }, Force = 0.7, Haut = { 0.75, 0.8 } }, -- mise sous tension, chocs et souffle
		},
	},
	TrainKlaxon = { Loin = 900, Couches = { { Ids = { 9120249206, 9120248311 }, Force = 0.9 } } }, -- klaxon de locomotive diesel
	TrainRoule = { Boucle = true, Loin = 420, Couches = { { Ids = { 9117093104 }, Force = 1 } } }, -- métro de New York qui passe
	TrainCogne = {
		Loin = 320,
		Couches = {
			{ Ids = { 9116889160, 9116889379, 9116887564 }, Force = 0.95, Haut = { 0.75, 0.85 } }, -- réservoir d'acier frappé
			{ Ids = { 9126009589, 9126009541 }, Force = 0.6 }, -- caisson de basse
		},
	},
	-- ---- Le robot bouge
	Pas = { -- une patte se pose
		Loin = 120,
		Voix = 5,
		Couches = {
			{ Ids = { 9118240078, 9118242144, 9118240197, 9118241906, 9118240835 }, Force = 0.3, Haut = { 0.8, 0.95 }, Fin = 0.5 }, -- pas de robot, gros chocs de métal
		},
	},
	-- Ce que le pas remue, selon le sol de la carte (`Plan.Sol`), par-dessus le métal.
	SolNeige = { Loin = 110, Voix = 4, Couches = { { Ids = { 9125965053, 9125965109, 9125965499 }, Force = 0.42, Haut = { 0.95, 1.15 }, Fin = 0.55 } } }, -- gros pas dans la neige profonde
	SolTerre = { Loin = 110, Voix = 4, Couches = { { Ids = { 9114087378, 9114087322, 9118598240, 9118598722 }, Force = 0.32, Haut = { 0.95, 1.1 }, Fin = 0.5 } } }, -- choc sourd dans la terre, gravillons
	SolEau = { Loin = 110, Voix = 4, Couches = { { Ids = { 9120348019, 9120348234, 9120348027, 9120348024 }, Force = 0.4, Haut = { 0.85, 1.05 }, Fin = 0.6 } } }, -- mouvement sous l'eau, bulles
	SolMoquette = { Loin = 90, Voix = 4, Couches = { { Ids = { 9113819689 }, Force = 0.4, Haut = { 0.8, 1 }, Fin = 0.35 } } }, -- coup étouffé dans du tissu
	SolFlaque = { Loin = 110, Voix = 4, Couches = { { Ids = { 9117942473, 9117940443, 9117941991, 9117941569, 9117940312 }, Force = 0.26, Haut = { 0.95, 1.15 }, Fin = 0.6 } } }, -- grosse flaque écrasée
	SolPoudre = { Loin = 90, Voix = 4, Couches = { { Ids = { 9113819689 }, Force = 0.4, Haut = { 0.6, 0.75 }, Fin = 0.4 } } }, -- coup étouffé : pas d'air, tout vient de la carlingue
	PasGeant = { -- le géant du combat de boss pose une patte
		Loin = 320,
		Voix = 3,
		Couches = {
			{ Ids = { 9116480340, 9116477065, 9116478399 }, Force = 0.8, Haut = { 0.85, 0.98 }, Fin = 1.6 }, -- pas de monstre : choc énorme et sourd
			{ Ids = { 9116908474, 9116907950, 9116908029 }, Force = 0.3, Haut = { 0.8, 0.95 }, Fin = 1.2 }, -- grand coup de métal
		},
	},
	Rugit = { -- le géant rugit : bête et portail d'acier
		Loin = 500,
		Voix = 2,
		Couches = {
			{ Ids = { 9113985717, 9113985604 }, Force = 1, Haut = { 0.66, 0.74 } }, -- cri mêlé de grincements de portail, ralenti
			{ Ids = { 9120024496, 9120025180, 9120024928 }, Force = 0.7, Haut = { 0.8, 0.88 } }, -- lion et tonnerre mêlés, grondement
			{ Ids = { 9126009589, 9126009582, 9126009541 }, Force = 0.5 }, -- caisson de basse
		},
	},
	Geste = { -- le bras part : moteurs
		Loin = 110,
		Voix = 3,
		Couches = {
			{ Ids = { 9118920576, 9118939273, 9118939725, 9118960198 }, Force = 0.28, Haut = { 0.85, 1 }, Fin = 0.6 }, -- servomoteur grave
		},
	},
	Dash = {
		Couches = {
			{ Ids = { 9120006287, 9120006280, 9120009750, 9120007971, 9120009360 }, Force = 0.75, Fin = 0.9 }, -- propulseur : souffle de feu, pression, vibrations
			{ Ids = { 9113059828, 9113059613, 9113059284 }, Force = 0.35, Haut = { 0.8, 0.95 }, Fin = 0.6 }, -- décharge d'air comprimé
		},
	},
	Turbo = { Boucle = true, Loin = 180, Couches = { { Ids = { 9119413402 }, Force = 0.6 } } }, -- moteur de fusée, grondement continu
	Ecrase = { -- trois tonnes qui retombent
		Loin = 280,
		Couches = {
			{ Ids = { 9118612306, 9118614453, 9118612942, 9118609396, 9118609517 }, Force = 0.75, Haut = { 0.85, 1 } }, -- énorme choc de roche, débris
			{ Ids = { 9125672562, 9125672731, 9125671932 }, Force = 0.45, Haut = { 0.6, 0.7 } }, -- masse sur une poutre d'acier, ralentie
			{ Ids = { 9126009589, 9126009582, 9126009541 }, Force = 0.6 }, -- caisson de basse
		},
	},

	-- ---- Les coups
	Impact = {
		Voix = 6,
		Couches = {
			{ Ids = { 9125672726, 9125672562, 9125672731, 9125672551, 9125671932 }, Force = 0.6, Haut = { 0.88, 1.06 } }, -- masse sur une poutre d'acier
			{ Ids = { 9118296809, 9118296489, 9118296506 }, Force = 0.4 }, -- robots qui se battent : tôle, grincements
		},
	},
	Arrache = {
		Couches = {
			{ Ids = { 9116493803, 9116493799, 9116494033 }, Force = 0.85, Fin = 2.2 }, -- engrenages broyés, métal qui cède, vérins
			{ Ids = { 9116673944, 9116673771, 9116673678 }, Force = 0.6, Haut = { 0.85, 1 } }, -- gros choc de métal qui racle
			{ Ids = { 9118994605, 9118994143 }, Force = 0.3, Retard = 0.12, Fin = 1.4 }, -- un servomoteur meurt
		},
	},
	Parade = { -- le bouclier arrête un coup
		Couches = {
			{ Ids = { 9119072660, 9119072674 }, Force = 0.7 }, -- bouclier frappé par une épée
			{ Ids = { 9117879477, 9117879142 }, Force = 0.35, Fin = 0.6 }, -- claquement de ligne à haute tension
		},
	},
	Ferraille = { -- un morceau tombe, rebondit, se ramasse
		Couches = {
			{ Ids = { 9116618323, 9116618112, 9116617045 }, Force = 0.45, Haut = { 0.7, 0.85 } }, -- métal qui tombe sur le béton
		},
	},
	Eboule = { -- un élément du décor s'écroule
		Loin = 300,
		Voix = 3,
		Couches = {
			{ Ids = { 9114221131, 9114221443, 9114221261, 9114221327 }, Force = 0.75, Haut = { 0.9, 1.05 }, Fin = 3.2 }, -- pan de roche qui se détache, chocs massifs
			{ Ids = { 9116547037, 9116547012, 9116546968 }, Force = 0.45, Haut = { 0.85, 1 }, Fin = 2.4 }, -- tas de métal qui tombe
		},
	},
	Epave = { -- un robot entier s'écroule
		Loin = 260,
		Couches = {
			{ Ids = { 9118199332, 9118199318 }, Force = 0.9 }, -- corps de robot qui tombe
			{ Ids = { 9116546326, 9116546593 }, Force = 0.5, Fin = 3 }, -- énorme choc de métal, débris
		},
	},
	Lame = {
		Couches = {
			{ Ids = { 9119698849, 9119698932, 9119698495, 9119700022 }, Force = 0.6 }, -- passage d'épée, sec et tranchant
			{ Ids = { 9126229280, 9126229490, 9126229488 }, Force = 0.3, Haut = { 0.9, 1 } }, -- souffle d'air
		},
	},
	Fauche = {
		Couches = {
			{ Ids = { 9126229280, 9126229490, 9126229488, 9126229255, 9126229409 }, Force = 0.7, Haut = { 0.72, 0.85 } }, -- gros souffle d'air rapide
		},
	},
	Soudure = { -- une patte se remet
		Couches = {
			{ Ids = { 9125822176, 9125822307, 9125822331 }, Force = 0.7 }, -- cliquet de robot : ça s'emboîte
			{ Ids = { 9114236191, 9114236564 }, Force = 0.55, Retard = 0.18, Fin = 1.1 }, -- arc électrique
			{ Ids = { 9125672551 }, Force = 0.3, Haut = { 1.2, 1.3 }, Retard = 0.1 },
		},
	},
	Brise = { -- le bouclier vole en éclats
		Loin = 260,
		Couches = {
			{ Ids = { 9114589343, 9114589190, 9114588728 }, Force = 0.8, Fin = 2.4 }, -- énorme verre qui explose, plaques qui vibrent
			{ Ids = { 9116272374, 9116276946 }, Force = 0.6, Fin = 1.6 }, -- éclair, crépitement
		},
	},

	Fele = { -- la vitre du pilote se fend
		Voix = 3,
		Couches = {
			{ Ids = { 9114591567, 9114592817, 9114591322, 9114592829 }, Force = 0.55, Haut = { 0.8, 0.95 } }, -- petit choc sur du verre, quelques éclats
		},
	},
	Verre = { -- elle vole en éclats
		Loin = 240,
		Couches = {
			{ Ids = { 9114590265, 9114590269 }, Force = 0.85, Haut = { 0.85, 0.95 }, Fin = 2.6 }, -- grande vitre qui éclate
			{ Ids = { 9118763988, 9118763999 }, Force = 0.6, Retard = 0.12, Fin = 2.4 }, -- pare-brise : les morceaux retombent
		},
	},

	-- ---- Un joueur à pied
	Tue = {
		Loin = 200,
		Couches = {
			{ Ids = { 9113515276, 9113515107, 9113514914, 9113514934 }, Force = 0.75 }, -- métal qui frappe un corps
			{ Ids = { 9114540027, 9114616114, 9114615843 }, Force = 0.55, Haut = { 0.85, 1 }, Fin = 1.4 }, -- éclaboussure épaisse
			{ Ids = { 9113542363, 9113542856, 9113542694, 9113542746 }, Force = 0.4, Retard = 0.03 }, -- os qui craque
		},
	},
	Tombe = { -- un corps heurte le sol
		Loin = 140,
		Voix = 3,
		Couches = {
			{ Ids = { 9113470802, 9113470969 }, Force = 0.6 }, -- chute d'un corps sur du béton
			{ Ids = { 9113480915, 9113480917 }, Force = 0.45, Haut = { 0.85, 1 } }, -- choc sourd
		},
	},

	-- ---- Le laser
	Charge = {
		Couches = {
			{ Ids = { 9114236191, 9114236564 }, Force = 0.4, Haut = { 1.1, 1.2 }, Fin = 0.5 }, -- petits arcs électriques
			{ Ids = { 9118371604, 9118353503 }, Force = 0.25, Haut = { 0.8, 0.9 }, Fin = 0.55 }, -- servomoteur aigu qui monte
		},
	},
	Rafale = {
		Voix = 8,
		Couches = {
			{ Ids = { 9118792735, 9118792577, 9118793089, 9118792338 }, Force = 0.42, Fin = 0.7 }, -- canon à énergie, coup unique
			{ Ids = { 9117879477, 9117879142 }, Force = 0.25, Haut = { 1, 1.15 }, Fin = 0.3 }, -- claquement de ligne à haute tension
		},
	},
	Rayon = {
		Suit = true,
		Couches = {
			{ Ids = { 9114315137, 9114315051, 9114315023, 9114315242 }, Force = 0.6, Fin = 1.9 }, -- décharge d'énergie, brûlure électrique
			{ Ids = { 9119582057 }, Force = 0.3, Fin = 1.9 }, -- arcs électriques continus
		},
	},
	LaserTouche = {
		Voix = 6,
		Couches = {
			{ Ids = { 9116275998, 9116276051, 9116274227, 9116275293, 9116279339 }, Force = 0.55, Fin = 0.9 }, -- éclair bref, grésillement
			{ Ids = { 9119651984, 9119651814, 9119652357, 9119652214 }, Force = 0.35, Haut = { 0.85, 1 } }, -- balle sur une plaque de métal
		},
	},
	Surchauffe = { -- trop d'attaques à la suite : le robot lâche sa vapeur
		Loin = 160,
		Voix = 2,
		Couches = {
			{ Ids = { 9116496050, 9116496074, 9116495722 }, Force = 0.45, Haut = { 0.95, 1.05 }, Fin = 1.8 }, -- air sous pression qui s'échappe d'un tuyau
			{ Ids = { 9117873165, 9117872810 }, Force = 0.35, Haut = { 1.1, 1.2 }, Fin = 1.2 }, -- une machine s'éteint
		},
	},
	-- ---- Les canons à balles
	Autocanon = { -- rafale sèche et lourde
		Voix = 8,
		Loin = 260,
		Couches = {
			{ Ids = { 9116922596, 9116922611 }, Force = 0.32, Haut = { 1, 1.1 }, Fin = 0.22 }, -- mitrailleuse rotative
			{ Ids = { 9114711210, 9114710646, 9114715210 }, Force = 0.5, Haut = { 0.8, 0.9 }, Fin = 0.6 }, -- coup de 9 mm
		},
	},
	Pompe = { -- une gerbe de plombs
		Voix = 4,
		Loin = 320,
		Couches = {
			{ Ids = { 9112912106, 9112910526, 9112912168 }, Force = 0.8, Haut = { 0.85, 0.95 }, Fin = 1.6 }, -- fusil de chasse
			{ Ids = { 9126009589, 9126009582 }, Force = 0.3, Haut = { 1.2, 1.3 }, Fin = 0.7 }, -- caisson de basse
		},
	},
	Precision = { -- un seul coup, qu'on entend de loin
		Voix = 3,
		Loin = 700,
		Couches = {
			{ Ids = { 9113193653, 9113193315, 9113193651, 9113177810 }, Force = 0.9, Haut = { 0.78, 0.85 }, Fin = 2 }, -- fusil, coup unique
			{ Ids = { 9114698296 }, Force = 0.5, Haut = { 0.85, 0.9 }, Fin = 1.2 }, -- calibre 50
		},
	},
	Ricochet = {
		Voix = 4,
		Loin = 190,
		Couches = { { Ids = { 9118168612, 9118168610, 9118168943, 9118168962, 9118168320 }, Force = 0.5, Haut = { 0.95, 1.1 }, Fin = 1.1 } }, -- balle qui ricoche
	},
	Douille = { -- elle rebondit par terre
		Voix = 4,
		Loin = 80,
		Couches = { { Ids = { 9113107265, 9113106570, 9113631067, 9113107788, 9113107792 }, Force = 0.35, Haut = { 0.8, 0.95 }, Retard = 0.4, Fin = 0.9 } }, -- cartouches de .45, tintement
	},
	FroleBalle = { Voix = 3, Loin = 60, Couches = { { Ids = { 9113634444, 9113634361, 9118168273 }, Force = 0.55, Haut = { 0.95, 1.1 }, Fin = 0.6 } } }, -- balle qui siffle à l'oreille
	FroleLaser = { Voix = 3, Loin = 60, Couches = { { Ids = { 9114156583, 9114157695, 9114158889 }, Force = 0.4, Haut = { 1.3, 1.5 }, Fin = 0.5 } } }, -- souffle crépitant qui passe
	BalleTouche = {
		Voix = 5,
		Loin = 170,
		Couches = { { Ids = { 9119651984, 9119651814, 9119652357, 9119652214 }, Force = 0.55, Haut = { 0.9, 1.05 }, Fin = 0.8 } }, -- balle sur une plaque de métal
	},
	-- ---- Ce que chaque robot est seul à savoir faire
	Filet = {
		Loin = 240,
		Couches = {
			{ Ids = { 9120629100, 9120629110, 9120629317 }, Force = 0.8, Haut = { 0.85, 0.95 } }, -- jet de toile
			{ Ids = { 9113058196, 9113059828 }, Force = 0.35, Haut = { 1.2, 1.3 }, Fin = 0.6 }, -- coup de piston à air comprimé
		},
	},
	FiletPrend = {
		Loin = 220,
		Couches = {
			{ Ids = { 9113760351, 9113760542 }, Force = 0.55, Haut = { 1, 1.1 }, Fin = 1.1 }, -- chaîne secouée
			{ Ids = { 9114236191, 9114236564 }, Force = 0.4, Haut = { 0.8, 0.9 }, Fin = 0.8 }, -- petits arcs électriques
		},
	},
	FiletRompt = {
		Loin = 170,
		Voix = 3,
		Couches = { { Ids = { 9117879477, 9117879142 }, Force = 0.35, Haut = { 0.75, 0.85 }, Fin = 0.5 } }, -- claquement de ligne
	},
	Harpon = {
		Loin = 260,
		Couches = {
			{ Ids = { 9117053526 }, Force = 0.8, Haut = { 0.7, 0.75 } }, -- cloueuse pneumatique
			{ Ids = { 9113760230, 9113760225, 9113760085 }, Force = 0.6, Haut = { 1.1, 1.2 }, Fin = 0.9 }, -- chaîne qui file
		},
	},
	HarponPrend = {
		Loin = 260,
		Couches = {
			{ Ids = { 9116669895, 9116670377, 9116669793 }, Force = 0.8, Haut = { 0.8, 0.9 }, Fin = 1.2 }, -- plaque de métal frappée
			{ Ids = { 9113766302 }, Force = 0.55, Haut = { 1.2, 1.3 }, Retard = 0.05, Fin = 1.2 }, -- treuil qui tire
		},
	},
	HarponRetour = { Loin = 180, Couches = { { Ids = { 9113760351, 9113760542 }, Force = 0.5, Haut = { 1.1, 1.2 }, Fin = 0.9 } } }, -- chaîne qui revient
	CarapaceFerme = {
		Loin = 240,
		Couches = {
			{ Ids = { 9113455345, 9113455338 }, Force = 0.8, Haut = { 1.05, 1.15 }, Fin = 1.3 }, -- vérins, métal qui tombe en place
			{ Ids = { 9118478468 }, Force = 0.35, Haut = { 1.2, 1.2 }, Fin = 0.8 }, -- robot qui se transforme
		},
	},
	CarapaceOuvre = {
		Loin = 380,
		Couches = {
			{ Ids = { 9125578547, 9125578550 }, Force = 0.55, Fin = 1.4 }, -- vapeur lâchée d'un coup
			{ Ids = { 9114363540, 9114363528 }, Force = 0.75, Haut = { 1.05, 1.15 }, Fin = 1.8 }, -- explosion sourde
			{ Ids = { 9126009589, 9126009582 }, Force = 0.6 }, -- caisson de basse
		},
	},
	Marque = { -- confirmation pour le tireur : petite, nette
		Voix = 3,
		Couches = { { Ids = { 9120102763, 9120098454, 9120104199 }, Force = 0.35, Haut = { 1, 1.05 }, Fin = 0.2 } }, -- interrupteur industriel, claquement sec
	},
	Abat = { -- pour le tireur seul : le robot d'en face est détruit
		Voix = 1,
		Couches = {
			{ Ids = { 9119867653, 9119865999, 9119863587, 9119865723 }, Force = 0.7, Haut = { 0.95, 1 } }, -- coup grave de synthétiseur
			{ Ids = { 9125672726, 9125672562 }, Force = 0.3, Haut = { 1.15, 1.2 }, Retard = 0.04, Fin = 1.2 }, -- masse sur une poutre d'acier
		},
	},
	Plasma = {
		Couches = {
			{ Ids = { 9114329767, 9114327931, 9114328779, 9114328016 }, Force = 0.8, Fin = 1.6 }, -- nuage d'énergie qui passe, sifflement
			{ Ids = { 9126229255, 9126229409 }, Force = 0.4, Haut = { 0.7, 0.8 } },
		},
	},

	-- ---- Les explosions
	Explosion = {
		Loin = 320,
		Voix = 4,
		Couches = {
			{ Ids = { 9120379494, 9120379112, 9120379114, 9120379848, 9120379843 }, Force = 0.9 }, -- véhicule qui explose, épave qui retombe
			{ Ids = { 9126009571, 9126009589, 9126009582 }, Force = 0.6 }, -- caisson de basse
		},
	},
	Grenade = {
		Loin = 600,
		Voix = 2,
		Couches = {
			{ Ids = { 9117876319, 9117876774, 9117876706 }, Force = 1.1 }, -- explosion de cinéma, lourde et brûlante
			{ Ids = { 9120379636, 9120379269 }, Force = 0.7, Retard = 0.05 }, -- véhicule qui explose
			{ Ids = { 9116546326, 9116546593 }, Force = 0.45, Retard = 0.35 }, -- débris de métal qui retombent
		},
	},
	-- ---- Les menus : discrets, mécaniques
	MenuSurvol = { Voix = 2, Couches = { { Ids = { 9120232246, 9120233347 }, Force = 0.14, Haut = { 1.25, 1.35 }, Fin = 0.19 } } }, -- petit clic mou
	MenuClic = { Voix = 2, Couches = {
		{ Ids = { 9116730531, 9116731357 }, Force = 0.16, Haut = { 1, 1.03 }, Fin = 0.35 }, -- bip métallique bref
		{ Ids = { 9120102763, 9120098454 }, Force = 0.2, Haut = { 1.15, 1.2 }, Fin = 0.2 }, -- interrupteur industriel
	} },
	MenuOuvre = { Voix = 1, Couches = {
		{ Ids = { 9118939273, 9118939725 }, Force = 0.16, Haut = { 1.35, 1.45 }, Fin = 0.45 }, -- servomoteur
		{ Ids = { 9120728815, 9120728883 }, Force = 0.18, Haut = { 0.8, 0.9 }, Fin = 0.5 }, -- souffle
	} },
	-- ---- Les parties : entendus partout pareil
	Compte = { Voix = 2, Couches = { { Ids = { 9113400139 }, Force = 0.5, Haut = { 1, 1 } } } }, -- bip simple, chaque seconde du compte à rebours
	Depart = { Voix = 1, Couches = { { Ids = { 9119562141 }, Force = 0.45, Haut = { 1, 1 }, Fin = 0.9 } } }, -- corne de stade, coupée court
	Zone = { Voix = 1, Couches = { { Ids = { 9113085801 }, Force = 0.4, Haut = { 0.8, 0.8 } } } }, -- alarme brève : la zone bouge
	Victoire = { Voix = 1, Couches = {
		{ Ids = { 9119561249 }, Force = 0.35, Haut = { 1, 1 }, Fin = 1.6 }, -- corne de stade
		{ Ids = { 9120973900, 9120974125, 9120975307 }, Force = 0.6, Haut = { 1, 1 }, Retard = 0.25, Fin = 5 }, -- la foule acclame
	} },
	Defaite = { Voix = 1, Couches = {
		{ Ids = { 9119561249 }, Force = 0.35, Haut = { 1, 1 }, Fin = 1.6 }, -- corne de stade
		{ Ids = { 9117873165, 9117872810 }, Force = 0.55, Retard = 0.3, Fin = 3 }, -- une machine s'éteint
	} },
	Bip = { -- la grenade collée compte
		Voix = 2,
		Couches = { { Ids = { 9125531911, 9125530803 }, Force = 0.4, Haut = { 1, 1 }, Fin = 0.25 } }, -- bip électronique sec
	},
	Serie = {
		Voix = 1,
		Couches = {
			{ Ids = { 9125484367 }, Force = 0.7 }, -- grand coup sourd, longue résonance
			{ Ids = { 9125362690 }, Force = 0.35, Retard = 0.06 }, -- enclume
		},
	},

	-- ---- À pied et dans les cartes
	Elan = { Loin = 80, Couches = { { Ids = { 9120728815, 9120729007, 9120728883, 9120729339 }, Force = 0.4 } } }, -- bras lancé dans l'air
	Pilon = { -- le marteau-pilon frappe son lingot
		Loin = 170,
		Voix = 2,
		Couches = {
			{ Ids = { 9116892199, 9116892160 }, Force = 0.5, Fin = 4 }, -- coque de navire frappée, résonance grave
			{ Ids = { 9113058016, 9113058196, 9113057914 }, Force = 0.3, Retard = 0.25 }, -- piston qui relâche son air
		},
	},
	Presse = { -- une presse de l'usine s'abat
		Loin = 260,
		Voix = 3,
		Couches = {
			{ Ids = { 9116888694, 9116635188 }, Force = 0.75, Haut = { 0.72, 0.84 }, Fin = 1.6 }, -- grand choc d'acier
			{ Ids = { 9126009589, 9126009541 }, Force = 0.4 }, -- caisson de basse
			{ Ids = { 9113058016, 9113058196, 9113057914 }, Force = 0.3, Retard = 0.3 }, -- piston qui relâche son air
		},
	},
	PresseArme = { Loin = 150, Voix = 3, Couches = { { Ids = { 9119623101, 9119623155, 9119622704 }, Force = 0.42, Haut = { 0.8, 0.9 }, Fin = 1.2 } } }, -- piston à vapeur : elle va tomber
	Foudre = { -- la foudre tombe tout près
		Loin = 620,
		Voix = 4,
		Couches = {
			{ Ids = { 9116282646, 9116282647 }, Force = 0.9, Haut = { 0.95, 1.08 }, Fin = 3.5 }, -- claquement sec, tout près
			{ Ids = { 9116279561, 9116275998 }, Force = 0.5, Haut = { 0.95, 1.1 }, Fin = 1.2 }, -- décharge électrique
			{ Ids = { 9126009589, 9126009582 }, Force = 0.5 }, -- caisson de basse
		},
	},
	Tonnerre = { Voix = 2, Couches = { { Ids = { 9120018411, 9120018695 }, Force = 0.4, Haut = { 0.9, 1.05 }, Fin = 9 } } }, -- tonnerre au loin
	Torchere = { Boucle = true, Loin = 170, Couches = { { Ids = { 9119413402 }, Force = 0.4 } } }, -- grande flamme au vent
	Coulee = { Boucle = true, Loin = 95, Couches = { { Ids = { 9112823552 }, Force = 0.5 } } }, -- lave qui gronde
	FondHangar = { Boucle = true, Couches = { { Ids = { 9112797280 }, Force = 0.3 } } }, -- hall industriel, mécanique lente
	FondArene = { Boucle = true, Couches = { { Ids = { 9114057104 }, Force = 0.22 } } }, -- vent léger
	FondCasse = { Boucle = true, Couches = { { Ids = { 9114057128 }, Force = 0.38 } } }, -- vent du désert, poussière
	FondFonderie = { Boucle = true, Couches = { { Ids = { 9112796831 }, Force = 0.4 } } }, -- une vraie fonderie, à l'intérieur : machines, sifflements
	FondAbysses = { Boucle = true, Couches = { { Ids = { 9112889917 }, Force = 0.4 }, { Ids = { 9112795583 }, Force = 0.16 } } }, -- sous l'eau : bulles graves, métal qui résonne ; grondement sourd
	FondBanquise = { Boucle = true, Couches = { { Ids = { 9118747853 }, Force = 0.42 }, { Ids = { 9112796414 }, Force = 0.1 } } }, -- vent polaire ; glace qui craque
	FondGare = { Boucle = true, Couches = { { Ids = { 9112775175 }, Force = 0.4 } } }, -- grande conduite vide : souffle, grondements lointains
	FondUsine = { Boucle = true, Couches = { { Ids = { 9112890492 }, Force = 0.34 }, { Ids = { 9112891002 }, Force = 0.12 } } }, -- centre de tri, tapis roulants ; machine au rythme régulier
	FondTempete = { Boucle = true, Couches = { { Ids = { 9112855479 }, Force = 0.34 }, { Ids = { 9126201576 }, Force = 0.26 }, { Ids = { 9114057128 }, Force = 0.16 } } }, -- pluie ; vagues ; vent
	FondLune = { Boucle = true, Couches = { { Ids = { 9119409849 }, Force = 0.22 }, { Ids = { 9112795571 }, Force = 0.14 } } }, -- souffle de l'espace ; grondement sourd dans la carlingue
	FondNiveau0 = { Boucle = true, Couches = { { Ids = { 9112823813 }, Force = 0.34 }, { Ids = { 9125446564 }, Force = 0.14 } } }, -- néons qui bourdonnent ; air conditionné
	FondEntrepot = { Boucle = true, Couches = { { Ids = { 9112823813 }, Force = 0.16 }, { Ids = { 9112795463 }, Force = 0.3 } } }, -- tube qui bourdonne ; grondement sourd

	-- ---- La cinématique
	FilmNuit = { Couches = { { Ids = { 9112797280 }, Force = 0.5, Fin = 9.5 } } }, -- présence industrielle, mécanique lente
	FilmClic = { Couches = { { Ids = { 9119717286 }, Force = 0.8 } } }, -- disjoncteur
	FilmReveil = { Couches = { { Ids = { 9114583503 }, Force = 0.8 } } }, -- servomoteur géant qui se met en route
	FilmLampe = {
		Couches = {
			{ Ids = { 9119727134, 9119717089, 9119716802 }, Force = 0.9, Haut = { 0.8, 0.9 } }, -- gros interrupteur
			{ Ids = { 9113561873 }, Force = 0.6, Haut = { 0.8, 0.9 } }, -- loquet de wagon, choc qui résonne
		},
	},
	FilmMoteur = { Couches = { { Ids = { 9116493803 }, Force = 0.8, Fin = 2.4 } } }, -- engrenages et vérins
	FilmTitre = { Couches = { { Ids = { 9116892160 }, Force = 0.9 }, { Ids = { 9125484526 }, Force = 0.9 } } }, -- coque de navire frappée, grand coup sourd
	FilmTension = { Boucle = true, Couches = { { Ids = { 9112795571 }, Force = 1 } } }, -- nappe grave et sombre
}

return Sons
