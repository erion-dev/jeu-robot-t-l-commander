--[[
	Menu des modes de jeu et scores à l'écran : fait tourner le vrai code sur un faux écran (lib/ecran), appuie sur tous les boutons, regarde ce
	qui part vers le serveur et ce que le joueur lit.
	  lune run dev/tests/modes.test.luau [vues.json]    (le fichier sert à tools/apercu_menu.py)
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local ecran = require("./lib/ecran")

local rien = function() end
local Enum = roblox.Enum :: any
local HEURE = 5000

local function service(o: any, plus: any): any
	return setmetatable(plus, { __index = o })
end
local moi = 42
local joueur = ecran.creer("Folder", { Name = "Moi", UserId = moi })
local dossier = ecran.creer("Folder")
dossier.Name = "PlayerGui"
dossier.Parent = joueur
local presents = { joueur }
ecran.services.Players = { LocalPlayer = joueur, GetPlayers = function()
	return presents
end }
local horloge = ecran.creer("Folder")
ecran.services.RunService = horloge
local choisi = {}
ecran.services.GuiService = choisi
ecran.services.SoundService = ecran.creer("Folder")
ecran.services.TweenService = { Create = function()
	return { Play = rien }
end }
ecran.services.ContextActionService = { BindAction = rien, BindActionAtPriority = rien, UnbindAction = rien }
ecran.services.UserInputService = service(ecran.creer("Folder"), {
	TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true, MouseIconEnabled = false,
	GetLastInputType = function()
		return Enum.UserInputType.Keyboard
	end,
	GetStringForKeyCode = function()
		return ""
	end,
})
local terrain = ecran.creer("Folder")
ecran.services.Workspace = { Terrain = terrain, GetServerTimeNow = function()
	return HEURE
end, FindFirstChild = function()
	return nil
end }
local bruits: { string } = {}
ecran.modules["src/client/Controllers/SonController.luau"] = { jouer = function(nom)
	table.insert(bruits, nom)
end }
ecran.modules["src/client/Controllers/ZoneController.luau"] = { montrer = rien, cacher = rien }
ecran.modules["src/client/Controllers/ViseeController.luau"] = { liberer = rien }
ecran.modules["src/client/Controllers/ReglagesController.luau"] = { montrer = rien }

local Liste = ecran.charger("src/shared/Cartes/Liste.luau")
local Modes = ecran.charger("src/shared/Modes.luau")
local ici = Liste.Accueil
ecran.modules["src/client/Controllers/DecorController.luau"] = { arene = function()
	return ici ~= Liste.Accueil
end, carte = function()
	return Liste.Cartes[ici]
end }

local parties = ecran.creer("Folder")
local arenes = {}
for _, nom in Liste.Ordre do
	if nom ~= Liste.Accueil then
		local f = ecran.creer("Folder")
		f.Name = nom
		f.Parent = parties
		table.insert(arenes, nom)
	end
end
ecran.communs.Parties = parties
local function evenement(nom: string): any
	local o = ecran.creer("Folder", { Name = nom, FireServer = function(_, ...)
		table.insert(ecran.envois, { nom, ... })
	end })
	ecran.communs[nom] = o
	return o
end
local invoquer = evenement("Invoquer")
evenement("Partie")

local Preferences = ecran.charger("src/client/Controllers/PreferencesController.luau")
Preferences.demarrer()
local Partie = ecran.charger("src/client/Controllers/PartieController.luau")
Partie.demarrer()
local Menu = ecran.charger("src/client/Controllers/MenuController.luau")
Menu.demarrer()
local guiMenu, guiPartie = dossier:WaitForChild("MenuRobot"), dossier:WaitForChild("Partie")
local cadre, ouvrir = guiMenu:WaitForChild("Menu"), guiMenu:WaitForChild("Ouvrir")

local function battre()
	ecran.tirer(horloge, "Heartbeat", 0.1)
end
local function aller(nom: string)
	ici = nom
	joueur:SetAttribute("Carte", nom)
	battre()
end
local fiche: any = nil
-- Une fiche comme le serveur les écrit.
local function ecrire(valeurs: { [string]: any })
	for _, nom in arenes do
		local f = parties:WaitForChild(nom)
		for cle in f:GetAttributes() do
			f:SetAttribute(cle, nil)
		end
	end
	for cle, x in valeurs do
		fiche:SetAttribute(cle, x)
	end
	local os_clock = os.clock() + 0.11
	while os.clock() < os_clock do -- l'écran lit la fiche dix fois par seconde
	end
	battre()
end
local function appuyer(nom: string): any
	local b = cadre:WaitForChild(nom)
	assert(b.Visible, `bouton {nom} caché`)
	table.clear(ecran.envois)
	ecran.tirer(b, "Activated")
	return ecran.envois[1]
end
local function ouvert()
	if not cadre.Visible then
		ecran.tirer(ouvrir, "Activated")
	end
	assert(cadre.Visible, "le menu ne s'ouvre pas")
end
local vues: { any } = {}
local function photo(nom: string, ...: any)
	local arbre = { Classe = "ScreenGui", Enfants = {}, Size = { 1, 0, 1, 0 }, Position = { 0, 0, 0, 0 }, AnchorPoint = { 0, 0 }, BackgroundTransparency = 1, Visible = true }
	for _, gui in { ... } do
		for _, e in ecran.arbre(gui).Enfants do
			table.insert(arbre.Enfants, e)
		end
	end
	table.insert(vues, { Nom = nom, Bas = 0, Arbre = arbre })
end
local function dansLeCadre(o: any)
	for _, e in o:GetChildren() do
		if e:IsA("GuiObject") and e.Visible then
			local p, t = e.Position, e.Size
			assert(p.X.Offset >= 0 and p.Y.Offset >= 0 and p.X.Offset + t.X.Offset <= o.Size.X.Offset and p.Y.Offset + t.Y.Offset <= o.Size.Y.Offset, `{e.Name} dépasse du menu`)
		end
	end
end
-- Deux boutons visibles ne se recouvrent jamais.
local function separes(o: any)
	local liste = {}
	for _, e in o:GetChildren() do
		if e:IsA("GuiButton") and e.Visible then
			for _, a in liste do
				local dx = math.min(a.Position.X.Offset + a.Size.X.Offset, e.Position.X.Offset + e.Size.X.Offset) - math.max(a.Position.X.Offset, e.Position.X.Offset)
				local dy = math.min(a.Position.Y.Offset + a.Size.Y.Offset, e.Position.Y.Offset + e.Size.Y.Offset) - math.max(a.Position.Y.Offset, e.Position.Y.Offset)
				assert(dx <= 0 or dy <= 0, `{a.Name} et {e.Name} se recouvrent`)
			end
			table.insert(liste, e)
		end
	end
end

-- ---- Dans le hangar : chaque mode, chaque niveau, chaque arène
aller(Liste.Accueil)
assert(ouvrir.Text:find("JOUER"), ouvrir.Text)
fiche = parties:WaitForChild("Arene")
for i, mode in Modes.Liste do
	ouvert()
	appuyer(mode.Cle)
	appuyer(ecran.charger("src/shared/Robots/Difficultes.luau")[(i - 1) % 4 + 1].Nom)
	local nom = arenes[(i - 1) % #arenes + 1]
	appuyer(nom)
	dansLeCadre(cadre)
	separes(cadre)
	if mode.Cle == "Equipes" then
		photo("Hangar", guiMenu)
	end
	local e = appuyer("Lancer")
	assert(e and e[1] == "Partie" and e[2] == "Lancer" and e[3] == mode.Cle and e[4] == (i - 1) % 4 + 1 and e[5] == nom, `{mode.Nom} : {serde.encode("json", e)}`)
	assert(not cadre.Visible, "le menu reste ouvert")
end
ecrire({ Mode = "Royale", Etat = "Jeu", Fin = HEURE, Meneur = 7 })
ouvert()
appuyer("Arene")
assert(cadre:WaitForChild("Lancer").Text == "REJOINDRE : BATTLE ROYALE", cadre:WaitForChild("Lancer").Text)
appuyer("Lancer")

-- ---- Dans une arène
ecrire({})
aller("Arene")
ouvert()
assert(not cadre:WaitForChild("Casse").Visible and not cadre:WaitForChild("Retirer").Visible)
appuyer("Libre")
appuyer("Extrême")
assert(cadre:WaitForChild("Lancer").Text == "INVOQUER UN ROBOT : EXTRÊME", cadre:WaitForChild("Lancer").Text)
local e = appuyer("Lancer")
assert(e[1] == "Invoquer" and e[2] == 4)
invoquer:SetAttribute("Niveau_Arene", 4)
ouvert()
separes(cadre)
dansLeCadre(cadre)
photo("Dans une arène, un robot IA invoqué", guiMenu)
assert(appuyer("Retirer")[2] == 0)
invoquer:SetAttribute("Niveau_Arene", 0)
ouvert()
appuyer("Survie")
photo("Dans une arène, la survie", guiMenu)
assert(appuyer("Lancer")[3] == "Survie")

-- ---- Une partie : ce que dit l'écran, et le bouton du menu à chaque moment
local BASE = { Mode = "Duel", Meneur = moi, Manche = 1, Score1 = 1, Score2 = 0, Titre1 = "Léa", Titre2 = "Vérin", Vivants = 2, Total = 2, Depuis = HEURE - 42, [`Camp_{moi}`] = 1, [`Points_{moi}`] = 1 }
local function partie(plus: { [string]: any })
	local x: { [string]: any } = table.clone(BASE)
	for cle, valeur in plus do
		x[cle] = if valeur == "rien" then nil else valeur
	end
	ecrire(x)
end
local function texte(nom: string): string
	local t = guiPartie:WaitForChild(nom)
	return if t.Visible then t.Text else ""
end
partie({ Etat = "Attente", Fin = HEURE + 8, Manche = 0 })
photo("On attend les autres", guiMenu, guiPartie)
ouvert()
assert(appuyer("Lancer")[2] == "Commencer")
table.clear(bruits)
for n = 3, 1, -1 do
	partie({ Etat = "Compte", Fin = HEURE + n - 0.1 })
	assert(texte("Grand") == tostring(n), texte("Grand"))
end
photo("Compte à rebours", guiMenu, guiPartie)
partie({ Etat = "Jeu", Depuis = HEURE - 0.2 })
assert(texte("Grand") == "COMBAT !")
partie({ Etat = "Jeu" })
assert(texte("Grand") == "" and texte("Petit") == "" and texte("Rejouer") == "")
photo("Duel", guiMenu, guiPartie)
ouvert()
assert(appuyer("Lancer")[2] == "Arreter")
partie({ Etat = "Pause", Gagnant = "2", Fin = HEURE + 3 })
assert(texte("Grand") == "MANCHE PERDUE")
partie({ Etat = "Fin", Gagnant = "1", Score1 = 2, GagnantTitre = "Léa", [`Rang_{moi}`] = 1 })
assert(texte("Grand") == "VICTOIRE" and texte("Rejouer") ~= "")
photo("Victoire", guiMenu, guiPartie)
assert(table.concat(bruits, " ") == "Compte Compte Compte Depart Victoire", table.concat(bruits, " "))
table.clear(ecran.envois)
ecran.tirer(guiPartie:WaitForChild("Rejouer"), "Activated")
assert(ecran.envois[1][2] == "Rejouer")
partie({ Etat = "Fin", Gagnant = "2", GagnantTitre = "Vérin", [`Camp_{moi}`] = "rien" })
assert(texte("Grand") == "VÉRIN GAGNE", texte("Grand"))
partie({ Mode = "Equipes", Etat = "Jeu", Score1 = 4, Score2 = 7, [`Camp_{moi}`] = 2 })
photo("Équipes, dans l'autre camp", guiMenu, guiPartie)
partie({ Mode = "Roi", Etat = "Jeu", Score1 = 21, Score2 = 38, Tient = 1 })
photo("Roi de la zone", guiMenu, guiPartie)
partie({ Mode = "Royale", Etat = "Jeu", Vivants = 5, Total = 8, [`Camp_{moi}`] = 0, Depuis = HEURE - 10 })
photo("Battle royale", guiMenu, guiPartie)
partie({ Mode = "Royale", Etat = "Fin", Gagnant = "IA_Arene_8", GagnantTitre = "Étincelle", Vivants = 1, Total = 8, [`Camp_{moi}`] = 0, [`Rang_{moi}`] = 3 })
assert(texte("Grand") == "3e SUR 8" and texte("Petit") == "Étincelle gagne la partie")
photo("Battle royale, perdu", guiMenu, guiPartie)
partie({ Mode = "Chacun", Etat = "Jeu", Premier = "Chalumeau", PremierPoints = 4, Total = 6, [`Camp_{moi}`] = 0 })
photo("Chacun pour soi", guiMenu, guiPartie)
partie({ Mode = "Survie", Etat = "Pause", Manche = 4, Vivants = 0, Fin = HEURE + 3 })
photo("Survie", guiMenu, guiPartie)

-- Quelqu'un d'autre a lancé la partie : on ne peut pas l'arrêter.
local autre = ecran.creer("Folder")
autre:SetAttribute("Carte", "Arene")
table.insert(presents, autre)
partie({ Etat = "Jeu", Meneur = 7 })
ouvert()
assert(cadre:WaitForChild("Lancer").Text == "PARTIE EN COURS : DUEL")
assert(appuyer("Lancer") == nil and cadre.Visible, "un bouton inactif agit")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
ecrire({})
assert(not guiPartie:WaitForChild("Barre").Visible and texte("Grand") == "")

if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", vues))
end
print("modes : OK")
