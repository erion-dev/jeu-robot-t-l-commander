--!strict
-- Réglages de chaque joueur : touches, sensibilité, viseur, son. Aucun accès au jeu ici : le même code sert à l'écran, au serveur
-- (qui ne garde que ce qui passe par `valider`) et aux tests.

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
	ViseurCouleur: string,
	ViseurTaille: number,
	ViseurTrait: number,
	ViseurEcart: number,
	ViseurOpacite: number,
	ViseurContour: boolean,
	Volume: number,
	ListeTouches: boolean,
	BoutonsTactiles: number,
	Film: boolean,
}

-- Dans l'ordre du menu. Se déplacer reste aux touches de Roblox.
Preferences.Actions = {
	{ Cle = "Frapper", Texte = "Frapper (maintenir : saisir)", Clavier = "MouseButton1", Manette = "ButtonR2" },
	{ Cle = "Laser", Texte = "Laser", Clavier = "MouseButton2", Manette = "ButtonL2" },
	{ Cle = "Saisir", Texte = "Saisir, arracher", Clavier = "E", Manette = "ButtonX" },
	{ Cle = "Bloquer", Texte = "Bloquer", Clavier = "F", Manette = "ButtonL1" },
	{ Cle = "Sauter", Texte = "Sauter, voler", Clavier = "Space", Manette = "ButtonA" },
	{ Cle = "Dash", Texte = "Foncer (dash)", Clavier = "LeftShift", Manette = "ButtonR1" },
	{ Cle = "Mode", Texte = "Changer de laser", Clavier = "C", Manette = "DPadRight" },
	{ Cle = "Grenade", Texte = "Grenade", Clavier = "T", Manette = "DPadUp" },
	{ Cle = "Remettre", Texte = "Se remettre une patte", Clavier = "G", Manette = "DPadDown" },
	{ Cle = "Invoquer", Texte = "Menu du robot IA", Clavier = "B", Manette = "DPadLeft" },
	{ Cle = "Quitter", Texte = "Lâcher / prendre la télécommande", Clavier = "R", Manette = "ButtonY" },
	{ Cle = "Hangar", Texte = "Retour au hangar", Clavier = "L", Manette = "" },
	{ Cle = "Cacher", Texte = "Montrer ou cacher les touches", Clavier = "H", Manette = "ButtonL3" },
	{ Cle = "Reglages", Texte = "Paramètres", Clavier = "P", Manette = "" },
} :: { Action }

Preferences.Formes = { "Rond", "Croix", "CroixPoint", "Point", "Cercle", "Chevron" }
-- Couleurs du viseur : nom gardé, couleur montrée.
Preferences.Couleurs = {
	{ Nom = "Orange", R = 255, V = 122, B = 26 },
	{ Nom = "Blanc", R = 255, V = 255, B = 255 },
	{ Nom = "Vert", R = 60, V = 255, B = 90 },
	{ Nom = "Cyan", R = 40, V = 225, B = 255 },
	{ Nom = "Rouge", R = 255, V = 50, B = 45 },
	{ Nom = "Jaune", R = 255, V = 225, B = 40 },
	{ Nom = "Rose", R = 255, V = 90, B = 210 },
	{ Nom = "Noir", R = 12, V = 13, B = 16 },
}

-- Nombres : valeur de départ, plus petite, plus grande, pas.
Preferences.Nombres = {
	Souris = { Defaut = 1, Min = 0.1, Max = 3, Pas = 0.05 },
	Stick = { Defaut = 1, Min = 0.2, Max = 3, Pas = 0.05 },
	Doigt = { Defaut = 1, Min = 0.2, Max = 3, Pas = 0.05 },
	Champ = { Defaut = 70, Min = 60, Max = 95, Pas = 1 },
	Secousses = { Defaut = 100, Min = 0, Max = 100, Pas = 5 },
	ViseurTaille = { Defaut = 100, Min = 50, Max = 250, Pas = 5 },
	ViseurTrait = { Defaut = 2, Min = 1, Max = 6, Pas = 1 },
	ViseurEcart = { Defaut = 5, Min = 0, Max = 20, Pas = 1 },
	ViseurOpacite = { Defaut = 100, Min = 20, Max = 100, Pas = 5 },
	Volume = { Defaut = 100, Min = 0, Max = 100, Pas = 5 },
	BoutonsTactiles = { Defaut = 100, Min = 70, Max = 140, Pas = 5 },
} :: { [string]: { Defaut: number, Min: number, Max: number, Pas: number } }
Preferences.Bascules = { Inverse = false, ViseurContour = false, ListeTouches = true, Film = true } :: { [string]: boolean }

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

-- Rend des réglages complets et corrects à partir de n'importe quoi : sauvegarde ancienne, message d'un tricheur, rien du tout.
function Preferences.valider(x: any): Valeurs
	local source: any = if type(x) == "table" then x else {}
	local v: any = { Touches = {} }
	for cle, r in Preferences.Nombres do
		v[cle] = nombre(source[cle], r)
	end
	for cle, defaut in Preferences.Bascules do
		v[cle] = if type(source[cle]) == "boolean" then source[cle] else defaut
	end
	v.ViseurForme = if table.find(Preferences.Formes, source.ViseurForme) then source.ViseurForme else Preferences.Formes[1]
	v.ViseurCouleur = Preferences.Couleurs[1].Nom
	for _, c in Preferences.Couleurs do
		if c.Nom == source.ViseurCouleur then
			v.ViseurCouleur = c.Nom
		end
	end
	local touches: any = if type(source.Touches) == "table" then source.Touches else {}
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

function Preferences.couleur(v: Valeurs): (number, number, number)
	for _, c in Preferences.Couleurs do
		if c.Nom == v.ViseurCouleur then
			return c.R, c.V, c.B
		end
	end
	return 255, 122, 26
end

return Preferences
