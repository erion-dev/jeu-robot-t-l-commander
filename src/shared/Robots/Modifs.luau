--!strict
-- Modifications et couleurs d'un robot : ce qu'on choisit au garage, et ce que ça change. Gratuit, et chaque pièce a son défaut.
-- L'équipement voyage dans un seul attribut du robot (`Equipement`, texte de `ecrire`) ; l'outil de chaque patte dans un autre
-- (`Outils`, une lettre par patte), parce qu'une patte arrachée garde le sien et peut être remise sur un autre robot.
-- Calcul pur, commun au serveur et aux écrans, testé hors de Roblox.

export type Equipement = { [string]: string }
export type Outil = {
	Nom: string, Lettre: string, Plus: string, Moins: string,
	Force: number, -- dégâts au corps et à la tête, par rapport à la pince
	Patte: number, -- dégâts aux pattes
	Recharge: number, -- plus grand : plus lent
	Choc: number, -- équilibre perdu en plus
	Poussee: number,
	Perce: number?, -- part des dégâts qui passe à travers la garde (0,2 d'habitude)
	Fin: ("Renverse" | "Court")?, -- troisième coup d'une série, si l'autre n'est pas en garde
	Couleur: Color3?, -- ses étincelles
}
export type Canon = {
	Nom: string, Plus: string, Moins: string,
	Coups: number, Ecart: number, -- salve en rafale
	Force: number, -- dégâts de chaque coup, par rapport au canon d'origine
	Rayon: number, -- pareil, pour le rayon continu
	Poussee: number,
	Recharge: number, -- secondes entre deux salves
	Gros: number, -- taille du projectile à l'écran
	Ralentit: boolean?,
}
export type Turbos = { Nom: string, Plus: string, Moins: string, Vol: number, Plafond: number, Montee: number, Saut: number, Repos: number, Plein: number }
export type Blindage = { Nom: string, Plus: string, Moins: string, Subit: number, Allure: number, Epines: number, Charge: number }
export type Emplacement = { Cle: string, Nom: string, Choix: { string } }

local Modifs = {}

Modifs.Outils = {
	Pince = { Nom = "Pince", Lettre = "P", Plus = "Saisit, arrache et ramasse", Moins = "Coups moyens", Force = 1, Patte = 1, Recharge = 1, Choc = 0, Poussee = 1 },
	Marteau = {
		Nom = "Marteau", Lettre = "M", Plus = "Coups très lourds, le 3e fait tomber", Moins = "Lent, ne saisit rien",
		Force = 1.55, Patte = 1.25, Recharge = 1.4, Choc = 16, Poussee = 1.5, Fin = "Renverse", Couleur = Color3.fromRGB(255, 170, 70),
	},
	Scie = {
		Nom = "Scie", Lettre = "S", Plus = "Coupe les pattes très vite", Moins = "Faible sur le corps, ne saisit rien",
		Force = 0.8, Patte = 1.6, Recharge = 1, Choc = 0, Poussee = 0.6, Couleur = Color3.fromRGB(255, 200, 90),
	},
	Foreuse = {
		Nom = "Foreuse", Lettre = "F", Plus = "Traverse la garde", Moins = "Un peu lente, ne saisit rien",
		Force = 1.1, Patte = 1, Recharge = 1.15, Choc = 4, Poussee = 0.5, Perce = 0.6, Couleur = Color3.fromRGB(255, 190, 80),
	},
	Poing = {
		Nom = "Poing-fusée", Lettre = "G", Plus = "Projette très loin", Moins = "Faible sur les pattes, ne saisit rien",
		Force = 1.2, Patte = 0.75, Recharge = 1.2, Choc = 9, Poussee = 2.4, Couleur = Color3.fromRGB(255, 150, 60),
	},
	Fourche = {
		Nom = "Fourche électrique", Lettre = "E", Plus = "Déséquilibre, le 3e coup paralyse", Moins = "Peu de dégâts, ne saisit rien",
		Force = 0.6, Patte = 0.7, Recharge = 1, Choc = 13, Poussee = 0.8, Fin = "Court", Couleur = Color3.fromRGB(90, 200, 255),
	},
} :: { [string]: Outil }

Modifs.Canons = {
	Standard = { Nom = "Canon laser", Plus = "Équilibré", Moins = "Rien de spécial", Coups = 6, Ecart = 0.1, Force = 1, Rayon = 1, Poussee = 1, Recharge = 6, Gros = 1 },
	Obusier = { Nom = "Obusier", Plus = "2 tirs énormes qui repoussent", Moins = "Long à recharger, rayon faible", Coups = 2, Ecart = 0.5, Force = 3.3, Rayon = 0.75, Poussee = 3, Recharge = 8, Gros = 2 },
	Mitrailleur = { Nom = "Mitrailleur", Plus = "15 tirs à la suite", Moins = "Chaque tir est faible", Coups = 15, Ecart = 0.075, Force = 0.46, Rayon = 0.9, Poussee = 0.4, Recharge = 6.5, Gros = 0.7 },
	Cryo = { Nom = "Canon cryo", Plus = "Gèle : l'autre ralentit", Moins = "Moins de dégâts", Coups = 6, Ecart = 0.1, Force = 0.65, Rayon = 0.7, Poussee = 0.6, Recharge = 6, Gros = 1, Ralentit = true },
} :: { [string]: Canon }
Modifs.Gel = { Allure = 0.6, Duree = 2.2 } -- robot touché par le canon cryo

Modifs.Turbos = {
	Standard = { Nom = "Turbos", Plus = "Équilibrés", Moins = "Rien de spécial", Vol = 3, Plafond = 12, Montee = 9, Saut = 24, Repos = 2.5, Plein = 4 },
	Reacteurs = { Nom = "Gros réacteurs", Plus = "Vole plus haut et plus longtemps", Moins = "Dash plus lent à revenir", Vol = 5, Plafond = 17, Montee = 11, Saut = 24, Repos = 3.2, Plein = 5 },
	Propulseurs = { Nom = "Fusées", Plus = "Dash deux fois plus souvent", Moins = "Vole moins longtemps", Vol = 1.8, Plafond = 11, Montee = 9, Saut = 24, Repos = 1.3, Plein = 4 },
	Verins = { Nom = "Vérins", Plus = "Saute assez haut pour écraser", Moins = "Vole très peu", Vol = 1.2, Plafond = 14, Montee = 8, Saut = 33, Repos = 2.5, Plein = 4 },
} :: { [string]: Turbos }

Modifs.Blindages = {
	Standard = { Nom = "Coque simple", Plus = "Équilibrée", Moins = "Rien de spécial", Subit = 1, Allure = 1, Epines = 0, Charge = 1 },
	Lourd = { Nom = "Blindage lourd", Plus = "Encaisse un quart de dégâts en moins", Moins = "Plus lent", Subit = 0.75, Allure = 0.85, Epines = 0, Charge = 1.2 },
	Leger = { Nom = "Allégé", Plus = "Plus rapide", Moins = "Plus fragile", Subit = 1.2, Allure = 1.15, Epines = 0, Charge = 1 },
	Pointes = { Nom = "Pointes", Plus = "Blesse qui te frappe, dash plus violent", Moins = "Un peu lourd", Subit = 1, Allure = 0.94, Epines = 4, Charge = 1.6 },
} :: { [string]: Blindage }

local OUTILS = { "Pince", "Marteau", "Scie", "Foreuse", "Poing", "Fourche" }
Modifs.Emplacements = {
	{ Cle = "Droite", Nom = "Bras droit", Choix = OUTILS },
	{ Cle = "Gauche", Nom = "Bras gauche", Choix = OUTILS },
	{ Cle = "Canon", Nom = "Canon", Choix = { "Standard", "Obusier", "Mitrailleur", "Cryo" } },
	{ Cle = "Turbos", Nom = "Turbos", Choix = { "Standard", "Reacteurs", "Propulseurs", "Verins" } },
	{ Cle = "Blindage", Nom = "Blindage", Choix = { "Standard", "Lourd", "Leger", "Pointes" } },
} :: { Emplacement }
Modifs.Pattes = { Droite = 1, Gauche = 2 } :: { [string]: number } -- les deux grandes pattes de devant

-- Couleurs : la première de chaque zone est celle d'origine, sans teinte. Pas de blanc : il fait mal aux yeux.
-- `Metal` : couleur métallisée, brillante, qui reflète ce qui l'entoure.
export type Teinte = { Cle: string, Nom: string, Couleur: Color3, Metal: boolean? }
local PEINTURES = {
	{ Cle = "Noir", Nom = "Noir", Couleur = Color3.fromRGB(7, 7, 9) },
	{ Cle = "Rouge", Nom = "Rouge", Couleur = Color3.fromRGB(205, 44, 36) },
	{ Cle = "Bordeaux", Nom = "Bordeaux", Couleur = Color3.fromRGB(104, 16, 30) },
	{ Cle = "Orange", Nom = "Orange", Couleur = Color3.fromRGB(232, 106, 26) },
	{ Cle = "Jaune", Nom = "Jaune", Couleur = Color3.fromRGB(226, 170, 34) },
	{ Cle = "Citron", Nom = "Citron vert", Couleur = Color3.fromRGB(160, 200, 36) },
	{ Cle = "Vert", Nom = "Vert", Couleur = Color3.fromRGB(70, 140, 62) },
	{ Cle = "Foret", Nom = "Vert forêt", Couleur = Color3.fromRGB(22, 66, 38) },
	{ Cle = "Kaki", Nom = "Kaki", Couleur = Color3.fromRGB(112, 114, 72) },
	{ Cle = "Turquoise", Nom = "Turquoise", Couleur = Color3.fromRGB(34, 152, 150) },
	{ Cle = "Ciel", Nom = "Bleu ciel", Couleur = Color3.fromRGB(92, 164, 222) },
	{ Cle = "Bleu", Nom = "Bleu", Couleur = Color3.fromRGB(40, 92, 196) },
	{ Cle = "Nuit", Nom = "Bleu nuit", Couleur = Color3.fromRGB(38, 52, 96) },
	{ Cle = "Violet", Nom = "Violet", Couleur = Color3.fromRGB(116, 62, 186) },
	{ Cle = "Rose", Nom = "Rose", Couleur = Color3.fromRGB(222, 88, 150) },
	{ Cle = "Marron", Nom = "Marron", Couleur = Color3.fromRGB(92, 58, 34) },
	{ Cle = "Sable", Nom = "Sable", Couleur = Color3.fromRGB(180, 150, 104) },
	{ Cle = "Cuivre", Nom = "Cuivre", Couleur = Color3.fromRGB(168, 92, 54) },
	{ Cle = "Or", Nom = "Or", Couleur = Color3.fromRGB(255, 186, 58), Metal = true },
	{ Cle = "OrRose", Nom = "Or rose", Couleur = Color3.fromRGB(236, 146, 124), Metal = true },
	{ Cle = "Bronze", Nom = "Bronze", Couleur = Color3.fromRGB(186, 112, 52), Metal = true },
	{ Cle = "Argent", Nom = "Argent", Couleur = Color3.fromRGB(186, 191, 200), Metal = true },
	{ Cle = "NoirMetal", Nom = "Noir métallisé", Couleur = Color3.fromRGB(26, 27, 33), Metal = true },
	{ Cle = "RougeMetal", Nom = "Rouge métallisé", Couleur = Color3.fromRGB(206, 20, 30), Metal = true },
	{ Cle = "VertMetal", Nom = "Vert métallisé", Couleur = Color3.fromRGB(20, 158, 84), Metal = true },
	{ Cle = "BleuMetal", Nom = "Bleu métallisé", Couleur = Color3.fromRGB(26, 88, 226), Metal = true },
	{ Cle = "VioletMetal", Nom = "Violet métallisé", Couleur = Color3.fromRGB(128, 48, 214), Metal = true },
} :: { Teinte }
local function zone(premiere: Teinte, autres: { Teinte }): { Teinte }
	local liste = { premiere }
	for _, t in autres do
		table.insert(liste, t)
	end
	return liste
end
Modifs.Zones = {
	{
		Cle = "Coque", Nom = "Coque",
		Teintes = zone({ Cle = "Acier", Nom = "Acier", Couleur = Color3.fromRGB(148, 153, 161) }, zone({ Cle = "Charbon", Nom = "Charbon", Couleur = Color3.fromRGB(66, 69, 76) }, PEINTURES)),
	},
	{
		Cle = "Noyau", Nom = "Mécanique",
		Teintes = zone({ Cle = "Graphite", Nom = "Graphite", Couleur = Color3.fromRGB(44, 47, 54) }, zone({ Cle = "Acier", Nom = "Acier", Couleur = Color3.fromRGB(190, 196, 206) }, PEINTURES)),
	},
	{
		Cle = "Lumiere", Nom = "Lumières",
		Teintes = {
			{ Cle = "Orange", Nom = "Orange", Couleur = Color3.fromRGB(255, 122, 24) },
			{ Cle = "Rouge", Nom = "Rouge", Couleur = Color3.fromRGB(255, 45, 35) },
			{ Cle = "Jaune", Nom = "Jaune", Couleur = Color3.fromRGB(255, 205, 40) },
			{ Cle = "Vert", Nom = "Vert", Couleur = Color3.fromRGB(70, 255, 90) },
			{ Cle = "Cyan", Nom = "Cyan", Couleur = Color3.fromRGB(40, 215, 255) },
			{ Cle = "Bleu", Nom = "Bleu", Couleur = Color3.fromRGB(55, 105, 255) },
			{ Cle = "Violet", Nom = "Violet", Couleur = Color3.fromRGB(165, 80, 255) },
			{ Cle = "Rose", Nom = "Rose", Couleur = Color3.fromRGB(255, 80, 190) },
		} :: { Teinte },
	},
} :: { { Cle: string, Nom: string, Teintes: { Teinte } } }

-- Ordre du texte : ajouter seulement à la fin, les choix des joueurs sont gardés sous cette forme.
local ORDRE = { "Droite", "Gauche", "Canon", "Turbos", "Blindage", "Coque", "Noyau", "Lumiere" }
local permis: { [string]: { [string]: Color3 | boolean } } = {}
local metaux: { [string]: boolean } = {}
Modifs.Defaut = {} :: Equipement
for _, e in Modifs.Emplacements do
	permis[e.Cle] = {}
	Modifs.Defaut[e.Cle] = e.Choix[1]
	for _, nom in e.Choix do
		permis[e.Cle][nom] = true
	end
end
for _, z in Modifs.Zones do
	permis[z.Cle] = {}
	Modifs.Defaut[z.Cle] = z.Teintes[1].Cle
	for _, t in z.Teintes do
		permis[z.Cle][t.Cle] = t.Couleur
		metaux[t.Cle] = t.Metal
	end
end

function Modifs.ecrire(e: Equipement): string
	local mots = {}
	for i, cle in ORDRE do
		local choix = e[cle]
		mots[i] = if typeof(choix) == "string" and permis[cle][choix] then choix else Modifs.Defaut[cle]
	end
	return table.concat(mots, ",")
end

-- Équipement complet et permis, quoi qu'on lui donne. Ne pas modifier la table rendue : elle sert à tous.
local lus: { [string]: Equipement } = {}
local combien = 0
function Modifs.lire(texte: any): Equipement
	local cle = if typeof(texte) == "string" and #texte < 200 then texte else ""
	local connu = lus[cle]
	if connu then
		return connu
	end
	local e: Equipement = {}
	do
		local mots: { string } = string.split(cle, ",")
		for i, nom in ORDRE do
			local choix = mots[i] or ""
			e[nom] = if permis[nom][choix] then choix else Modifs.Defaut[nom]
		end
		table.freeze(e)
		if combien > 200 then
			table.clear(lus)
			combien = 0
		end
		lus[cle] = e
		combien += 1
	end
	return e
end

function Modifs.canon(e: Equipement): Canon
	return Modifs.Canons[e.Canon]
end
function Modifs.turbos(e: Equipement): Turbos
	return Modifs.Turbos[e.Turbos]
end
function Modifs.blindage(e: Equipement): Blindage
	return Modifs.Blindages[e.Blindage]
end

-- Couleur d'une zone, vrai si c'est celle d'origine, et vrai si elle est métallisée.
function Modifs.couleur(e: Equipement, zoneCle: string): (Color3, boolean, boolean)
	return permis[zoneCle][e[zoneCle]] :: Color3, e[zoneCle] == Modifs.Defaut[zoneCle], metaux[e[zoneCle]] == true
end

-- Outils des huit pattes, une lettre par patte.
local lettres: { [string]: string } = {}
for nom, o in Modifs.Outils do
	lettres[o.Lettre] = nom
end
Modifs.Pinces = ("P"):rep(8)
function Modifs.outils(e: Equipement): string
	return Modifs.Outils[e.Droite].Lettre .. Modifs.Outils[e.Gauche].Lettre .. ("P"):rep(6)
end
-- Nom de l'outil de la patte `i` ; nil : une pince.
function Modifs.outil(outils: string?, i: number?): string?
	local nom = if outils and i then lettres[outils:sub(i, i)] else nil
	return if nom == "Pince" then nil else nom
end
function Modifs.changer(outils: string, i: number, nom: string?): string
	local o = Modifs.Outils[nom or "Pince"] or Modifs.Outils.Pince
	return outils:sub(1, i - 1) .. o.Lettre .. outils:sub(i + 1)
end

-- Équipement au hasard d'un robot IA : `chance` (0 à 1) de changer chaque pièce. Il choisit toujours ses couleurs.
function Modifs.hasard(chance: number, alea: () -> number): Equipement
	local e: Equipement = {}
	local function tirer(liste: { any }, depuis: number): any
		return liste[math.min(depuis + math.floor(alea() * (#liste - depuis + 1)), #liste)]
	end
	for _, x in Modifs.Emplacements do
		e[x.Cle] = if alea() < chance then tirer(x.Choix, 2) else x.Choix[1]
	end
	for _, z in Modifs.Zones do
		e[z.Cle] = if z.Cle == "Noyau" then z.Teintes[1].Cle else tirer(z.Teintes, 1).Cle
	end
	return e
end

-- Équipement du géant (combat de boss) : ses outils et son canon restent ceux du joueur ; son armure (tools/modeles/boss.py), son noir et
-- ses yeux rouges sont les mêmes pour tous.
function Modifs.geant(e: Equipement): Equipement
	local g = table.clone(e)
	g.Turbos, g.Blindage = "Standard", "Standard"
	g.Coque, g.Noyau, g.Lumiere = "NoirMetal", "Graphite", "Rouge"
	return g
end

-- Pièces 3D à monter (tools/modeles/modifs.py) : modèle, et segment du robot qui les porte.
Modifs.Montages = {
	Canon = { Obusier = { { "Obusier", "Canon" } }, Mitrailleur = { { "Mitrailleur", "Canon" }, { "MitrailleurBarillet", "Canon" } }, Cryo = { { "Cryo", "Canon" } } },
	Turbos = { Reacteurs = { { "Reacteurs", "Corps" } }, Propulseurs = { { "Propulseurs", "Corps" } }, Verins = { { "Verins", "Tibia" } } },
	Blindage = { Lourd = { { "Epaule", "Cuisse" }, { "Plastron", "Corps" } }, Pointes = { { "Pointes", "Cuisse" }, { "Herse", "Corps" } } },
} :: { [string]: { [string]: { { string } } } }
-- L'armure du géant. La griffe remplace un outil : elle ne va que sur une pince.
Modifs.Armure = {
	Corps = { { "BossCrane", "Tete" }, { "BossCouronne", "Corps" }, { "BossGueule", "Corps" } },
	Patte = { { "BossEpaule", "Cuisse" }, { "BossTibia", "Tibia" } },
	Pince = { { "BossGriffe", "Pince" } },
}
-- Pièces d'un outil : la première fixe, l'autre tourne.
Modifs.PiecesOutil = {
	Marteau = { "Marteau" }, Scie = { "Scie", "ScieLame" }, Foreuse = { "Foreuse", "ForeuseForet" }, Poing = { "Poing" }, Fourche = { "Fourche" },
} :: { [string]: { string } }
-- Pièces qui tournent : autour de quel axe de leur place, et à quelle vitesse (radians par seconde) au repos et en action.
Modifs.Tournantes = {
	ScieLame = { Axe = Vector3.new(0, 0, 1), Repos = 6, Vif = 42 },
	ForeuseForet = { Axe = Vector3.new(0, 1, 0), Repos = 4, Vif = 34 },
	MitrailleurBarillet = { Axe = Vector3.new(0, 0, 1), Repos = 0.8, Vif = 30 },
} :: { [string]: { Axe: Vector3, Repos: number, Vif: number } }

return Modifs
