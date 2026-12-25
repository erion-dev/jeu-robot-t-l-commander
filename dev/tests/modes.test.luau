--[[
	Barre du vote en bas de l'écran, menu du combat libre et scores : fait tourner le vrai code sur un faux écran (lib/ecran), appuie sur tous les boutons, regarde ce
	qui part vers le serveur et ce que le joueur lit.
	  lune run dev/tests/modes.test.luau [vues.json]    (le fichier sert à tools/apercu_menu.py)
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")
local roblox = require("@lune/roblox")
local ecran = require("./lib/ecran")

local rien = function() end
local Enum = roblox.Enum :: any
local HEURE = 5000

local function service(o: any, plus: any): any
	return setmetatable(plus, { __index = o })
end
local moi = 42
local personnage = ecran.creer("Model")
local corps = ecran.creer("Part", { Name = "HumanoidRootPart" })
corps.Parent = personnage
local joueur = ecran.creer("Folder", { Name = "Moi", UserId = moi, Character = personnage })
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
ecran.services.TweenService = { Create = function(_, o, _, buts) -- on est tout de suite à l'arrivée
	return { Play = function()
		for cle, x in buts do
			o[cle] = x
		end
	end }
end }
ecran.services.ContextActionService = { BindAction = rien, BindActionAtPriority = rien, UnbindAction = rien }
local entrees = ecran.creer("Folder")
ecran.services.UserInputService = service(entrees, {
	TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true, MouseIconEnabled = false,
	GetLastInputType = function()
		return Enum.UserInputType.Keyboard
	end,
	GetStringForKeyCode = function()
		return ""
	end,
})
local terrain = ecran.creer("Folder")
local dossierRobots = ecran.creer("Folder")
ecran.services.Workspace = { Terrain = terrain, GetServerTimeNow = function()
	return HEURE
end, FindFirstChild = function(_, nom)
	return if nom == "Robots" then dossierRobots else nil
end }
local bruits: { string } = {}
ecran.modules["src/client/Controllers/SonController.luau"] = { jouer = function(nom)
	table.insert(bruits, nom)
end }
ecran.modules["src/client/Controllers/EffetsController.luau"] = {}
ecran.modules["src/client/Controllers/ZoneController.luau"] = { montrer = rien, cacher = rien }
local libre, pilote = false, false -- la souris est rendue au joueur ; il pilote un robot
ecran.modules["src/client/Controllers/ViseeController.luau"] = { liberer = function(oui)
	libre = oui
end, tir = function()
	return if pilote then {} else nil
end }
ecran.modules["src/client/Controllers/ReglagesController.luau"] = { montrer = rien }

local Liste = ecran.charger("src/shared/Cartes/Liste.luau")
local Modes = ecran.charger("src/shared/Modes.luau")
local PartieVue = ecran.charger("src/client/Controllers/PartieVue.luau")
local ici = Liste.Accueil
ecran.modules["src/client/Controllers/DecorController.luau"] = { arene = function()
	return ici ~= Liste.Accueil
end, carte = function()
	return Liste.Cartes[ici]
end, preparer = function() end }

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
evenement("Vote")
local scrutin = ecran.creer("Folder", { Name = "Scrutin" })
ecran.communs.Scrutin = scrutin

local Preferences = ecran.charger("src/client/Controllers/PreferencesController.luau")
Preferences.demarrer()
local Partie = ecran.charger("src/client/Controllers/PartieController.luau")
Partie.demarrer()
local Barre = ecran.charger("src/client/Controllers/VoteController.luau")
Barre.demarrer()
local Menu = ecran.charger("src/client/Controllers/MenuController.luau")
Menu.demarrer()
local guiMenu, guiPartie, guiVote = dossier:WaitForChild("MenuRobot"), dossier:WaitForChild("Partie"), dossier:WaitForChild("Vote")
local barre, fichePartie, pastille = guiVote:WaitForChild("Barre"), guiVote:WaitForChild("Fiche"), guiVote:WaitForChild("Pastille")
local cadre, ouvrir = guiMenu:WaitForChild("Menu"), guiMenu:WaitForChild("Ouvrir")

task.delay(30, function() -- le menu guette le portail sans fin : une erreur ne doit pas laisser le test ouvert
	print("modes : bloqué")
	process.exit(1)
end)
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
	table.insert(vues, { Nom = nom, Bas = 0, Taille = { 1280, 720 }, Arbre = arbre })
end
-- Gauche, haut, droite et bas d'un objet, dans son parent.
local function bords(e: any, o: any): (number, number, number, number)
	local l, h = o.Size.X.Offset, o.Size.Y.Offset
	local large, haut = e.Size.X.Scale * l + e.Size.X.Offset, e.Size.Y.Scale * h + e.Size.Y.Offset
	local x = e.Position.X.Scale * l + e.Position.X.Offset - e.AnchorPoint.X * large
	local y = e.Position.Y.Scale * h + e.Position.Y.Offset - e.AnchorPoint.Y * haut
	return x, y, x + large, y + haut
end
local function dansLeCadre(o: any)
	for _, e in o:GetChildren() do
		if e:IsA("GuiObject") and e.Visible then
			local x, y, x2, y2 = bords(e, o)
			assert(x >= 6 and y >= 6 and x2 <= o.Size.X.Offset - 6 and y2 <= o.Size.Y.Offset - 6, `{e.Name} dépasse du menu`)
		end
	end
end
-- Deux boutons visibles ne se recouvrent jamais.
local function separes(o: any)
	local liste = {}
	for _, e in o:GetChildren() do
		if e:IsA("GuiButton") and e.Visible then
			local x, y, x2, y2 = bords(e, o)
			for _, a in liste do
				assert(math.min(a[4], x2) <= math.max(a[2], x) or math.min(a[5], y2) <= math.max(a[3], y), `{a[1]} et {e.Name} se recouvrent`)
			end
			table.insert(liste, { e.Name, x, y, x2, y2 })
		end
	end
end

-- Le vote, comme le serveur l'écrit ; l'écran le relit cinq fois par seconde.
local function voter(valeurs: { [string]: any })
	for cle in scrutin:GetAttributes() do
		scrutin:SetAttribute(cle, nil)
	end
	for cle, x in valeurs do
		scrutin:SetAttribute(cle, x)
	end
	task.wait(0.25)
end
local function cliquer(o: any): any
	assert(o.Visible, `{o.Name} caché`)
	table.clear(ecran.envois)
	ecran.tirer(o, "Activated")
	return ecran.envois[1]
end
local function montre(): string
	return table.concat({ if barre.Visible then "Barre" else "", if fichePartie.Visible then "Fiche" else "", if pastille.Visible then "Pastille" else "" })
end
local function cartons(): { any }
	local liste = {}
	for _, e in barre:GetChildren() do
		if e:IsA("GuiButton") and e.Visible and (Modes.ParCle[e.Name] or Liste.Cartes[e.Name]) and e.Name ~= "Libre" then
			table.insert(liste, e)
		end
	end
	return liste
end
local function taper(touche: any)
	ecran.tirer(entrees, "InputBegan", { KeyCode = touche, UserInputType = Enum.UserInputType.Keyboard }, false)
end
local function gros(): string
	return cadre:WaitForChild("Lancer").Texte.Text
end
local function ecrit(o: any, morceau: string): boolean
	for _, t in ecran.tous(o, "TextLabel") do
		if t.Text:find(morceau, 1, true) then
			return true
		end
	end
	return false
end

-- ---- Au hangar, la barre du bas : chaque mode, puis chaque arène, d'un clic
aller(Liste.Accueil)
fiche = parties:WaitForChild("Arene")
voter({ Etat = "Mode", Votants = 0, Fin = HEURE + 14 })
assert(montre() == "Barre" and #cartons() == #Modes.Liste - 1, `{montre()}, {#cartons()} modes`)
assert(barre.AnchorPoint.Y == 1 and barre.Position.Y.Scale == 1, "la barre n'est pas en bas")
assert(barre:WaitForChild("Titre").Text == "VOTE : LE MODE" and barre:WaitForChild("Compte").Text == "14 s", barre:WaitForChild("Titre").Text)
assert(barre:WaitForChild("Robots").Texte.Text == "Robots IA : sans", "des robots IA sont choisis d'avance")
dansLeCadre(barre)
separes(barre)
photo("Vote du mode, hangar", guiMenu, guiVote)
for _, b in cartons() do
	local e = cliquer(b)
	assert(e and e[1] == "Vote" and e[2] == "Voter" and e[3] == "Mode" and e[4] == b.Name, serde.encode("json", e))
	ecran.tirer(b, "MouseEnter")
	assert(barre:WaitForChild("Dire").Text == Modes.ParCle[b.Name].Texte, `la règle de {b.Name} n'est pas écrite`)
	ecran.tirer(b, "MouseLeave")
end
-- Un chiffre du clavier vote aussi.
table.clear(ecran.envois)
taper(Enum.KeyCode.Two)
assert(ecran.envois[1] and ecran.envois[1][4] == cartons()[2].Name, "les chiffres ne votent pas")
-- Seul et sans robots : on le dit.
joueur:SetAttribute("VoteMode", "Duel")
voter({ Etat = "Mode", Votants = 1, Fin = HEURE + 14, Mode_Duel = 1, Robots_0 = 1 })
assert(ecrit(barre, "Tu es seul ici"), "seul et sans robots, rien ne le dit")
local e = cliquer(barre:WaitForChild("Robots"))
assert(e[3] == "Robots" and e[4] == 1, serde.encode("json", e))
joueur:SetAttribute("VoteRobots", 4)
assert(barre.Robots.Texte.Text == "Robots IA : extrême" and cliquer(barre.Robots)[4] == 0 and not ecrit(barre, "Tu es seul ici"), barre.Robots.Texte.Text)
joueur:SetAttribute("VoteRobots", nil)
for _ = 1, 2 do
	table.insert(presents, ecran.creer("Folder"))
end
voter({ Etat = "Mode", Votants = 3, Fin = HEURE + 9, Mode_Duel = 1, Mode_Royale = 2, Robots_0 = 3 })
assert(barre.Duel.Voix.Visible and barre.Duel.Voix:FindFirstChildWhichIsA("TextLabel").Text == "1" and barre.Duel.Choisi.Visible and not barre.Survie.Voix.Visible and not barre.Royale.Choisi.Visible, "voix mal comptées")
photo("Vote du mode, trois votes", guiMenu, guiVote)
-- L'arène ensuite : seulement celles du cycle.
joueur:SetAttribute("VoteMode", nil)
local proposees = {}
for i = 1, math.min(6, #arenes) do
	proposees[i] = arenes[i]
end
voter({ Etat = "Carte", Votants = 0, Fin = HEURE + 12, Mode = "Royale", Arenes = table.concat(proposees, ",") })
assert(barre.Titre.Text == "BATTLE ROYALE : L'ARÈNE" and #cartons() == #proposees, `{barre.Titre.Text}, {#cartons()} arènes`)
dansLeCadre(barre)
separes(barre)
for _, b in cartons() do
	e = cliquer(b)
	assert(e[3] == "Carte" and e[4] == b.Name and table.find(proposees, b.Name), serde.encode("json", e))
	ecran.tirer(b, "MouseEnter")
	assert(barre.Dire.Text == Liste.Cartes[b.Name].Texte)
	ecran.tirer(b, "MouseLeave")
end
photo("Vote de l'arène", guiMenu, guiVote)
-- On la replie : une pastille ; elle le reste au cycle suivant, puis on la déplie.
cliquer(barre:WaitForChild("Plier"))
assert(montre() == "Pastille", montre())
voter({ Etat = "Mode", Votants = 0, Fin = HEURE + 14 })
assert(montre() == "Pastille" and pastille.Texte.Text == "Vote : le mode · 14 s", pastille.Texte.Text)
photo("Repliée", guiMenu, guiVote)
cliquer(pastille:WaitForChild("Agir"))
assert(montre() == "Barre", montre())
-- La partie se joue ailleurs : on la rejoint d'un clic, sans avoir voté.
ecrire({ Mode = "Equipes", Etat = "Attente", Fin = HEURE + 9, Meneur = 7 })
voter({ Etat = "Partie", Votants = 0, Mode = "Equipes", Carte = "Arene", Robots = 0 })
assert(montre() == "Fiche" and fichePartie.Titre.Text == PartieVue.majuscules(Modes.ParCle.Equipes.Nom) and ecrit(fichePartie, "dans 9 s"), fichePartie.Sous.Text)
dansLeCadre(fichePartie)
separes(fichePartie)
ecrire({ Mode = "Equipes", Etat = "Jeu", Meneur = 7 })
task.wait(0.25)
assert(fichePartie.Rejoindre.Texte.Text == "REJOINDRE" and ecrit(fichePartie, "Tu joues dès que tu arrives"), fichePartie.Regle.Text)
photo("Rejoindre la partie", guiMenu, guiVote)
e = cliquer(fichePartie.Rejoindre)
assert(e[1] == "Vote" and e[2] == "Rejoindre")
-- Sauf un battle royale lancé : on regarde.
ecrire({ Mode = "Royale", Etat = "Jeu", Meneur = 7 })
voter({ Etat = "Partie", Votants = 0, Mode = "Royale", Carte = "Arene", Robots = 0 })
assert(fichePartie.Rejoindre.Texte.Text == "REGARDER" and ecrit(fichePartie, "Une seule vie"), fichePartie.Regle.Text)
photo("Battle royale lancé", guiMenu, guiVote)
ecrire({ Mode = "Survie", Etat = "Jeu", Meneur = 7 })
voter({ Etat = "Partie", Votants = 0, Mode = "Survie", Carte = "Arene", Robots = 0 })
assert(fichePartie.Rejoindre.Texte.Text == "REJOINDRE" and ecrit(fichePartie, "prochaine vague"), fichePartie.Regle.Text)
-- Petit écran : deux rangées, dans l'écran ; une fois qu'on a voté, elle se replie.
local grandEcran = ecran.taille
do
	ecran.taille = roblox.Vector2.new(844, 354)
	voter({ Etat = "Mode", Votants = 2, Mode_Roi = 2, Fin = HEURE + 14 })
	ecran.tirer(guiVote, "@AbsoluteSize")
	local k = barre:FindFirstChildWhichIsA("UIScale").Scale
	assert(montre() == "Barre" and barre.Size.X.Offset * k <= 844 - 24 and barre.Size.Y.Offset * k <= 354 * 0.43, `{barre.Size.X.Offset * k} x {barre.Size.Y.Offset * k}`)
	dansLeCadre(barre)
	separes(barre)
	photo("Vote du mode, petit écran", guiMenu, guiVote)
	vues[#vues].Taille = { 844, 354 }
	voter({ Etat = "Carte", Votants = 0, Fin = HEURE + 12, Mode = "Royale", Arenes = table.concat(proposees, ",") })
	dansLeCadre(barre)
	separes(barre)
	photo("Vote de l'arène, petit écran", guiMenu, guiVote)
	vues[#vues].Taille = { 844, 354 }
	cliquer(cartons()[1])
	joueur:SetAttribute("VoteCarte", cartons()[1].Name)
	task.wait(0.25)
	assert(montre() == "Pastille" and pastille.Texte.Text:find("^Voté : "), pastille.Texte.Text)
	joueur:SetAttribute("VoteCarte", nil)
	ecran.taille = grandEcran
	ecran.tirer(guiVote, "@AbsoluteSize")
end

-- ---- Le menu du combat libre : chaque arène, chaque force de robots
local FORCES = { "Sans", "Facile", "Normal", "Difficile", "Extrême" }
voter({ Etat = "Mode", Votants = 0, Fin = HEURE + 14 })
assert(montre() == "Barre")
ecran.tirer(barre:WaitForChild("Libre"), "Activated")
assert(cadre.Visible and montre() == "", "la barre n'ouvre pas le combat libre")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
assert(montre() == "Barre", "la barre ne revient pas")
for i, nom in arenes do
	ouvert()
	appuyer(FORCES[(i - 1) % 5 + 1])
	appuyer(nom)
	dansLeCadre(cadre)
	separes(cadre)
	assert(ecrit(cadre, Liste.Cartes[nom].Texte), `{nom} : sa particularité n'est pas écrite`)
	assert(gros() == `ENTRER : {Liste.Cartes[nom].Titre}`, gros())
	if i == 4 then
		photo("Combat libre", guiMenu, guiVote)
	end
	e = appuyer("Lancer")
	assert(e and e[1] == "Vote" and e[2] == "Libre" and e[3] == nom and not cadre.Visible, serde.encode("json", e))
end
for i = 1, 5 do -- cinq forces au moins, même avec moins d'arènes
	ouvert()
	appuyer(FORCES[i])
	assert(cadre:WaitForChild(FORCES[i]).Choisi.Visible)
end
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")

-- ---- Dans une arène, seul
presents[2], presents[3] = nil, nil
ecrire({})
voter({ Etat = "Mode", Votants = 0, Fin = HEURE + 14 })
aller("Arene")
-- On pilote : le vote n'est qu'une pastille, au-dessus des jauges. Le déplier rend la souris ; voter la garde, un clic à côté la reprend.
pilote = true
task.wait(0.25)
assert(montre() == "Pastille" and pastille.Position.Y.Offset < -90 and not libre, montre())
photo("Dans une arène, repliée", guiMenu, guiVote)
assert(Barre.basculer() and montre() == "Barre" and libre, "le vote ne se déplie pas dans une arène")
assert(cliquer(cartons()[3])[2] == "Voter" and libre)
ecran.tirer(entrees, "InputBegan", { KeyCode = Enum.KeyCode.Unknown, UserInputType = Enum.UserInputType.MouseButton1 }, false)
assert(montre() == "Pastille" and not libre, "un clic à côté ne rend pas la main au robot")
pilote = false
ouvert()
assert(not cadre:WaitForChild("Retirer").Visible)
appuyer("Arene")
appuyer("Sans")
assert(gros() == "CHOISIS UN ROBOT IA" and appuyer("Lancer") == nil, gros())
appuyer("Extrême")
assert(gros() == "INVOQUER UN ROBOT : EXTRÊME", gros())
e = appuyer("Lancer")
assert(e[1] == "Invoquer" and e[2] == 4, serde.encode("json", e))
invoquer:SetAttribute("Niveau_Arene", 4)
ouvert()
separes(cadre)
dansLeCadre(cadre)
photo("Dans une arène, un robot IA invoqué", guiMenu, guiVote)
assert(appuyer("Retirer")[2] == 0)
invoquer:SetAttribute("Niveau_Arene", 0)
-- La partie du vote est ailleurs : ce menu y mène aussi.
voter({ Etat = "Partie", Votants = 0, Mode = "Survie", Carte = "Casse", Robots = 0 })
ouvert()
appuyer("Casse")
assert(gros() == `REJOINDRE LA PARTIE : {Liste.Cartes.Casse.Titre}`, gros())
appuyer("Arene")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
voter({ Etat = "Mode", Votants = 0, Fin = HEURE + 14 })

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
	return if not t.Visible then "" elseif t:IsA("GuiButton") then t.Texte.Text else t.Text
end
partie({ Etat = "Attente", Fin = HEURE + 8, Manche = 0 })
task.wait(0.25)
assert(montre() == "" and not Barre.basculer(), "le vote se montre pendant notre partie")
photo("On attend les autres", guiPartie, guiVote, guiMenu)
ouvert()
assert(appuyer("Lancer")[2] == "Commencer")
-- Personne en face, sans robots IA : c'est dit, et on peut arrêter d'attendre.
partie({ Etat = "Attente", Fin = HEURE - 2, Manche = 0, Manque = true })
assert(texte("Petit"):find("Personne en face"), texte("Petit"))
photo("Personne en face", guiPartie, guiVote, guiMenu)
ouvert()
assert(appuyer("Lancer")[2] == "Arreter")
ouvert()
table.clear(bruits)
for n = 3, 1, -1 do
	partie({ Etat = "Compte", Fin = HEURE + n - 0.1 })
	assert(texte("Grand") == tostring(n), texte("Grand"))
end
assert(not cadre.Visible, "le menu cache le départ")
photo("Compte à rebours", guiPartie, guiMenu)
partie({ Etat = "Jeu", Depuis = HEURE - 0.2 })
assert(texte("Grand") == "COMBAT !")
partie({ Etat = "Jeu" })
assert(texte("Grand") == "" and texte("Petit") == "")
photo("Duel", guiPartie, guiMenu)
ouvert()
assert(appuyer("Lancer")[2] == "Arreter")
partie({ Etat = "Pause", Gagnant = "2", Fin = HEURE + 3 })
assert(texte("Grand") == "MANCHE PERDUE")
partie({ Etat = "Fin", Gagnant = "1", Score1 = 2, GagnantTitre = "Léa", [`Rang_{moi}`] = 1 })
assert(texte("Grand") == "VICTOIRE")
photo("Victoire", guiPartie, guiMenu)
assert(table.concat(bruits, " ") == "Compte Compte Compte Depart Victoire", table.concat(bruits, " "))
-- Le vote suivant est lancé : la barre se déplie après le résultat, une seule fois.
partie({ Etat = "Jeu" })
voter({ Etat = "Mode", Votants = 0, Fin = HEURE + 14 })
partie({ Etat = "Fin", Gagnant = "1", Score1 = 2, GagnantTitre = "Léa", [`Rang_{moi}`] = 1 })
task.wait(2.3)
assert(montre() == "Pastille", "la barre cache le résultat")
task.wait(1.4)
assert(montre() == "Barre" and libre and not cadre.Visible, "le vote suivant ne s'affiche pas")
photo("Vote après une partie", guiPartie, guiVote, guiMenu)
Barre.basculer()
task.wait(0.5)
assert(montre() == "Pastille" and not libre, "la barre se rouvre toute seule")
Barre.basculer()
partie({ Etat = "Compte", Fin = HEURE + 3 })
task.wait(0.25)
assert(montre() == "" and not libre, "la partie commence, le vote garde la souris")
partie({ Etat = "Fin", Gagnant = "2", GagnantTitre = "Vérin", [`Camp_{moi}`] = "rien" })
assert(texte("Grand") == "VÉRIN GAGNE", texte("Grand"))
partie({ Mode = "Equipes", Etat = "Jeu", Score1 = 4, Score2 = 7, [`Camp_{moi}`] = 2 })
photo("Équipes, dans l'autre camp", guiPartie, guiMenu)
partie({ Mode = "Roi", Etat = "Jeu", Score1 = 21, Score2 = 38, Tient = 1 })
photo("Roi de la zone", guiPartie, guiMenu)
partie({ Mode = "Royale", Etat = "Jeu", Vivants = 5, Total = 8, [`Camp_{moi}`] = 0, Depuis = HEURE - 10 })
photo("Battle royale", guiPartie, guiMenu)
partie({ Mode = "Royale", Etat = "Fin", Gagnant = "IA_Arene_8", GagnantTitre = "Étincelle", Vivants = 1, Total = 8, [`Camp_{moi}`] = 0, [`Rang_{moi}`] = 3 })
assert(texte("Grand") == "3e SUR 8" and texte("Petit") == "Étincelle gagne la partie")
photo("Battle royale, perdu", guiPartie, guiMenu)
-- Téléphone : un résultat ne s'écrit pas sur les scores.
ecran.taille = roblox.Vector2.new(667, 339)
ecran.tirer(guiPartie, "@AbsoluteSize")
local barreHaut, bandeau = guiPartie:WaitForChild("Barre"), guiPartie:WaitForChild("Bande")
assert(bandeau.Position.Y.Offset - bandeau.Size.Y.Offset / 2 >= barreHaut.Position.Y.Offset + barreHaut.Size.Y.Offset * barreHaut:FindFirstChildWhichIsA("UIScale").Scale, "le résultat recouvre les scores")
photo("Téléphone", guiPartie, guiMenu)
vues[#vues].Taille = { 667, 339 }
ecran.taille = grandEcran
ecran.tirer(guiPartie, "@AbsoluteSize")
partie({ Mode = "Chacun", Etat = "Jeu", Premier = "Chalumeau", PremierPoints = 4, Total = 6, [`Camp_{moi}`] = 0 })
photo("Chacun pour soi", guiPartie, guiMenu)
partie({ Mode = "Survie", Etat = "Pause", Manche = 4, Vivants = 0, Fin = HEURE + 3 })
photo("Survie", guiPartie, guiMenu)

-- Le combat de boss : contre lui, avec sa vie sous les scores ; puis à sa place.
do
	local geant = ecran.creer("Model", { Name = "Robot_7" })
	for cle, x in { Tete = 20, Corps = 0, Taille = 2.8 } do
		geant:SetAttribute(cle, x)
	end
	geant.Parent = dossierRobots
	local cadreBoss = guiPartie:WaitForChild("Barre"):WaitForChild("Boss")
	local boss = { Mode = "Boss", Score1 = 0, Score2 = 3, But = 10, Boss = "Robot_7", BossTitre = "ZéphyrDesAbysses", Debout = 4, Vivants = 5, Total = 6 }
	local function bataille(plus: { [string]: any })
		local x = table.clone(boss)
		for cle, valeur in plus do
			x[cle] = valeur
		end
		partie(x)
	end
	bataille({ Etat = "Compte", Fin = HEURE + 5, Score2 = 0 })
	assert(texte("Grand") == "COMBAT DE BOSS" and texte("Petit"):find("ZéphyrDesAbysses est le robot géant"), texte("Petit"))
	photo("Combat de boss, le départ", guiPartie, guiMenu)
	bataille({ Etat = "Jeu" })
	assert(cadreBoss.Visible and ecrit(cadreBoss, "BOSS · ZÉPHYR") and ecrit(cadreBoss, "20 %") and ecrit(guiPartie, "3/10") and ecrit(guiPartie, "4"), "la vie du boss")
	photo("Combat de boss", guiPartie, guiMenu)
	-- En rage : sa barre change de couleur, sans message.
	local function plein(): any
		return cadreBoss:WaitForChild("Jauge"):WaitForChild("Plein").ImageColor3
	end
	local calme = plein()
	geant:SetAttribute("Rage", true)
	bataille({ Etat = "Jeu" })
	assert(plein() ~= calme and not texte("Grand"):find("RAGE"), "la barre du boss en rage")
	geant:SetAttribute("Rage", nil)
	bataille({ Etat = "Jeu" })
	assert(plein() == calme, "la barre du boss reste rouge")
	bataille({ Etat = "Fin", Gagnant = "1" })
	assert(texte("Grand") == "VICTOIRE" and texte("Petit") == "Le robot géant est détruit" and not cadreBoss.Visible, texte("Petit"))
	bataille({ Etat = "Fin", Gagnant = "2", Score2 = 10 })
	assert(texte("Grand") == "DÉFAITE" and texte("Petit") == "Il a détruit 10 robots", texte("Petit"))
	bataille({ Etat = "Fin", Gagnant = "2", [`Camp_{moi}`] = "rien" })
	assert(texte("Grand") == "LE BOSS GAGNE" and texte("Petit") == "Il a tenu jusqu'au bout", texte("Grand"))
	bataille({ Etat = "Compte", Fin = HEURE + 5, [`Camp_{moi}`] = 2 })
	assert(texte("Grand") == "TU ES LE BOSS" and texte("Petit"):find("sauf le sol"), texte("Grand"))
	photo("Combat de boss, c'est toi", guiPartie, guiMenu)
	-- Sur un petit téléphone, la vie du géant et ce qui vient dessous ne se recouvrent pas.
	ecran.taille = roblox.Vector2.new(667, 339)
	bataille({ Etat = "Jeu", [`Camp_{moi}`] = 2 })
	ecran.tirer(guiPartie, "@AbsoluteSize")
	assert(ecrit(cadreBoss, "TA VIE"))
	local barreHaut2 = guiPartie:WaitForChild("Barre")
	local k = barreHaut2:FindFirstChildWhichIsA("UIScale").Scale
	assert(guiPartie:WaitForChild("Suivant").Position.Y.Offset >= barreHaut2.Position.Y.Offset + (cadreBoss.Position.Y.Offset + cadreBoss.Size.Y.Offset) * k, "le bouton du public recouvre la vie du boss")
	photo("Combat de boss, téléphone", guiPartie, guiMenu)
	vues[#vues].Taille = { 667, 339 }
	bataille({ Etat = "Fin", Gagnant = "1", [`Camp_{moi}`] = 2 })
	assert(texte("Grand") == "DÉFAITE" and texte("Petit") == "Ton robot géant est détruit", texte("Petit"))
	ecran.taille = grandEcran
	ecran.tirer(guiPartie, "@AbsoluteSize")
	geant.Parent = nil
end

-- Quelqu'un d'autre a lancé la partie : on ne peut pas l'arrêter.
local autre = ecran.creer("Folder")
autre:SetAttribute("Carte", "Arene")
table.insert(presents, autre)
partie({ Etat = "Jeu", Meneur = 7 })
ouvert()
assert(gros() == "PARTIE EN COURS", gros())
partie({ Etat = "Attente", Fin = HEURE + 8, Manche = 0, Meneur = 7 })
ouvert()
assert(gros() == "ÇA VA COMMENCER", gros())
assert(appuyer("Lancer") == nil and cadre.Visible, "un bouton inactif agit")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
ecrire({})
assert(not guiPartie:WaitForChild("Barre").Visible and texte("Grand") == "")

if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", vues))
end

-- Le portail du milieu, dans le hangar, fait rejoindre la partie quand on le traverse ; il faut en ressortir pour qu'il serve encore.
table.clear(presents)
table.insert(presents, joueur)
aller(Liste.Accueil)
local hangar = Liste.Cartes[Liste.Accueil]
local porte: any = nil
for _, x in hangar.Portes do
	porte = if x.Vers then porte else x
end
local function marcher(z: number)
	corps.Position = ((porte.Cadre + hangar.Centre) * roblox.CFrame.new(0, 3, z)).Position
	task.wait(0.25)
end
local function demandes(): number
	local n = 0
	for _, x in ecran.envois do
		n += if x[1] == "Vote" and x[2] == "Rejoindre" then 1 else 0
	end
	table.clear(ecran.envois)
	return n
end
voter({ Etat = "Partie", Votants = 0, Mode = "Duel", Carte = "Arene", Robots = 0 })
marcher(30)
assert(demandes() == 0, "le portail agit de loin")
marcher(1)
assert(demandes() == 1, "traverser le portail ne fait pas rejoindre la partie")
marcher(0.5)
marcher(-0.5)
assert(demandes() == 0, "le portail agit deux fois")
marcher(8)
marcher(-8)
assert(demandes() == 1, "un dash à travers le portail ne fait rien")
-- Sans partie, il déplie le vote.
voter({ Etat = "Mode", Votants = 0, Fin = HEURE + 14 })
cliquer(barre.Plier)
marcher(12)
assert(montre() == "Pastille")
marcher(0)
assert(montre() == "Barre" and demandes() == 0, "le portail ne montre pas le vote")
aller("Arene")
voter({ Etat = "Partie", Votants = 0, Mode = "Duel", Carte = "Casse", Robots = 0 })
marcher(12)
marcher(0)
assert(demandes() == 0, "le portail agit depuis une arène")
print("modes : OK")
process.exit(0) -- le menu guette le portail sans fin
