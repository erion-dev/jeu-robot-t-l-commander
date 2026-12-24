--!strict
-- Réglages de chaque joueur : touches, sensibilité, viseur, son. Aucun accès au jeu ici : le même code sert à l'écran, au serveur
-- (qui ne garde que ce qui passe par `valider`) et aux tests.

local Modifs = require(script.Parent.Parent.Robots.Modifs)

local Preferences = {}

export type Appareil = "Clavier" | "Manette"
export type Touches = { Clavier: string, Manette: string } -- nom d'un KeyCode ou d'un bouton de souris ; "" : aucune
export type Action = { Cle: string, Texte: string, Clavier: string, Manette: string }
export type Valeurs = {
	Touches: { [string]: Touches },
	Souris: number,
	Stick: number,
	Doigt: number,
	Inverse: boolean,
	Champ: number,
	Secousses: number,
	ViseurForme: string,
	ViseurAvecImage: boolean, -- une image Roblox à la place de la forme
	ViseurImage: number, -- son identifiant ; 0 : aucune choisie
	ViseurImageTaille: number, -- à part : beaucoup d'images ont une grande marge vide
	ViseurImageCouleur: boolean, -- l'image prend la couleur du viseur
	ViseurCouleur: string,
	ViseurTeinte: number, -- la couleur « Perso »
	ViseurVif: number,
	ViseurClair: number,
	ViseurPointCouleur: string,
	ViseurTaille: number,
	ViseurLongueur: number,
	ViseurTrait: number,
	ViseurEcart: number,
	ViseurPoint: number, -- 0 : celui de la forme, si elle en a un
	ViseurContour: number,
	ViseurOpacite: number,
	ViseurRotation: number,
	ViseurTourne: number,
	ViseurBouge: number,
	ViseurGris: boolean,
	ViseurTouche: boolean,
	ViseurToucheTaille: number,
	ViseurToucheForme: number, -- 1 à 4 : Viseur.Touches
	ViseurContourCouleur: string, -- « Pareil » : noir, ou blanc sous un viseur sombre
	ViseurEnnemi: string, -- couleur quand on vise un robot ; « Pareil » : ne change pas
	ViseurHalo: number,
	ViseurBat: number, -- il grossit et rétrécit doucement
	ViseurRecul: number, -- il saute quand on tire
	ViseurHauteur: number, -- étiré : plus haut que large, ou l'inverse
	ViseursGardes: { string }, -- codes des trois viseurs que le joueur garde ; "" : place libre
	Volume: number,
	ListeTouches: boolean,
	BoutonsTactiles: number,
	Effets: number, -- 1 selon l'appareil, 2 moins, 3 tous (Appareil)
	Film: boolean,
	Sang: boolean, -- voir du sang quand un joueur est tué
	Robot: string, -- ses modifications et ses couleurs (texte de Modifs.ecrire), choisies au garage
}

-- Dans l'ordre du menu. Se déplacer reste aux touches de Roblox.
Preferences.Actions = {
	{ Cle = "Frapper", Texte = "Frapper (maintenir : saisir)", Clavier = "MouseButton1", Manette = "ButtonR2" },
	{ Cle = "Laser", Texte = "Laser", Clavier = "MouseButton2", Manette = "ButtonL2" },
	{ Cle = "Saisir", Texte = "Saisir, arracher", Clavier = "E", Manette = "ButtonX" },
	{ Cle = "Bloquer", Texte = "Bloquer", Clavier = "F", Manette = "ButtonL1" },
	{ Cle = "Sauter", Texte = "Sauter, voler", Clavier = "Space", Manette = "ButtonA" },
	{ Cle = "Dash", Texte = "Foncer (dash)", Clavier = "Q", Manette = "ButtonB" }, -- Q : par sa place, la touche A d'un clavier français
	{ Cle = "Sprint", Texte = "Courir (maintenir)", Clavier = "LeftShift", Manette = "ButtonR1" },
	{ Cle = "Mode", Texte = "Changer de laser", Clavier = "C", Manette = "DPadRight" },
	{ Cle = "Capacite", Texte = "Capacité du robot", Clavier = "R", Manette = "ButtonR3" },
	{ Cle = "Grenade", Texte = "Grenade", Clavier = "T", Manette = "DPadUp" },
	{ Cle = "Remettre", Texte = "Remettre une patte, piloter une carcasse", Clavier = "G", Manette = "DPadDown" },
	{ Cle = "Emote", Texte = "Émotes", Clavier = "V", Manette = "ButtonY" },
	{ Cle = "Invoquer", Texte = "Menu des modes de jeu", Clavier = "B", Manette = "DPadLeft" },
	{ Cle = "Hangar", Texte = "Retour au hangar", Clavier = "L", Manette = "" },
	{ Cle = "Cacher", Texte = "Montrer ou cacher les touches", Clavier = "H", Manette = "ButtonL3" },
	{ Cle = "Reglages", Texte = "Paramètres", Clavier = "P", Manette = "" },
} :: { Action }

