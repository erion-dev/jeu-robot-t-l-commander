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

export type Bloc = {
	Forme: "Bloc" | "Cylindre" | "Coin", -- un cylindre est debout
	Cadre: CFrame,
	Taille: Vector3,
	Matiere: string, -- nom d'une matière du jeu (Plan.Matieres) ou de Roblox
	Teinte: Color3,
	Solide: boolean,
	Contour: boolean?, -- contour d'une pièce du décor : caché dès que la pièce est dessinée
	Barriere: boolean?, -- invisible ; arrête les robots et les joueurs, pas les tirs
	Reflet: number?, -- brillance, 0 à 1 (flaque)
	Verre: number?, -- transparence, 0 à 1 (vitre, surface de l'eau)
}
export type Piece = { Nom: string, Cadre: CFrame, Taille: Vector3, Teinte: Color3?, Lueur: Color3?, Anime: string? }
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
}
export type Enclos = { Rayon: number } | { Min: Vector2, Max: Vector2 } -- rond, ou rectangle (X, Z)
-- `Vers` : l'arène où il mène. Sans elle, c'est le portail des modes de jeu : on reste au hangar, et le menu s'ouvre (MenuController).
export type Porte = { Vers: string?, Cadre: CFrame, Taille: number }
-- Métal en fusion : une surface qui coule vers +Z de son cadre (`Chute` : une colonne debout qui tombe).
export type Coulee = { Cadre: CFrame, Taille: Vector3, Chute: boolean, Vitesse: number }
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
	Gerbes: { Gerbe },
	Departs: { CFrame }, -- places de départ des robots, au sol, tournées vers le centre
	Pilotes: { CFrame }, -- où se tiennent les joueurs
	Largages: { Vector3 }, -- où tombent les armes
	Zone: Vector3, -- milieu de la zone à tenir (mode Roi de la zone) : dégagé sur 10 studs autour
	Ambiance: any,
	Plafond: number?, -- hauteur du plafond ; nil : à ciel ouvert
	Eau: boolean?, -- sous l'eau : on retombe lentement (Turbo)
}

local Plan = {
	Marche = 2.6,
	Couvert = 4.6,
	-- Nos matières et celle de Roblox qu'elles remplacent (tools/envoyer_modele.py).
	Matieres = { Pont = "Metal", Blindage = "Metal", Beton = "Concrete", Grille = "Metal", Terre = "Ground", Tole = "CorrodedMetal", Sable = "Sand", Papier = "Fabric", Moquette = "Fabric", Dalle = "Concrete" } :: { [string]: string },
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
}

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
		Gerbes = {},
		Departs = {},
		Pilotes = {},
		Largages = {},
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
		for _, x in CONTOURS[nom] do
			local b = Plan.bloc(c, x[2] * k, cadre * C(x[3] * k) * CFrame.Angles(0, x[4] or 0, 0), "Blindage", Plan.Acier)
			b.Forme, b.Contour = x[1], true
		end
	end
	return p
end

-- Rivière de métal en fusion, à plat, qui coule vers +Z de `cadre` (le dessus du métal est à la hauteur du cadre).
function Plan.canal(c: Carte, cadre: CFrame, large: number, long: number, couleur: Color3, vitesse: number)
	Plan.bloc(c, V(large, 0.5, long), cadre * C(0, -0.25, 0), "Neon", couleur, true)
	table.insert(c.Coulees, { Cadre = cadre, Taille = V(large, 0.05, long), Chute = false, Vitesse = vitesse })
end

-- Colonne de métal qui tombe, de `haut` à `bas`.
function Plan.chute(c: Carte, haut: Vector3, bas: number, large: number, couleur: Color3)
	local long = haut.Y - bas
	local cadre = C(haut - V(0, long / 2, 0))
	Plan.cylindre(c, large, long, cadre, "Neon", couleur, true)
	table.insert(c.Coulees, { Cadre = cadre, Taille = V(large, long, large), Chute = true, Vitesse = 26 })
	table.insert(c.Gerbes, { Place = haut - V(0, long, 0), Large = large, Force = 1 })
end

type OptionsLampe = { Vers: Vector3?, Ombre: boolean?, Angle: number?, Tube: Vector3?, Clignote: boolean? }
function Plan.lampe(c: Carte, place: Vector3, couleur: Color3, portee: number, force: number, options: OptionsLampe?)
	local o: OptionsLampe = options or {}
	table.insert(c.Lampes, {
		Place = place, Couleur = couleur, Portee = portee, Force = force, Vers = o.Vers, Ombre = o.Ombre, Angle = o.Angle, Tube = o.Tube, Clignote = o.Clignote,
	})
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
local function contourPatte(c: Carte, cadre: CFrame, k: number, pose: any)
	for _, x in { { pose.Cuisse, mesures.HancheVersGenou, 0.75 }, { pose.Tibia, mesures.GenouVersCheville, 0.62 } } do
		local os2: Vector2 = x[2]
		local axe = V(os2.X, os2.Y, 0)
		local base: CFrame = cadre * agrandir(x[1], k)
		local milieu = base * CFrame.Angles(0, 0, math.atan2(axe.Y, axe.X)) * C(axe.Magnitude * k / 2, 0, 0)
		Plan.bloc(c, V(axe.Magnitude * k, x[3] * k, x[3] * 0.62 * k), milieu, "Blindage", Plan.Acier).Contour = true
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
	table.insert(c.Robots, { Cadre = C(hanche), Echelle = k, Segments = liste, Genre = "Patte" })
	if solide then
		contourPatte(c, C(hanche), k, pose)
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
	local r = p.Rayon or Arachnide.RayonPied
	for i, patte in Arachnide.Pattes do
		if (p.Pattes or "99999999"):sub(i, i) ~= "0" then
			local pied = V(patte.Hanche.X, 0, patte.Hanche.Z) + V(math.sin(patte.Azimut), 0, -math.cos(patte.Azimut)) * r
			local pose = Cinematique.patte(corps, patte.Hanche, mesures, pied, 0)
			ajouterPatte(liste, patte.Cote, pose)
			if solide then
				contourPatte(c, cadre, k, pose)
			end
		end
	end
	if solide then
		-- Corps et tête : deux disques.
		for _, d in { { 5.6, 2.6, 4.7 }, { 5.6, 2, 7.6 } } do
			local b = Plan.cylindre(c, d[1] * k, d[2] * k, cadre * agrandir((if d[3] > 6 then tete else corps) * C(0, d[3], 0), k), "Blindage", Plan.Acier)
			b.Contour = true
		end
	end
	table.insert(c.Robots, { Cadre = cadre, Echelle = k, Segments = liste, Genre = "Robot" })
end

return Plan
