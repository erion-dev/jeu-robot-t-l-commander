--!strict
-- De quoi décrire une carte par calcul : blocs simples, pièces du décor (tools/modeles/decor.py), robots géants, lampes et places.
-- Le serveur construit les blocs et les contours solides (CarteService), chaque écran dessine le reste (DecorController), et
-- dev/tests/cartes.test.luau vérifie qu'on peut s'y battre. Calcul pur, testé hors de Roblox.
-- Repère d'une carte : son centre, sol en Y = 0. L'avant d'une pièce regarde vers -Z.
-- Hauteurs : jusqu'à `Marche`, un robot passe par-dessus ; à partir de `Couvert`, il est arrêté et protégé. Rien entre les deux.

local Robots = script.Parent.Parent.Robots
local Arachnide = require(Robots.Arachnide)
local Cinematique = require(Robots.Cinematique)
local Fiche = require(Robots.ArachnideFiche)
local Visee = require(Robots.Visee)

-- Une carte fermée peut avoir deux plafonds : l'ordinaire (« Bas ») et celui du combat de boss (« Haut »). Ce qui porte ce mot n'est là
-- qu'avec le sien ; le reste, murs et piliers, va jusqu'en haut (Plan.lever).
export type Toit = "Bas" | "Haut"
export type Bloc = {
	Forme: "Bloc" | "Cylindre" | "Coin", -- un cylindre est debout
	Cadre: CFrame,
	Taille: Vector3,
	Matiere: string, -- nom d'une matière du jeu (Plan.Matieres) ou de Roblox
	Teinte: Color3,
	Solide: boolean,
	Contour: boolean?, -- contour d'une pièce du décor : caché dès que la pièce est dessinée
	Barriere: boolean?, -- invisible ; arrête les robots et les joueurs, pas les tirs
	Casse: boolean?, -- détruit par le boss (Demolition), ou d'un plafond qui n'est pas là (Toit) : il n'arrête plus rien
	Toit: Toit?,
	Courant: boolean?, -- s'éteint quand le courant saute (Panne)
	Baril: number?, -- fait partie de ce baril : `Casse` dès qu'il a explosé
	Reflet: number?, -- brillance, 0 à 1 (flaque)
	Verre: number?, -- transparence, 0 à 1 (vitre, surface de l'eau)
	Porte: Vector3?, -- tapis roulant : ce qui est posé dessus avance à cette vitesse
}
-- `Tapis` et `Avance` : elle défile sur ce tapis, partie de là (studs). `Presse` : le bélier de cette presse.
export type Piece = { Nom: string, Cadre: CFrame, Taille: Vector3, Teinte: Color3?, Lueur: Color3?, Anime: string?, Tapis: number?, Avance: number?, Presse: number? }
export type Segments = { [string]: CFrame }
-- Robot ou morceau de robot posé en décor. `Segments` : place de chaque segment, à l'échelle 1 ; « CuisseD », « CuisseG »... pour les pattes.
export type Robot = { Cadre: CFrame, Echelle: number, Segments: { { Segment: string, Cadre: CFrame } }, Genre: string }
-- `Tube` : taille du tube allumé à montrer à cette place ; `Clignote` : il va bientôt lâcher.
export type Lampe = {
	Place: Vector3,
	Vers: Vector3?,
	Couleur: Color3,
	Portee: number,
	Force: number,
	Ombre: boolean?,
	Angle: number?,
	Tube: Vector3?,
	Clignote: boolean?,
	Toit: Toit?,
}
export type Enclos = { Rayon: number } | { Min: Vector2, Max: Vector2 } -- rond, ou rectangle (X, Z)
-- `Vers` : l'arène où il mène. Sans elle, c'est le portail des modes de jeu : on reste au hangar, et le menu s'ouvre (MenuController).
export type Porte = { Vers: string?, Cadre: CFrame, Taille: number }
-- Métal en fusion : une surface qui coule vers +Z de son cadre (`Chute` : une colonne debout qui tombe).
export type Coulee = { Cadre: CFrame, Taille: Vector3, Chute: boolean, Vitesse: number }
-- Trace au sol, dessinée par chaque écran (DecorController). `Voile` : transparence, 0 à 1.
export type Marque = { Image: string, Cadre: CFrame, Large: number, Long: number, Teinte: Color3?, Voile: number? }
-- Étincelles : en continu, ou une poignée à chaque coup du marteau-pilon (`Coup`). `Bulles` : une colonne de bulles à la place.
export type Gerbe = { Place: Vector3, Large: number, Force: number, Coup: boolean?, Bulles: boolean? }
export type Carte = {
	Nom: string,
	Titre: string,
	Texte: string,
	Centre: Vector3,
	Limite: number, -- distance au centre qu'un objet lancé ne dépasse pas
	Enclos: Enclos, -- faces intérieures des murs : personne n'en sort
	Bord: number, -- le robot IA et les armes restent en deçà
	Blocs: { Bloc },
	Pieces: { Piece },
	Robots: { Robot },
	Lampes: { Lampe },
	Portes: { Porte },
	Coulees: { Coulee },
	Marques: { Marque },
	Gerbes: { Gerbe },
	Departs: { CFrame }, -- places de départ des robots, au sol, tournées vers le centre
	Pilotes: { CFrame }, -- où se tiennent les joueurs
	Garage: { Cadre: CFrame, Zone: CFrame }?, -- où l'on change son robot : le plateau, et la plaque au sol qui ouvre le garage
	Largages: { Vector3 }, -- où tombent les armes
	Zone: Vector3, -- milieu de la zone à tenir (mode Roi de la zone) : dégagé sur 14 studs autour
	Ambiance: any,
	Sol: string?, -- ce que les pas remuent : Neige, Terre, Eau, Moquette, Flaque ou Poudre ; nil : du dur
	Plafond: number?, -- hauteur du plafond en ce moment ; nil : à ciel ouvert
	Toits: { Bas: number, Haut: number }?, -- ses deux hauteurs, s'il en a deux
	Leve: boolean?, -- le plafond haut est là
	-- Sa particularité (Pieges).
	Eau: boolean?, -- sous l'eau : on saute bien plus haut, et on retombe lentement (Turbo)
	Glisse: number?, -- sur la glace : part de l'accélération et du freinage qui reste
	Laves: { { Cadre: CFrame, Large: number, Long: number } }, -- métal en fusion à découvert, le cadre à sa surface
	Tremplins: { Vector3 },
	Barils: { Vector3 },
	-- Un passage dans un mur, tourné (-Z) vers celui qui arrive ; `Vers` : par lequel on ressort. Même sens de marche des deux côtés.
	Passages: { { Cadre: CFrame, Vers: number } },
	Panne: { Toutes: number, Duree: number }?, -- le courant saute, toutes les tant de secondes
	-- Un train traverse la carte le long de X de son cadre (au sol), un coup dans un sens, un coup dans l'autre. `Course` : du milieu au bout.
	Train: { Cadre: CFrame, Course: number, Long: number, Large: number, Haut: number, Vitesse: number, Toutes: number, Alerte: number }?,
	Lune: boolean?, -- presque sans pesanteur : on saute très haut, et les coups envoient loin (Turbo, Conduite)
	-- Tapis roulants, le cadre à leur surface : ils portent vers l'avant (-Z) de leur cadre, à `Pieges.Tapis.Vitesse`.
	Tapis: { { Cadre: CFrame, Large: number, Long: number } },
	-- Presses qui s'abattent en cadence. Le cadre au sol, sous le bélier ; on y passe le long de Z. `Phase` : secondes d'avance.
	Presses: { { Cadre: CFrame, Phase: number, Bloc: Bloc? } }, -- `Bloc` : un de ses pieds ; cassé, elle ne frappe plus
	Foudre: { Toutes: number }?, -- la foudre tombe, toutes les tant de secondes
	Eclairs: { { Place: Vector3, Quand: number } }, -- ceux qui vont tomber : écrit par le serveur
	Ciel: string?, -- ciel à part : « Etoiles » (l'espace, et la Terre), « Orage » (nuages bas)
	Mer: { Y: number, Cote: number }?, -- de l'eau tout autour, à cette hauteur
	Flamme: { Place: Vector3, Taille: number }?, -- grande flamme au vent (torchère)
	Terre: { Vers: Vector3, Taille: number }?, -- la Terre dans le ciel : direction, et largeur vue
	-- Ce qui voyage sur les tapis : des pièces qui font ce tour (places à plat, dans l'ordre), l'une après l'autre.
	Convoi: { Vector3 }?,
}

local Plan = {
	Marche = 2.6,
	Couvert = 4.6,
	-- Nos matières et celle de Roblox qu'elles remplacent (tools/envoyer_modele.py).
	Matieres = { Pont = "Metal", Blindage = "Metal", Beton = "Concrete", Grille = "Metal", Terre = "Ground", Tole = "CorrodedMetal", Sable = "Sand", Papier = "Fabric", Moquette = "Fabric", Dalle = "Concrete", Glacier = "Ice", Neige = "Snow", Regolithe = "Ground", Piste = "Concrete", Carreau = "CeramicTiles", Faience = "CeramicTiles" } :: { [string]: string },
}

local V, C = Vector3.new, CFrame.new
Plan.Orange = Color3.fromRGB(255, 122, 24)
Plan.Braise = Color3.fromRGB(255, 92, 20)
Plan.Bleu = Color3.fromRGB(40, 190, 255) -- celui des turbos et du laser : le portail des modes de jeu
Plan.Froid = Color3.fromRGB(190, 215, 255)
Plan.Chaud = Color3.fromRGB(255, 196, 140)
Plan.Sombre = Color3.fromRGB(80, 85, 98)
Plan.Acier = Color3.fromRGB(120, 126, 138)

-- Contours solides de chaque pièce : { forme, taille, centre, angle autour de la verticale }.
local CONTOURS: { [string]: { { any } } } = {
	Mur = { { "Bloc", V(16, 12, 2.6), V(0, 6, 0.1) } },
	Pilier = { { "Bloc", V(4.6, 20, 4.6), V(0, 10, 0) } },
	Porte = { { "Bloc", V(6, 20, 4.4), V(10.6, 10, 0) }, { "Bloc", V(6, 20, 4.4), V(-10.6, 10, 0) }, { "Bloc", V(16, 5, 4), V(0, 18, 0) } },
	Caisse = { { "Bloc", V(4.9, 4.95, 4.9), V(0, 2.48, 0) } },
	Conteneur = { { "Bloc", V(8, 8.5, 20), V(0, 4.25, 0) } },
	Citerne = { { "Cylindre", V(8, 11.6, 8), V(0, 5.8, 0) } },
	Projecteur = { { "Bloc", V(1.8, 22, 1.8), V(0, 11, 0) } },
	Rambarde = { { "Bloc", V(8, 3.4, 0.4), V(0, 1.7, 0) } },
	Bras = { { "Cylindre", V(4.6, 7, 4.6), V(0, 3.5, 0) } },
	Barriere = { { "Bloc", V(12, 4.75, 2.6), V(0, 2.375, 0) } },
	Creuset = { { "Cylindre", V(10, 10, 10), V(0, 5, 0) }, { "Bloc", V(13.4, 8, 5), V(0, 4, 0) } },
	Plateforme = {
		{ "Bloc", V(12, 2.4, 20.78), V(0, 1.2, 0), 0 },
		{ "Bloc", V(12, 2.4, 20.78), V(0, 1.2, 0), math.pi / 3 },
		{ "Bloc", V(12, 2.4, 20.78), V(0, 1.2, 0), -math.pi / 3 },
	},
	Console = { { "Bloc", V(4.6, 3.4, 2.4), V(0, 1.7, 0) } },
	Socle = { { "Cylindre", V(13.6, 1, 13.6), V(0, 0.5, 0) } },
	-- En escalier : on grimpe dessus.
	Ferraille = { { "Cylindre", V(10.6, 1.6, 10.6), V(0, 0.8, 0) }, { "Cylindre", V(7.2, 3.2, 7.2), V(0, 1.6, 0) }, { "Cylindre", V(4, 4.8, 4), V(0, 2.4, 0) } },
	Turbine = {},
	Helice = {},
	Tuyaux = {},
	-- Grandes pièces de la fonderie (tools/modeles/forge.py).
	Fourneau = { { "Cylindre", V(31, 62, 31), V(0, 31, 0) }, { "Bloc", V(13.4, 12.6, 7), V(0, 6.3, -13.6) }, { "Bloc", V(9.4, 1.7, 9), V(0, 0.85, -17.6) } },
	Poche = { { "Cylindre", V(15, 16, 15), V(0, 8, 0) } },
	Rouage = { { "Bloc", V(19.4, 8, 3), V(0, 0, 0) }, { "Bloc", V(15.4, 14, 3), V(0, 0, 0) }, { "Bloc", V(8.4, 19, 3), V(0, 0, 0) } },
	Lingots = { { "Bloc", V(11.4, 7.2, 11.2), V(0, 3.6, 0) } },
	Cowper = { { "Cylindre", V(13, 54, 13), V(0, 27, 0) } },
	Pilon = { { "Bloc", V(20.8, 34, 10), V(0, 17, 0) } },
	Moule = { { "Cylindre", V(48, 2.4, 48), V(0, 1.2, 0) }, { "Cylindre", V(13.2, 7.4, 13.2), V(0, 3.7, 0) } },
	Arcade = { { "Bloc", V(32, 24, 3.8), V(0, 12, -0.3) } },
	Masse = {},
	Conduit = {},
	Poutre = {},
	Chaine = {},
	-- Pièces du fond marin (tools/modeles/abysse.py).
	Proue = { { "Bloc", V(14.6, 15.4, 32), V(0, 7.8, -19) }, { "Bloc", V(11.4, 13, 12.6), V(0, 7.9, -41) }, { "Bloc", V(6, 8, 9), V(0, 8, -51.6) }, { "Bloc", V(5.4, 11, 15.4), V(0, 19, -22.4) } },
	Poupe = { { "Bloc", V(14.6, 15.4, 32), V(0, 7.8, 19) }, { "Bloc", V(11, 12, 14), V(0, 8, 41.4) }, { "Cylindre", V(14.4, 15, 14.4), V(0, 8, 50) } },
	Module = { { "Cylindre", V(16.4, 14, 16.4), V(0, 7, 0) } },
	Roche = { { "Cylindre", V(10, 7, 10), V(0, 3.5, 0) } },
	Aiguille = { { "Cylindre", V(11.4, 24, 11.4), V(0, 12, 0) } },
	Arceau = {},
	Baleine = {},
	Caudale = {},
	Poisson = {},
	Meduse = {},
	Corail = {},
	Eventail = {},
	Algue = {},
	-- Pièces de la banquise (tools/modeles/banquise.py).
	Falaise = { { "Bloc", V(16, 13, 3.4), V(0, 6.5, 0.3) } },
	Pic = { { "Cylindre", V(6.4, 7, 6.4), V(0, 3.5, 0) }, { "Cylindre", V(3.6, 13, 3.6), V(0, 6.5, 0) } },
	Serac = { { "Bloc", V(12, 5.6, 4.8), V(0, 2.8, 0) } },
	Congere = {},
	Etrave = { { "Bloc", V(23.4, 20, 26), V(0, 10, 33) }, { "Bloc", V(19, 20, 9), V(0, 10, 16) }, { "Bloc", V(13, 20, 7), V(0, 10, 9) }, { "Bloc", V(6, 20, 5), V(0, 10, 4) }, { "Bloc", V(20, 14, 16), V(0, 26, 38) } },
	Radar = { { "Cylindre", V(10, 21, 10), V(0, 10.5, 0) } },
	Parabole = {},
	Abri = { { "Bloc", V(10.2, 9, 20.6), V(0, 4.5, 0) } },
	Chenille = { { "Bloc", V(8.4, 4.9, 12.4), V(0, 2.45, 0) }, { "Bloc", V(5.4, 7.4, 4.8), V(0, 3.7, 0.2) } },
	-- Pièces de la gare (tools/modeles/gare.py).
	Motrice = {},
	Voiture = { { "Bloc", V(7.6, 9, 32), V(0, 4.5, 0) } },
	Colonne = { { "Bloc", V(4.4, 24, 4.4), V(0, 12, 0) } },
	Arche = {},
	Tunnel = {},
	Feu = { { "Bloc", V(2.2, 9, 2.2), V(0, 4.5, 0) } },
	Portillons = { { "Bloc", V(12, 4.8, 2.6), V(0, 2.4, 0) } },
	Distributeur = { { "Bloc", V(5, 7, 3.4), V(0, 3.5, 0) } },
	Banc = {},
	Horloge = {},
	Kiosque = { { "Cylindre", V(12, 11, 12), V(0, 5.5, 0) } },
	Tableau = {},
	-- Pièces de l'usine (tools/modeles/usine.py).
	Presse = { { "Bloc", V(4.4, 16, 10), V(9.6, 8, 0) }, { "Bloc", V(4.4, 16, 10), V(-9.6, 8, 0) } },
	Belier = {},
	Soudeur = { { "Cylindre", V(6, 5, 6), V(0, 2.5, 0) }, { "Bloc", V(4, 10, 4.6), V(0, 8.6, 2.4) } },
	Tambour = {},
	Cuve = { { "Cylindre", V(11.6, 15, 11.6), V(0, 7.5, 0) } },
	Etagere = { { "Bloc", V(14, 9, 4.2), V(0, 4.5, 0) } },
	Armoire = { { "Bloc", V(9, 9, 3.4), V(0, 4.5, 0) } },
	Poste = { { "Bloc", V(15, 10, 11), V(0, 5, 0) } },
	Palette = { { "Bloc", V(9, 5.4, 9), V(0, 2.7, 0) } },
	Ferme = {},
	Berceau = {},
	Ebauche = {},
	Latte = {},
	-- Pièces de la plateforme en mer (tools/modeles/tempete.py).
	Derrick = {
		{ "Bloc", V(4.4, 13, 4.4), V(11.6, 6.5, 11.6), math.pi / 4 },
		{ "Bloc", V(4.4, 13, 4.4), V(-11.6, 6.5, 11.6), math.pi / 4 },
		{ "Bloc", V(4.4, 13, 4.4), V(11.6, 6.5, -11.6), math.pi / 4 },
		{ "Bloc", V(4.4, 13, 4.4), V(-11.6, 6.5, -11.6), math.pi / 4 },
		{ "Cylindre", V(7.4, 7.6, 7.4), V(0, 3.8, 0) },
	},
	Grue = { { "Cylindre", V(6.8, 21, 6.8), V(0, 10.5, 0) } },
	Fleche = {},
	Torchere = { { "Bloc", V(9, 6, 7), V(0, 3, 0) } },
	Quartier = { { "Bloc", V(31.6, 13, 12.4), V(0, 6.5, 0) }, { "Bloc", V(25, 19, 10.6), V(0, 9.5, 0.6) } },
	Collecteur = { { "Bloc", V(15, 5.2, 5), V(0, 2.6, 0) } },
	Puits = { { "Cylindre", V(5, 8.6, 5), V(0, 4.3, 0) } },
	Canot = {},
	Paratonnerre = { { "Cylindre", V(3, 24, 3), V(0, 12, 0) } },
	Heliport = {
		{ "Bloc", V(14.9, 2.4, 36), V(0, 1.2, 0), 0 },
		{ "Bloc", V(14.9, 2.4, 36), V(0, 1.2, 0), math.pi / 4 },
		{ "Bloc", V(14.9, 2.4, 36), V(0, 1.2, 0), math.pi / 2 },
		{ "Bloc", V(14.9, 2.4, 36), V(0, 1.2, 0), -math.pi / 4 },
	},
	-- Pièces de la base lunaire (tools/modeles/lune.py).
	Rempart = { { "Bloc", V(18, 13, 9), V(0, 6.5, 1) } },
	Rocher = { { "Cylindre", V(8, 6.6, 8), V(0, 3.3, 0) }, { "Cylindre", V(4.4, 4.7, 4.4), V(4, 2.35, -2) } },
	Cratere = {},
	Cailloux = {}, -- on marche au travers
	Dome = { { "Cylindre", V(25, 13, 25), V(0, 6.5, 0) }, { "Bloc", V(7.4, 6.6, 6), V(0, 3.3, -13.6) } },
	Habitacle = { { "Bloc", V(8.8, 9.8, 23.6), V(0, 4.9, 0) } },
	Alunisseur = {
		{ "Bloc", V(3, 7, 7), V(0, 3.5, 9.4) },
		{ "Bloc", V(3, 7, 7), V(0, 3.5, -9.4) },
		{ "Bloc", V(7, 7, 3), V(9.4, 3.5, 0) },
		{ "Bloc", V(7, 7, 3), V(-9.4, 3.5, 0) },
		{ "Cylindre", V(13, 14, 13), V(0, 12.4, 0) },
	},
	Astromobile = { { "Bloc", V(9, 4.8, 13), V(0, 2.4, 0) }, { "Bloc", V(5, 6.9, 4.8), V(0, 3.45, -2.4) } },
	Panneau = { { "Cylindre", V(3, 8, 3), V(0, 4, 0) } },
	Antenne = { { "Cylindre", V(9.4, 9, 9.4), V(0, 4.5, 0) } },
	Fusee = { { "Cylindre", V(17, 54, 17), V(0, 27, 0) } },
	Fret = { { "Bloc", V(5.6, 5.8, 8.8), V(0, 2.9, 0) } },
}

-- D'où vient chaque contour, pour le refaire quand la carte grandit : une pièce et son rang dans CONTOURS, ou un robot et laquelle de ses
-- pattes (0 : son corps).
export type Source = { Piece: Piece?, Rang: number?, Robot: Robot?, Patte: number? }
local sources: { [Bloc]: Source } = {}

function Plan.source(b: Bloc): Source?
	return sources[b]
end

function Plan.carte(nom: string, titre: string, texte: string, centre: Vector3, enclos: Enclos, limite: number, bord: number): Carte
	return {
		Nom = nom,
		Titre = titre,
		Texte = texte,
		Centre = centre,
		Limite = limite,
		Enclos = enclos,
		Bord = bord,
		Blocs = {},
		Pieces = {},
		Robots = {},
		Lampes = {},
		Portes = {},
		Coulees = {},
		Marques = {},
		Gerbes = {},
		Departs = {},
		Pilotes = {},
		Largages = {},
		Laves = {},
		Tremplins = {},
		Barils = {},
		Passages = {},
		Tapis = {},
		Presses = {},
		Eclairs = {},
		Zone = V(0, 0, 0),
		Ambiance = {},
	}
end

-- Ce portail a-t-il été traversé entre deux places du monde ? Un dash est instantané : on regarde tout le trajet, sauf s'il est trop long pour en être un.
function Plan.traverse(porte: Porte, centre: Vector3, avant: Vector3?, ici: Vector3): boolean
	local saut = if avant then ici - avant else V(0, 0, 0)
	local pas = if saut.Magnitude < 17 then math.ceil(saut.Magnitude / 2) else 0
	for i = 0, pas do
		local p = (porte.Cadre + centre):PointToObjectSpace(ici - saut * (i / math.max(pas, 1)))
		if math.abs(p.X) < 7.5 * porte.Taille and math.abs(p.Z) < 2.4 and p.Y > -2 and p.Y < 16 then
			return true
		end
	end
	return false
end

-- Tapis roulant, posé au sol : il porte vers l'avant (-Z) de `cadre`. `rail` : des bords de chaque côté.
local PAS_TAPIS = 7
function Plan.tapis(c: Carte, cadre: CFrame, large: number, long: number, vitesse: number)
	local b = Plan.bloc(c, V(large, 0.5, long), cadre * C(0, 0.25, 0), "Blindage", Color3.fromRGB(44, 46, 52))
	b.Porte = cadre.LookVector * vitesse
	for _, x in { -1, 1 } do
		Plan.bloc(c, V(0.7, 0.62, long), cadre * C(x * (large / 2 - 0.1), 0.31, 0), "SmoothPlastic", Plan.Orange, true)
	end
	table.insert(c.Tapis, { Cadre = cadre * C(0, 0.5, 0), Large = large, Long = long })
	local n = long // PAS_TAPIS
	for i = 1, n do
		local latte = Plan.piece(c, "Latte", cadre * C(0, 0.5, 0), V(large / 10, 1, 1), { Anime = "Tapis", Leger = true })
		latte.Tapis, latte.Avance = #c.Tapis, (i - 1) / n
	end
end

-- Presse à cheval sur un passage qui va le long de Z de `cadre`, et son bélier. `phase` : secondes d'avance sur les autres.
function Plan.presse(c: Carte, cadre: CFrame, phase: number)
	local avant = #c.Blocs
	Plan.piece(c, "Presse", cadre, 1, { Lueur = Plan.Orange })
	table.insert(c.Presses, { Cadre = cadre, Phase = phase, Bloc = c.Blocs[avant + 1] })
	local belier = Plan.piece(c, "Belier", cadre, 1, { Lueur = Plan.Orange, Anime = "Presse", Leger = true })
	belier.Presse = #c.Presses
end

-- Point le plus proche de `p` (vu du centre) qui reste à `marge` studs des murs ; `p` lui-même s'il y est déjà.
function Plan.ramener(c: Carte, p: Vector3, marge: number): Vector3
	local e: any = c.Enclos
	if e.Rayon then
		local loin = math.sqrt(p.X * p.X + p.Z * p.Z)
		local k = if loin > e.Rayon - marge then (e.Rayon - marge) / loin else 1
		return V(p.X * k, p.Y, p.Z * k)
	end
	return V(math.clamp(p.X, e.Min.X + marge, e.Max.X - marge), p.Y, math.clamp(p.Z, e.Min.Y + marge, e.Max.Y - marge))
end

-- Ce point est-il entre les murs, à `marge` studs près ? Une position impossible (NaN) n'y est pas.
function Plan.dedans(c: Carte, p: Vector3, marge: number): boolean
	return (Plan.ramener(c, p, marge) - p).Magnitude < 1e-3
end

-- Bloc centré sur `cadre`.
function Plan.bloc(c: Carte, taille: Vector3, cadre: CFrame, matiere: string, teinte: Color3, leger: boolean?): Bloc
	local b: Bloc = { Forme = "Bloc", Cadre = cadre, Taille = taille, Matiere = matiere, Teinte = teinte, Solide = not leger }
	table.insert(c.Blocs, b)
	return b
end

function Plan.cylindre(c: Carte, large: number, haut: number, cadre: CFrame, matiere: string, teinte: Color3, leger: boolean?): Bloc
	local b = Plan.bloc(c, V(large, haut, large), cadre, matiere, teinte, leger)
	b.Forme = "Cylindre"
	return b
end

function Plan.barriere(c: Carte, taille: Vector3, cadre: CFrame)
	Plan.bloc(c, taille, cadre, "SmoothPlastic", Plan.Sombre).Barriere = true
end

-- Pièce du décor posée sur `cadre`. `taille` : agrandissement, le même partout ou par axe.
function Plan.piece(c: Carte, nom: string, cadre: CFrame, taille: (number | Vector3)?, options: { Teinte: Color3?, Lueur: Color3?, Anime: string?, Leger: boolean? }?): Piece
	local k = if typeof(taille) == "Vector3" then taille else V(1, 1, 1) * ((taille or 1) :: number)
	local o: { Teinte: Color3?, Lueur: Color3?, Anime: string?, Leger: boolean? } = options or {}
	local p: Piece = { Nom = nom, Cadre = cadre, Taille = k, Teinte = o.Teinte, Lueur = o.Lueur, Anime = o.Anime }
	table.insert(c.Pieces, p)
	if not o.Leger then
		for rang, x in CONTOURS[nom] do
			local b = Plan.bloc(c, x[2] * k, cadre * C(x[3] * k) * CFrame.Angles(0, x[4] or 0, 0), "Blindage", Plan.Acier)
			b.Forme, b.Contour = x[1], true
			sources[b] = { Piece = p, Rang = rang }
		end
	end
	return p
end

-- Dessin posé à plat sur le sol (tools/marques.py) : des traces, de la poussière. Rien qu'on touche. `long` : vers -Z de `cadre`.
function Plan.marque(c: Carte, image: string, cadre: CFrame, large: number, long: number, teinte: Color3?, voile: number?)
	table.insert(c.Marques, { Image = image, Cadre = cadre, Large = large, Long = long, Teinte = teinte, Voile = voile })
end

-- Rivière de métal en fusion, à plat, qui coule vers +Z de `cadre` (le dessus du métal est à la hauteur du cadre).
function Plan.canal(c: Carte, cadre: CFrame, large: number, long: number, couleur: Color3, vitesse: number)
	Plan.bloc(c, V(large, 0.5, long), cadre * C(0, -0.25, 0), "Neon", couleur, true)
	table.insert(c.Coulees, { Cadre = cadre, Taille = V(large, 0.05, long), Chute = false, Vitesse = vitesse })
end

-- Tremplin : un plateau à peine plus haut que le sol, un ressort de lumière au milieu.
function Plan.tremplin(c: Carte, place: Vector3, couleur: Color3)
	table.insert(c.Tremplins, place)
	for _, x in { { 7, 0.34, 0.1, "Blindage", Plan.Sombre }, { 6.1, 0.4, 0.12, "Neon", couleur }, { 5.6, 0.46, 0.14, "Blindage", Plan.Acier }, { 3.4, 0.52, 0.16, "Neon", couleur }, { 2.9, 0.58, 0.18, "Blindage", Plan.Sombre } } :: { { any } } do
		Plan.cylindre(c, x[1], x[2], C(place + V(0, x[3], 0)), x[4], x[5], true)
	end
	-- Quatre chevrons qui montrent le milieu.
	for i = 0, 3 do
		local axe = C(place) * CFrame.Angles(0, i * math.pi / 2, 0)
		for _, s in { -1, 1 } do
			Plan.bloc(c, V(1, 0.2, 0.26), axe * C(s * 0.32, 0.36, 2.25) * CFrame.Angles(0, s * 0.7, 0), "Neon", couleur, true)
		end
	end
end

-- Baril qui explose. Des blocs seulement : le serveur les cache et les remet.
function Plan.baril(c: Carte, place: Vector3, tourne: number)
	table.insert(c.Barils, place)
	local n = #c.Barils
	local cadre = C(place) * CFrame.Angles(0, tourne, 0)
	local rouge, creme = Color3.fromRGB(214, 62, 28), Color3.fromRGB(240, 214, 150)
	local avant = #c.Blocs
	Plan.cylindre(c, 2.3, 4.1, cadre * C(0, 2.05, 0), "Tole", rouge)
	for _, x in { { 2.46, 0.24, 0.14 }, { 2.42, 0.2, 1.36 }, { 2.42, 0.2, 2.5 }, { 2.46, 0.2, 4.1 } } do
		Plan.cylindre(c, x[1], x[2], cadre * C(0, x[3], 0), "Blindage", Plan.Sombre, true)
	end
	Plan.cylindre(c, 2.34, 0.9, cadre * C(0, 1.93, 0), "SmoothPlastic", creme, true)
	Plan.cylindre(c, 0.7, 0.3, cadre * C(0.55, 4.2, 0), "Neon", Plan.Braise, true)
	for i = 0, 2 do
		-- Une flamme stylisée, trois fois autour.
		local face = cadre * CFrame.Angles(0, i * math.pi * 2 / 3, 0) * C(0, 1.93, -1.18)
		Plan.bloc(c, V(0.34, 0.34, 0.06), face * CFrame.Angles(0, 0, math.pi / 4), "SmoothPlastic", rouge, true)
	end
	for i = avant + 1, #c.Blocs do
		c.Blocs[i].Baril = n
	end
end

-- Passage : un trou noir dans un mur, au pied de `cadre`, tourné (-Z) vers la pièce. Les passages vont par deux.
function Plan.passages(c: Carte, a: CFrame, b: CFrame, couleur: Color3)
	local n = #c.Passages
	for i, cadre in { a, b } do
		table.insert(c.Passages, { Cadre = cadre, Vers = if i == 1 then n + 2 else n + 1 })
		Plan.bloc(c, V(5.8, 8.8, 0.3), cadre * C(0, 4.4, -0.06), "SmoothPlastic", Color3.fromRGB(6, 5, 3), true)
		-- Le mur se déchire : des bouts de papier de travers, et des traits de lumière.
		for k, x in { { -2.95, 4.2, 0.14, 8.2, 1.6 }, { 2.95, 4.6, 0.1, 8.6, -1.2 }, { 0.2, 8.85, 5.6, 0.12, 1.2 }, { -2.2, 7.2, 0.9, 0.08, -9 }, { 2.3, 1.9, 1.1, 0.08, 5 }, { -2.5, 1.2, 0.7, 0.07, 0 } } do
			Plan.bloc(c, V(x[3], x[4], 0.12), cadre * C(x[1], x[2], -0.2 - k * 0.004) * CFrame.Angles(0, 0, math.rad(x[5])), "Neon", couleur, true)
		end
	end
end

-- Colonne de métal qui tombe, de `haut` à `bas`.
function Plan.chute(c: Carte, haut: Vector3, bas: number, large: number, couleur: Color3)
	local long = haut.Y - bas
	local cadre = C(haut - V(0, long / 2, 0))
	Plan.cylindre(c, large, long, cadre, "Neon", couleur, true)
	table.insert(c.Coulees, { Cadre = cadre, Taille = V(large, long, large), Chute = true, Vitesse = 26 })
	table.insert(c.Gerbes, { Place = haut - V(0, long, 0), Large = large, Force = 1 })
end

type OptionsLampe = { Vers: Vector3?, Ombre: boolean?, Angle: number?, Tube: Vector3?, Clignote: boolean?, Toit: Toit? }
function Plan.lampe(c: Carte, place: Vector3, couleur: Color3, portee: number, force: number, options: OptionsLampe?)
	local o: OptionsLampe = options or {}
	table.insert(c.Lampes, {
		Place = place, Couleur = couleur, Portee = portee, Force = force, Vers = o.Vers, Ombre = o.Ombre, Angle = o.Angle, Tube = o.Tube, Clignote = o.Clignote, Toit = o.Toit,
	})
end

-- Tout ce que `faire` ajoute à la carte n'est là qu'avec ce plafond.
function Plan.sous(c: Carte, toit: Toit, faire: () -> ())
	local blocs, lampes = #c.Blocs, #c.Lampes
	faire()
	for i = blocs + 1, #c.Blocs do
		c.Blocs[i].Toit = toit
	end
	for i = lampes + 1, #c.Lampes do
		c.Lampes[i].Toit = toit
	end
end

-- Ce plafond est-il en place ? `toit` nil : toujours.
function Plan.present(c: Carte, toit: Toit?): boolean
	return toit == nil or (toit == "Haut") == (c.Leve == true)
end

-- Met le plafond haut (combat de boss) ou l'ordinaire. Le serveur et chaque écran le font chacun sur sa copie de la carte.
function Plan.lever(c: Carte, haut: boolean)
	local toits = c.Toits
	if not toits then
		return
	end
	c.Leve = haut
	c.Plafond = if haut then toits.Haut else toits.Bas
	for _, b in c.Blocs do
		if b.Toit then
			b.Casse = if Plan.present(c, b.Toit) then nil else true
		end
	end
end

-- Angle en degrés autour du centre : 0 vers +Z. Renvoie une place à cette distance, tournée vers le centre.
function Plan.autour(degres: number, rayon: number, y: number?): CFrame
	return CFrame.Angles(0, math.rad(degres), 0) * C(0, y or 0, rayon)
end

-- Place tournée vers le centre de la carte.
function Plan.versCentre(p: Vector3): CFrame
	return C(p) * CFrame.Angles(0, math.atan2(p.X, p.Z), 0)
end

-- Tourne sur place.
function Plan.tourner(cadre: CFrame, degres: number): CFrame
	return cadre * CFrame.Angles(0, math.rad(degres), 0)
end

local mesures = {
	HancheVersGenou = Fiche.HancheVersGenou,
	GenouVersCheville = Fiche.GenouVersCheville,
	HauteurPince = Fiche.HauteurPince * Arachnide.EchellePince,
}

local function agrandir(cf: CFrame, k: number): CFrame
	return cf - cf.Position * (1 - k)
end

-- Contour solide d'une patte géante : la cuisse et le tibia.
local function contourPatte(c: Carte, r: Robot, k: number, pose: any, patte: number)
	local cadre = r.Cadre
	for _, x in { { pose.Cuisse, mesures.HancheVersGenou, 0.75 }, { pose.Tibia, mesures.GenouVersCheville, 0.62 } } do
		local os2: Vector2 = x[2]
		local axe = V(os2.X, os2.Y, 0)
		local base: CFrame = cadre * agrandir(x[1], k)
		local milieu = base * CFrame.Angles(0, 0, math.atan2(axe.Y, axe.X)) * C(axe.Magnitude * k / 2, 0, 0)
		local b = Plan.bloc(c, V(axe.Magnitude * k, x[3] * k, x[3] * 0.62 * k), milieu, "Blindage", Plan.Acier)
		b.Contour = true
		sources[b] = { Robot = r, Patte = patte }
	end
end

local function ajouterPatte(liste: { { Segment: string, Cadre: CFrame } }, cote: string, pose: any)
	for _, nom in { "Cuisse", "Tibia", "Pince" } do
		table.insert(liste, { Segment = nom .. cote, Cadre = pose[nom] })
	end
end

-- Patte géante seule : de la hanche au bout de la pince, deux points de la carte. `ouverture` : bascule de la pince.
function Plan.patte(c: Carte, hanche: Vector3, pied: Vector3, k: number, solide: boolean?, ouverture: number?)
	local pose = Cinematique.patte(CFrame.identity, V(0, 0, 0), mesures, (pied - hanche) / k, ouverture or 0)
	local liste = {}
	ajouterPatte(liste, "D", pose)
	local r: Robot = { Cadre = C(hanche), Echelle = k, Segments = liste, Genre = "Patte" }
	table.insert(c.Robots, r)
	if solide then
		contourPatte(c, r, k, pose, 1)
	end
end

export type Pose = {
	Pattes: string?, -- un chiffre par patte, 0 : absente
	Baisse: number?, -- de combien le corps descend, à l'échelle 1
	Penche: CFrame?,
	Rayon: number?, -- écart des pieds
	Tete: CFrame?,
	Lacet: number?, -- où pointe le canon
	Site: number?,
}

-- Robot entier en décor, debout ou affaissé, les pieds au sol. `solide` : ses pattes et son corps arrêtent les robots.
function Plan.robot(c: Carte, cadre: CFrame, k: number, x: Pose?, solide: boolean?)
	local p: Pose = x or {}
	local corps = C(0, Arachnide.HauteurCorps - (p.Baisse or 0), 0) * (p.Penche or CFrame.identity)
	local cou = C(Arachnide.PivotTete)
	local tete = corps * cou * (p.Tete or CFrame.identity) * cou:Inverse()
	local vise = Visee.new({
		PivotTourelle = Arachnide.ReduireTete(Fiche.PivotTourelle),
		InclinaisonTourelle = Fiche.InclinaisonTourelle,
		Tourillon = Fiche.Tourillon,
	}, Arachnide.Visee, 0):avancer(tete, p.Lacet or 0, p.Site or 0.05, 1, true)
	local liste = {
		{ Segment = "Corps", Cadre = corps },
		{ Segment = "Tete", Cadre = tete },
		{ Segment = "Tourelle", Cadre = vise.Tourelle },
		{ Segment = "Canon", Cadre = vise.Canon },
	}
	local robot: Robot = { Cadre = cadre, Echelle = k, Segments = liste, Genre = "Robot" }
	local r = p.Rayon or Arachnide.RayonPied
	for i, patte in Arachnide.Pattes do
		if (p.Pattes or "99999999"):sub(i, i) ~= "0" then
			local pied = V(patte.Hanche.X, 0, patte.Hanche.Z) + V(math.sin(patte.Azimut), 0, -math.cos(patte.Azimut)) * r
			local pose = Cinematique.patte(corps, patte.Hanche, mesures, pied, 0)
			ajouterPatte(liste, patte.Cote, pose)
			if solide then
				contourPatte(c, robot, k, pose, (#liste - 4) // 3)
			end
		end
	end
	if solide then
		-- Corps et tête : deux disques.
		for _, d in { { 5.6, 2.6, 4.7 }, { 5.6, 2, 7.6 } } do
			local b = Plan.cylindre(c, d[1] * k, d[2] * k, cadre * agrandir((if d[3] > 6 then tete else corps) * C(0, d[3], 0), k), "Blindage", Plan.Acier)
			b.Contour = true
			sources[b] = { Robot = robot, Patte = 0 }
		end
	end
	table.insert(c.Robots, robot)
end

-- Pièces à étages qu'on enjambe : leur bas doit rester sous `Marche`, elles grandissent donc moins vers le haut.
local SAGES: { [string]: number } = { Moule = 1, Fourneau = 1.5, Ferraille = 1.28 }

-- Haut d'une pièce posée sur sa base, d'après ses contours ; nil si elle n'est pas posée (roue, tuyau, poisson...).
local function dessus(nom: string): number?
	local haut: number? = nil
	for _, x in CONTOURS[nom] do
		local demi, y = x[2].Y / 2, x[3].Y
		if y - demi < -0.5 then
			return nil
		end
		haut = math.max(haut or 0, y + demi)
	end
	return haut
end

-- Agrandit une carte finie : `k` fois plus large et plus longue. En hauteur, ce qu'on enjambe ou gravit (jusqu'à `seuil`, d'habitude
-- `Marche`) ne change pas ; au-dessus, tout grandit `h` fois (`k` si on ne dit rien : mêmes proportions). Ce qui se touchait se touche encore.
function Plan.agrandir(c: Carte, k: number, hautes: number?, seuil: number?): Carte
	local h: number, bas0: number = hautes or k, seuil or Plan.Marche
	local function monter(y: number): number
		return if y <= bas0 then y else bas0 + (y - bas0) * h
	end
	local function place(p: Vector3): Vector3
		return V(p.X * k, monter(p.Y), p.Z * k)
	end
	local function cadrer(cf: CFrame): CFrame
		return cf.Rotation + place(cf.Position)
	end

	for _, p in c.Pieces do
		local haut = dessus(p.Nom)
		local y = p.Cadre.Position.Y
		local fois = k
		if SAGES[p.Nom] then
			fois = SAGES[p.Nom]
		elseif haut and p.Cadre.UpVector.Y > 0.999 then
			fois = (monter(y + haut * p.Taille.Y) - monter(y)) / (haut * p.Taille.Y)
		end
		p.Cadre, p.Taille = cadrer(p.Cadre), p.Taille * V(k, fois, k)
	end
	local avant: { [Robot]: CFrame } = {}
	for _, r in c.Robots do
		avant[r] = r.Cadre
		r.Cadre, r.Echelle = cadrer(r.Cadre), r.Echelle * k
	end
	for _, b in c.Blocs do
		local source = sources[b]
		if source and source.Piece then
			local p, x = source.Piece, CONTOURS[source.Piece.Nom][source.Rang :: number]
			b.Taille, b.Cadre = x[2] * p.Taille, p.Cadre * C(x[3] * p.Taille) * CFrame.Angles(0, x[4] or 0, 0)
		elseif source and source.Robot then
			local r = source.Robot
			local vu = avant[r]:ToObjectSpace(b.Cadre)
			b.Taille, b.Cadre = b.Taille * k, r.Cadre * (vu.Rotation + vu.Position * k)
		else
			local cf, t = b.Cadre, b.Taille
			local debout = V(math.abs(cf.RightVector.Y), math.abs(cf.UpVector.Y), math.abs(cf.LookVector.Y))
			local axe = if debout.Y > 0.999 then "Y" elseif debout.X > 0.999 then "X" elseif debout.Z > 0.999 then "Z" else nil
			if axe then
				-- Un de ses côtés est vertical : son bas et son haut montent chacun à leur place.
				local demi: number = (t :: any)[axe] / 2
				local bas, haut = monter(cf.Y - demi), monter(cf.Y + demi)
				local v = haut - bas
				b.Taille = V(if axe == "X" then v else t.X * k, if axe == "Y" then v else t.Y * k, if axe == "Z" then v else t.Z * k)
				b.Cadre = cf.Rotation + V(cf.X * k, (bas + haut) / 2, cf.Z * k)
			else
				b.Taille, b.Cadre = t * k, cadrer(cf)
			end
		end
	end
	for _, l in c.Lampes do
		l.Place, l.Portee = place(l.Place), l.Portee * k
		if l.Vers then
			l.Vers = place(l.Vers)
		end
		if l.Tube then
			l.Tube = l.Tube * V(k, 1, k)
		end
	end
	for _, x in c.Coulees do
		if x.Chute then
			local y = x.Cadre.Position.Y
			local bas, haut = monter(y - x.Taille.Y / 2), monter(y + x.Taille.Y / 2)
			x.Cadre = x.Cadre.Rotation + V(x.Cadre.X * k, (bas + haut) / 2, x.Cadre.Z * k)
			x.Taille = V(x.Taille.X * k, haut - bas, x.Taille.Z * k)
		else
			x.Cadre, x.Taille = cadrer(x.Cadre), x.Taille * V(k, 1, k)
		end
	end
	for _, m in c.Marques do
		m.Cadre, m.Large, m.Long = cadrer(m.Cadre), m.Large * k, m.Long * k
	end
	for _, g in c.Gerbes do
		g.Place, g.Large = place(g.Place), g.Large * k
	end
	for _, liste in { c.Departs, c.Pilotes } do
		for i, cf in liste do
			liste[i] = cadrer(cf)
		end
	end
	for _, liste in { c.Largages, c.Tremplins, c.Barils } do
		for i, p in liste do
			liste[i] = place(p)
		end
	end
	for _, l in c.Laves do
		l.Cadre, l.Large, l.Long = cadrer(l.Cadre), l.Large * k, l.Long * k
	end
	for _, p in c.Passages do
		p.Cadre = cadrer(p.Cadre)
	end
	for _, l in c.Tapis do
		l.Cadre, l.Large, l.Long = cadrer(l.Cadre), l.Large * k, l.Long * k
	end
	for _, p in c.Presses do
		p.Cadre = cadrer(p.Cadre)
	end
	if c.Mer then
		c.Mer.Y = monter(c.Mer.Y)
	end
	if c.Flamme then
		c.Flamme.Place, c.Flamme.Taille = place(c.Flamme.Place), c.Flamme.Taille * k
	end
	for i, p in c.Convoi or {} do
		(c.Convoi :: any)[i] = place(p)
	end
	local train = c.Train
	if train then
		train.Cadre, train.Course = cadrer(train.Cadre), train.Course * k
	end
	local e: any = c.Enclos
	c.Enclos = if e.Rayon then { Rayon = e.Rayon * k } else { Min = e.Min * k, Max = e.Max * k }
	c.Zone, c.Limite, c.Bord = place(c.Zone), c.Limite * k, c.Bord * k
	c.Plafond = if c.Plafond then monter(c.Plafond) else nil
	local toits = c.Toits
	if toits then
		c.Toits = { Bas = monter(toits.Bas), Haut = monter(toits.Haut) }
		Plan.lever(c, false)
	end
	c.Ambiance.Air.Densite *= 0.7 -- on doit encore se voir d'un bout à l'autre
	return c
end

return Plan