-- Formes et couleurs : toujours ajouter à la fin, un code de viseur (`Viseur.code`) les donne par leur rang.
Preferences.Formes = {
	"Rond", "Croix", "CroixPoint", "Point", "Cercle", "Chevron", "Te", "Diagonale", "Lunette", "Radar", "Hexagone", "Losange", "Triangle",
	"Crochets", "Fleches", "Carre", "Cible", "Etoile", "Arcs", "Trident", "Graduee", "Points", "DoubleChevron", "Helice", "Arachnide",
}
-- Couleurs du viseur : nom gardé, couleur montrée. « Perso » vient de ViseurTeinte, ViseurVif et ViseurClair ; « ArcEnCiel » change sans arrêt.
Preferences.Couleurs = {
	{ Nom = "Orange", R = 255, V = 122, B = 26 },
	{ Nom = "Blanc", R = 255, V = 255, B = 255 },
	{ Nom = "Vert", R = 60, V = 255, B = 90 },
	{ Nom = "Cyan", R = 40, V = 225, B = 255 },
	{ Nom = "Rouge", R = 255, V = 50, B = 45 },
	{ Nom = "Jaune", R = 255, V = 225, B = 40 },
	{ Nom = "Rose", R = 255, V = 90, B = 210 },
	{ Nom = "Noir", R = 12, V = 13, B = 16 },
	{ Nom = "Violet", R = 160, V = 90, B = 255 },
	{ Nom = "Perso", R = 255, V = 255, B = 255 },
	{ Nom = "ArcEnCiel", R = 255, V = 70, B = 70 },
	{ Nom = "Or", R = 255, V = 196, B = 64 },
	{ Nom = "Menthe", R = 120, V = 255, B = 205 },
	{ Nom = "Bleu", R = 60, V = 110, B = 255 },
}
Preferences.Pareil = "Pareil" -- le point central garde la couleur du viseur
-- Les couleurs qui peuvent rester « pareilles ».
Preferences.Secondes = { "ViseurPointCouleur", "ViseurContourCouleur", "ViseurEnnemi" }
Preferences.Gardes = 3 -- viseurs qu'un joueur peut garder

Preferences.ImageMax = 1e15 -- un identifiant Roblox reste bien en dessous

-- Nombres : valeur de départ, plus petite, plus grande, pas.
Preferences.Nombres = {
	Souris = { Defaut = 1, Min = 0.1, Max = 3, Pas = 0.05 },
	Stick = { Defaut = 1, Min = 0.2, Max = 3, Pas = 0.05 },
	Doigt = { Defaut = 1, Min = 0.2, Max = 3, Pas = 0.05 },
	Champ = { Defaut = 70, Min = 60, Max = 95, Pas = 1 },
	Secousses = { Defaut = 100, Min = 0, Max = 100, Pas = 5 },
	ViseurTeinte = { Defaut = 80, Min = 0, Max = 360, Pas = 5 },
	ViseurVif = { Defaut = 80, Min = 0, Max = 100, Pas = 5 },
	ViseurClair = { Defaut = 100, Min = 0, Max = 100, Pas = 5 },
	ViseurTaille = { Defaut = 100, Min = 50, Max = 300, Pas = 5 },
	ViseurImageTaille = { Defaut = 100, Min = 25, Max = 1000, Pas = 25 },
	ViseurLongueur = { Defaut = 9, Min = 2, Max = 30, Pas = 1 },
	ViseurTrait = { Defaut = 2, Min = 1, Max = 10, Pas = 1 },
	ViseurEcart = { Defaut = 5, Min = 0, Max = 40, Pas = 1 },
	ViseurPoint = { Defaut = 0, Min = 0, Max = 14, Pas = 1 },
	ViseurContour = { Defaut = 0, Min = 0, Max = 4, Pas = 1 },
	ViseurRotation = { Defaut = 0, Min = 0, Max = 180, Pas = 5 },
	ViseurTourne = { Defaut = 0, Min = -100, Max = 100, Pas = 10 },
	ViseurBouge = { Defaut = 0, Min = 0, Max = 100, Pas = 10 },
	ViseurToucheTaille = { Defaut = 100, Min = 50, Max = 200, Pas = 10 },
	ViseurOpacite = { Defaut = 100, Min = 20, Max = 100, Pas = 5 },
	ViseurToucheForme = { Defaut = 1, Min = 1, Max = 4, Pas = 1 },
	ViseurHalo = { Defaut = 0, Min = 0, Max = 100, Pas = 10 },
	ViseurBat = { Defaut = 0, Min = 0, Max = 100, Pas = 10 },
	ViseurRecul = { Defaut = 0, Min = 0, Max = 100, Pas = 10 },
	ViseurHauteur = { Defaut = 100, Min = 50, Max = 150, Pas = 5 },
	Volume = { Defaut = 100, Min = 0, Max = 100, Pas = 5 },
	BoutonsTactiles = { Defaut = 100, Min = 70, Max = 140, Pas = 5 },
	Effets = { Defaut = 1, Min = 1, Max = 3, Pas = 1 },
} :: { [string]: { Defaut: number, Min: number, Max: number, Pas: number } }
Preferences.Bascules = {
	Inverse = false, ViseurAvecImage = false, ViseurImageCouleur = false, ViseurGris = true, ViseurTouche = true, ListeTouches = true, Film = true, Sang = true,
} :: { [string]: boolean }

