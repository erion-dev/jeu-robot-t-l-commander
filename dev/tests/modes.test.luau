--[[
	Menu du vote, annonce en haut de l'écran et scores : fait tourner le vrai code sur un faux écran (lib/ecran), appuie sur tous les boutons, regarde ce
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
ecran.modules["src/client/Controllers/ViseeController.luau"] = { liberer = rien }
ecran.modules["src/client/Controllers/ReglagesController.luau"] = { montrer = rien }

local Liste = ecran.charger("src/shared/Cartes/Liste.luau")
local Modes = ecran.charger("src/shared/Modes.luau")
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
local Annonce = ecran.charger("src/client/Controllers/VoteController.luau")
Annonce.demarrer()
local Menu = ecran.charger("src/client/Controllers/MenuController.luau")
Menu.demarrer()
local guiMenu, guiPartie, guiVote = dossier:WaitForChild("MenuRobot"), dossier:WaitForChild("Partie"), dossier:WaitForChild("Vote")
local annonce = guiVote:WaitForChild("Annonce")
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

-- Le vote, comme le serveur l'écrit ; l'écran le relit quatre fois par seconde.
local function voter(valeurs: { [string]: any })
	for cle in scrutin:GetAttributes() do
		scrutin:SetAttribute(cle, nil)
	end
	for cle, x in valeurs do
		scrutin:SetAttribute(cle, x)
	end
	task.wait(0.3)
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

-- ---- Dans le hangar : chaque mode, chaque force de robots, chaque arène ; sans robots tant qu'on n'en demande pas
local FORCES = { "Sans", "Facile", "Normal", "Difficile", "Extrême" }
aller(Liste.Accueil)
assert(ouvrir.Texte.Text:find("JOUER"), ouvrir.Texte.Text)
fiche = parties:WaitForChild("Arene")
voter({ Etat = "Vote", Votants = 0 })
ouvert()
assert(cadre:WaitForChild("Sans").Choisi.Visible and not annonce.Visible, "des robots IA sont choisis d'avance")
assert(ecrit(cadre, "Tu es seul ici"), "seul et sans robots, rien ne le dit")
for i, mode in Modes.Liste do
	ouvert()
	appuyer(mode.Cle)
	local force = i % 5
	appuyer(FORCES[force + 1])
	local nom = arenes[(i - 1) % #arenes + 1]
	appuyer(nom)
	dansLeCadre(cadre)
	separes(cadre)
	assert(ecrit(cadre, mode.Texte), `la règle de {mode.Nom} n'est pas écrite`)
	if mode.Cle == "Equipes" then
		photo("Hangar", guiMenu, guiVote)
	end
	local e = appuyer("Lancer")
	if mode.Cle == "Libre" then
		assert(e and e[1] == "Vote" and e[2] == "Libre" and e[3] == nom and not cadre.Visible, serde.encode("json", e))
	else
		assert(e and e[1] == "Vote" and e[2] == "Voter" and e[3] == mode.Cle and e[4] == nom and e[5] == force, `{mode.Nom} : {serde.encode("json", e)}`)
		assert(cadre.Visible, "on ne voit pas les votes")
	end
end
-- Notre vote est compté : on ne peut que le changer. Deux autres joueurs sont là.
for _ = 1, 2 do
	table.insert(presents, ecran.creer("Folder"))
end
appuyer("Duel")
appuyer("Sans")
appuyer("Casse")
joueur:SetAttribute("Vote", "Duel/Casse/0")
voter({ Etat = "Vote", Votants = 3, Fin = HEURE + 14, Mode_Duel = 2, Mode_Royale = 1, Carte_Casse = 1, Carte_Abysses = 2, Robots_0 = 2, Robots_2 = 1 })
assert(gros() == "VOTE ENVOYÉ" and appuyer("Lancer") == nil and ecrit(cadre, "Fin du vote dans 14 s · 3 votes"), gros())
assert(cadre:WaitForChild("Duel").Voix.Visible and cadre:WaitForChild("Duel").Voix:FindFirstChildWhichIsA("TextLabel").Text == "2" and not cadre:WaitForChild("Survie").Voix.Visible, "voix mal comptées")
photo("Le vote", guiMenu, guiVote)
appuyer("Royale")
assert(gros() == "CHANGER MON VOTE", gros())
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
-- L'annonce du haut ouvre le menu.
assert(annonce.Visible and annonce.Titre.Text == "VOTE : 14 s" and annonce.Agir.Texte.Text == "CHANGER", annonce.Titre.Text)
joueur:SetAttribute("Vote", nil)
task.wait(0.3)
assert(annonce.Agir.Texte.Text == "VOTER")
photo("Annonce du vote", guiMenu, guiVote)
ecran.tirer(annonce.Agir, "Activated")
assert(cadre.Visible, "l'annonce n'ouvre pas le menu")
-- La partie choisie se joue ailleurs : on la rejoint quand on veut, d'ici ou de l'annonce.
ecrire({ Mode = "Royale", Etat = "Attente", Fin = HEURE + 9, Meneur = 7 })
voter({ Etat = "Partie", Votants = 0, Mode = "Royale", Carte = "Arene", Robots = 0 })
assert(gros() == "REJOINDRE : BATTLE ROYALE" and ecrit(cadre, "dans 9 s"), gros())
photo("Rejoindre", guiMenu, guiVote)
local e = appuyer("Lancer")
assert(e[1] == "Vote" and e[2] == "Rejoindre" and not cadre.Visible)
ecrire({ Mode = "Royale", Etat = "Jeu", Fin = HEURE, Meneur = 7 })
task.wait(0.3)
assert(annonce.Visible and annonce.Titre.Text == "BATTLE ROYALE" and annonce.Sous.Text:find("en cours"), annonce.Sous.Text)
photo("Annonce d'une partie", guiMenu, guiVote)
table.clear(ecran.envois)
ecran.tirer(annonce.Agir, "Activated")
assert(ecran.envois[1][2] == "Rejoindre")

-- ---- Dans une arène, seul
presents[2], presents[3] = nil, nil
ecrire({})
voter({ Etat = "Vote", Votants = 0 })
aller("Arene")
ouvert()
assert(not cadre:WaitForChild("Retirer").Visible)
appuyer("Libre")
appuyer("Sans")
assert(gros() == "CHOISIS UN ROBOT IA" and appuyer("Lancer") == nil, gros())
appuyer("Extrême")
assert(gros() == "INVOQUER UN ROBOT : EXTRÊME", gros())
e = appuyer("Lancer")
assert(e[1] == "Invoquer" and e[2] == 4)
invoquer:SetAttribute("Niveau_Arene", 4)
ouvert()
separes(cadre)
dansLeCadre(cadre)
photo("Dans une arène, un robot IA invoqué", guiMenu, guiVote)
assert(appuyer("Retirer")[2] == 0)
invoquer:SetAttribute("Niveau_Arene", 0)
ouvert()
appuyer("Survie")
appuyer("Sans")
assert(not ecrit(cadre, "Tu es seul ici"), "la survie se joue seul")
assert(appuyer("Lancer")[3] == "Survie")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")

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
assert(texte("Grand") == "" and texte("Petit") == "" and texte("Voter") == "")
photo("Duel", guiPartie, guiMenu)
ouvert()
assert(appuyer("Lancer")[2] == "Arreter")
partie({ Etat = "Pause", Gagnant = "2", Fin = HEURE + 3 })
assert(texte("Grand") == "MANCHE PERDUE")
partie({ Etat = "Fin", Gagnant = "1", Score1 = 2, GagnantTitre = "Léa", [`Rang_{moi}`] = 1 })
assert(texte("Grand") == "VICTOIRE" and texte("Voter") ~= "")
photo("Victoire", guiPartie, guiMenu)
assert(table.concat(bruits, " ") == "Compte Compte Compte Depart Victoire", table.concat(bruits, " "))
-- Le vote suivant est lancé : le bouton ouvre le menu ; sinon il s'ouvre tout seul après le résultat, une seule fois.
ecran.tirer(guiPartie:WaitForChild("Voter"), "Activated")
assert(cadre.Visible, "on ne peut pas voter après une partie")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
partie({ Etat = "Jeu" })
voter({ Etat = "Vote", Votants = 0, Fin = HEURE + 25 })
partie({ Etat = "Fin", Gagnant = "1", Score1 = 2, GagnantTitre = "Léa", [`Rang_{moi}`] = 1 })
task.wait(4)
assert(not cadre.Visible, "le menu cache le résultat")
task.wait(1.6)
assert(cadre.Visible and not annonce.Visible, "le vote suivant ne s'affiche pas")
photo("Vote après une partie", guiPartie, guiVote, guiMenu)
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
task.wait(0.6)
assert(not cadre.Visible, "le menu se rouvre tout seul")
voter({ Etat = "Vote", Votants = 0 })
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
local grandEcran = ecran.taille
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

-- Le portail du milieu, dans le hangar, ouvre ce menu quand on le traverse ; il faut en ressortir pour qu'il s'ouvre encore.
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
marcher(30)
assert(not cadre.Visible, "le menu s'ouvre loin du portail")
marcher(1)
assert(cadre.Visible, "traverser le portail n'ouvre pas le menu")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
marcher(0.5)
marcher(-0.5)
assert(not cadre.Visible, "le menu fermé se rouvre tout seul")
marcher(8)
marcher(-8)
assert(cadre.Visible, "un dash à travers le portail n'ouvre pas le menu")
ecran.tirer(cadre:WaitForChild("Fermer"), "Activated")
aller("Arene")
marcher(12)
marcher(0)
assert(not cadre.Visible, "le portail agit depuis une arène")
print("modes : OK")
process.exit(0) -- le menu guette le portail sans fin