-- Touches qu'on peut choisir. Les autres servent à marcher (W A S D et flèches, selon leur place sur le clavier) ou à Roblox
-- (Échap, Tab, /, F9, F11, F12).
local permises: { [string]: { [string]: boolean } } = { Clavier = {}, Manette = {} }
do
	for lettre in ("BCEFGHIJKLMNOPQRTUVXYZ"):gmatch(".") do
		permises.Clavier[lettre] = true
	end
	for _, nom in {
		"MouseButton1", "MouseButton2", "MouseButton3", "Space", "LeftShift", "RightShift", "LeftControl", "RightControl", "LeftAlt",
		"RightAlt", "CapsLock", "Return", "Backspace", "Insert", "Delete", "Home", "End", "PageUp", "PageDown", "Quote", "Comma",
		"Period", "Minus", "Equals", "LeftBracket", "RightBracket", "BackSlash", "Semicolon", "Backquote", "F1", "F2", "F3", "F4",
		"F5", "F6", "F7", "F8",
	} do
		permises.Clavier[nom] = true
	end
	for _, chiffre in { "Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine" } do
		permises.Clavier[chiffre] = true
		permises.Clavier[`Keypad{chiffre}`] = true
	end
	for _, nom in {
		"ButtonA", "ButtonB", "ButtonX", "ButtonY", "ButtonL1", "ButtonR1", "ButtonL2", "ButtonR2", "ButtonL3", "ButtonR3", "DPadUp",
		"DPadDown", "DPadLeft", "DPadRight",
	} do
		permises.Manette[nom] = true
	end
end

function Preferences.permise(appareil: Appareil, touche: string): boolean
	return permises[appareil][touche] == true
end

function Preferences.defaut(): Valeurs
	return Preferences.valider(nil)
end

local function nombre(x: any, r: { Defaut: number, Min: number, Max: number, Pas: number }): number
	if type(x) ~= "number" or x ~= x then
		return r.Defaut
	end
	-- Toujours sur un cran : pas de nombre à rallonge à l'écran ni dans la sauvegarde.
	local cran = math.round((math.clamp(x, r.Min, r.Max) - r.Min) / r.Pas) * r.Pas + r.Min
	return math.round(math.min(cran, r.Max) * 100) / 100
end

-- Une sauvegarde d'avant la course : le dash y a encore la touche qui sert maintenant à courir. Il prend sa nouvelle touche, si elle est
-- libre ; un dash que le joueur a mis ailleurs ne bouge pas.
local DEPLACEES = {
	{ Appareil = "Clavier", Avant = "LeftShift", Apres = "Q" },
	{ Appareil = "Manette", Avant = "ButtonR1", Apres = "ButtonB" },
}
local function actuelles(touches: any): any
	if touches.Sprint ~= nil or type(touches.Dash) ~= "table" then
		return touches
	end
	local dash = table.clone(touches.Dash)
	for _, x in DEPLACEES do
		local appareil = x.Appareil
		local libre = true
		for _, paire in touches do
			libre = libre and not (type(paire) == "table" and paire[appareil] == x.Apres)
		end
		if dash[appareil] == x.Avant and libre then
			dash[appareil] = x.Apres
		end
	end
	local neuves = table.clone(touches)
	neuves.Dash = dash
	return neuves
end

-- Rend des réglages complets et corrects à partir de n'importe quoi : sauvegarde ancienne, message d'un tricheur, rien du tout.
function Preferences.valider(x: any): Valeurs
	local source: any = if type(x) == "table" then x else {}
	local v: any = { Touches = {} }
	for cle, r in Preferences.Nombres do
		v[cle] = nombre(source[cle], r)
	end
	if source.ViseurContour == true then
		v.ViseurContour = 1 -- une sauvegarde d'avant : c'était oui ou non
	end
	for cle, defaut in Preferences.Bascules do
		v[cle] = if type(source[cle]) == "boolean" then source[cle] else defaut
	end
	v.ViseurForme = if table.find(Preferences.Formes, source.ViseurForme) then source.ViseurForme else Preferences.Formes[1]
	v.ViseurCouleur = Preferences.Couleurs[1].Nom
	for _, cle in Preferences.Secondes do
		v[cle] = Preferences.Pareil
	end
	for _, c in Preferences.Couleurs do
		if c.Nom == source.ViseurCouleur then
			v.ViseurCouleur = c.Nom
		end
		for _, cle in Preferences.Secondes do
			if c.Nom == source[cle] then
				v[cle] = c.Nom
			end
		end
	end
	local gardes: any = if type(source.ViseursGardes) == "table" then source.ViseursGardes else {}
	v.ViseursGardes = {}
	for i = 1, Preferences.Gardes do
		local code = tostring(gardes[i])
		v.ViseursGardes[i] = if #code <= 200 and code:match("^MR1%.[%d%.%-]+$") then code else ""
	end
	local image = source.ViseurImage
	v.ViseurImage = if type(image) == "number" and image >= 1 and image < Preferences.ImageMax and image % 1 == 0 then image else 0
	v.ViseurAvecImage = v.ViseurAvecImage and v.ViseurImage > 0
	v.Robot = Modifs.ecrire(Modifs.lire(source.Robot))
	local touches: any = actuelles(if type(source.Touches) == "table" then source.Touches else {})
	for _, appareil in { "Clavier", "Manette" } :: { Appareil } do
		local prises: { [string]: boolean } = {}
		local choisies: { [string]: string } = {}
		for _, a in Preferences.Actions do
			local paire = touches[a.Cle]
			local t = if type(paire) == "table" then paire[appareil] else nil
			if t == "" then
				choisies[a.Cle] = ""
			elseif type(t) == "string" and permises[appareil][t] and not prises[t] then
				choisies[a.Cle] = t
				prises[t] = true
			end
		end
		-- Ce qui manque reprend sa touche de départ, si personne ne l'a prise.
		for _, a in Preferences.Actions do
			local t = choisies[a.Cle]
			if not t then
				local depart = (a :: any)[appareil] :: string
				t = if prises[depart] then "" else depart
				prises[t] = t ~= ""
			end
			v.Touches[a.Cle] = v.Touches[a.Cle] or {}
			v.Touches[a.Cle][appareil] = t
		end
	end
	return v
end

-- Action qui a déjà cette touche.
function Preferences.actionDe(v: Valeurs, appareil: Appareil, touche: string): string?
	for _, a in Preferences.Actions do
		if touche ~= "" and (v.Touches[a.Cle] :: any)[appareil] == touche then
			return a.Cle
		end
	end
	return nil
end

-- Donne cette touche à cette action. Si une autre l'avait, elle reçoit l'ancienne en échange. false : touche interdite.
function Preferences.assigner(v: Valeurs, cle: string, appareil: Appareil, touche: string): (boolean, string?)
	local paire: any = v.Touches[cle]
	if not paire or not permises[appareil][touche] then
		return false, nil
	end
	local autre = Preferences.actionDe(v, appareil, touche)
	if autre == cle then
		return true, nil
	end
	if autre then
		(v.Touches[autre] :: any)[appareil] = paire[appareil]
	end
	paire[appareil] = touche
	return true, autre
end

-- Couleur du viseur, ou de `nom` : rouge, vert, bleu de 0 à 255.
function Preferences.couleur(v: Valeurs, nom: string?): (number, number, number)
	local voulue = nom or v.ViseurCouleur
	if voulue == "Perso" then
		local vif, clair = v.ViseurVif / 100, v.ViseurClair / 100
		local function canal(n: number): number
			local k = (n + v.ViseurTeinte / 60) % 6
			return math.round((clair - clair * vif * math.clamp(math.min(k, 4 - k), 0, 1)) * 255)
		end
		return canal(5), canal(3), canal(1)
	end
	for _, c in Preferences.Couleurs do
		if c.Nom == voulue then
			return c.R, c.V, c.B
		end
	end
	return 255, 122, 26
end

return Preferences
