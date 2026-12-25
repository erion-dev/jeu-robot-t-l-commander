--[[
	Écran de combat : fait tourner le vrai code (état du robot, jauges, touches, boutons tactiles, boutons du haut, étiquettes, nom des cartes) sur un
	faux écran (lib/ecran), sur PC et sur téléphone. Vérifie ce qu'on lit et que rien ne se recouvre.
	  lune run dev/tests/interface.test.luau [vues.json]    puis python3 tools/apercu_menu.py vues.json image.png 1 1280x720
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")

local Enum = roblox.Enum :: any
local Vector3, Color3 = roblox.Vector3, roblox.Color3
local rien = function() end
local PC, TELEPHONE = { 1280, 720 }, { 844, 354 } -- téléphone de 844 x 390, sans la barre de Roblox (36 pixels)

local function service(o: any, plus: any): any
	return setmetatable(plus, { __index = o })
end
local joueur = ecran.creer("Folder", { Name = "Moi", UserId = 42, Character = false })
local dossier = ecran.creer("Folder")
dossier.Name = "PlayerGui"
dossier.Parent = joueur
local proie = ecran.creer("Folder", { Name = "Proie", UserId = 43, Character = false })
ecran.services.Players = { LocalPlayer = joueur, GetPlayers = function()
	return { joueur, proie }
end }
local images: { [string]: any } = {}
ecran.services.RunService = service(ecran.creer("Folder"), { BindToRenderStep = function(_, nom, _, faire)
	images[nom] = faire
end })
ecran.services.GuiService = {}
ecran.services.SoundService = ecran.creer("Folder")
ecran.services.TweenService = { Create = function(_, o, _, buts) -- on est tout de suite à l'arrivée
	return { Play = function()
		for cle, x in buts do
			o[cle] = x
		end
	end }
end }
ecran.services.ContextActionService = { BindAction = rien, BindActionAtPriority = rien, UnbindAction = rien }
ecran.services.MarketplaceService = {}
local tactile = false
ecran.services.UserInputService = setmetatable({ KeyboardEnabled = true, MouseEnabled = true, MouseIconEnabled = false, GetLastInputType = function()
	return if tactile then Enum.UserInputType.Touch else Enum.UserInputType.Keyboard
end, GetStringForKeyCode = function()
	return ""
end }, { __index = function(_, nom)
	return if nom == "TouchEnabled" then tactile else ecran.services.Entrees[nom]
end })
ecran.services.Entrees = ecran.creer("Folder")

local robots = ecran.creer("Folder")
robots.Name = "Robots"
local camera = { ViewportSize = roblox.Vector2.new(1280, 720), CFrame = roblox.CFrame.new() }
ecran.services.Workspace = ecran.creer("Folder", { Terrain = ecran.creer("Folder"), CurrentCamera = camera, GetServerTimeNow = os.clock, Raycast = rien })
robots.Parent = ecran.services.Workspace
ecran.creer("Folder", { Name = "Arene" }).Parent = ecran.services.Workspace

local function robot(nom: string, x: number, attributs: { [string]: any }): any
	local m = ecran.creer("Model")
	m.Name = nom
	local r = ecran.creer("Part")
	r.Name = "Racine"
	r.Position = Vector3.new(x, 4, 0)
	r.Parent = m
	m.PrimaryPart = r
	for cle, v in attributs do
		m:SetAttribute(cle, v)
	end
	m.Parent = robots
	return m
end
local moi = robot("1", 0, { Pilote = 42, Titre = "Moi", Capacite = "Pret" })
local lui = robot("2", 20, { Titre = "Étincelle", Tete = 20, PattesPourcent = "100,80,0,45,100,20,100,100", Pattes = "99099999", Eliminations = 2 })

-- ---- Ce qui n'est pas de l'interface est imité
local C = "src/client/Controllers/"
local pilote: any = nil
local epave: any, loin, fiche = nil, math.huge, nil :: any -- l'épave la plus proche, et la fiche de la partie
local tenu: any, arene = nil, true
ecran.modules[C .. "DecorController.luau"] = { arene = function()
	return arene
end, carte = function()
	return { Nom = if arene then "Arene" else "Hangar" }
end }
ecran.modules[C .. "SonController.luau"] = { jouer = rien }
ecran.modules[C .. "ZoneController.luau"] = { montrer = rien, cacher = rien }
ecran.modules[C .. "EffetsController.luau"] = setmetatable({ couleurBouclier = function(part: number)
	return if part > 0.5 then Color3.fromRGB(90, 190, 255) else Color3.fromRGB(235, 70, 60)
end }, { __index = function()
	return rien
end })
ecran.modules[C .. "AnimationController.luau"] = setmetatable({}, { __index = function()
	return rien
end })
ecran.modules[C .. "ChuteController.luau"] = { tomber = rien, arreter = rien }
ecran.modules[C .. "VisionController.luau"] = ecran.modules[C .. "AnimationController.luau"]
ecran.modules[C .. "MembreController.luau"] = setmetatable({ porte = function()
	return tenu
end, arme = function()
	return { Nom = "Marteau", Special = "séisme", Recharge = 1, Portee = 10 }
end, genre = function()
	return "Marteau"
end, epave = function()
	return epave, loin
end }, { __index = function()
	return rien
end })
ecran.modules[C .. "PilotageController.luau"] = setmetatable({ turbo = function()
	return 0.7, 0.4
end }, { __index = function()
	return rien
end })
local sousViseur: any = {}
ecran.modules[C .. "ViseeController.luau"] = setmetatable({ tir = function()
	return pilote, if pilote then roblox.CFrame.new() else nil
end, regard = function()
	return 0, 0
end, bouclier = function(part: number, _: any, vu: boolean)
	sousViseur = { Part = part, Vu = vu }
end }, { __index = function()
	return rien
end })

local envois: { any } = {}
for _, nom in { "Invoquer", "Partie", "Vote", "Emote", "Debattre", "PiloteVu", "Carcasse" } do
	ecran.communs[nom] = ecran.creer("Folder", { Name = nom, FireServer = function(_, ...)
		table.insert(envois, { nom, ... })
	end, OnClientEvent = { Connect = rien } })
end
local Preferences = ecran.charger(C .. "PreferencesController.luau")
Preferences.demarrer()
ecran.modules[C .. "PartieController.luau"] = setmetatable({ couleur = function(m: any)
	return if m == lui then Color3.fromRGB(235, 70, 60) else nil
end, fiche = function()
	return fiche
end, dessous = function(taille: any): number
	return select(2, ecran.charger(C .. "Habillage.luau").scores(taille))
end }, { __index = function()
	return rien
end })
ecran.charger(C .. "ReglagesController.luau").demarrer()
local scrutin = ecran.creer("Folder", { Name = "Scrutin" })
ecran.communs.Scrutin = scrutin
for cle, x in { Etat = "Mode", Votants = 2, Mode_Duel = 2, Fin = os.clock() + 1e4 } :: any do
	scrutin:SetAttribute(cle, x)
end
local Vote = ecran.charger(C .. "VoteController.luau")
Vote.demarrer()
ecran.charger(C .. "MenuController.luau").demarrer()
ecran.charger(C .. "AideController.luau").demarrer()
ecran.charger(C .. "SortieController.luau").demarrer()
ecran.charger(C .. "EmoteController.luau").demarrer()
local Combat = ecran.charger(C .. "CombatController.luau")
Combat.demarrer()
local gui = dossier:WaitForChild("Combat")

local vues: { any } = {}
local function photo(nom: string, taille: { number })
	local arbre = { Classe = "ScreenGui", Enfants = {}, Size = { 1, 0, 1, 0 }, Position = { 0, 0, 0, 0 }, AnchorPoint = { 0, 0 }, BackgroundTransparency = 1, Visible = true }
	for _, g in dossier:GetChildren() do
		for _, e in ecran.arbre(g).Enfants do
			table.insert(arbre.Enfants, e)
		end
	end
	table.insert(vues, { Nom = nom, Bas = 0, Taille = taille, Arbre = arbre })
end
local function image()
	local vue = camera.ViewportSize
	ecran.taille = roblox.Vector2.new(vue.X, vue.Y - (if tactile then 36 else 0))
	ecran.tirer(dossier:WaitForChild("Vote"), "@AbsoluteSize") -- le vote connaît la taille de l'écran
	ecran.taille = roblox.Vector2.new(460, 40) -- largeur de la rangée de conseils
	for _ = 1, 3 do
		images.Combat(1 / 60)
		images.Sortie(1 / 60)
		images.Emotes(1 / 60)
	end
end
-- Rectangle d'un objet posé sur l'écran, avec son échelle.
local function place(o: any, taille: { number }): (number, number, number, number)
	local e = o:FindFirstChildWhichIsA("UIScale")
	local k = if e then e.Scale else 1
	local l, h = (o.Size.X.Scale * taille[1] + o.Size.X.Offset) * k, (o.Size.Y.Scale * taille[2] + o.Size.Y.Offset) * k
	local x = o.Position.X.Scale * taille[1] + o.Position.X.Offset - o.AnchorPoint.X * l
	local y = o.Position.Y.Scale * taille[2] + o.Position.Y.Offset - o.AnchorPoint.Y * h
	return x, y, x + l, y + h
end
-- Rien ne se recouvre et rien ne sort. Les boutons tactiles sont ronds : on compare les cercles.
local function verifier(taille: { number }): number
	local poses: { any } = {}
	for _, g in dossier:GetChildren() do
		for _, o in g:GetChildren() do
			local fond = o:IsA("ImageLabel") or o:IsA("ImageButton")
			if fond and o.Visible and o.Name ~= "Menu" and o.AutomaticSize == Enum.AutomaticSize.None then
				local x, y, x2, y2 = place(o, taille)
				assert(x >= -1 and y >= -1 and x2 <= taille[1] + 1 and y2 <= taille[2] + 1, `{g.Name}.{o.Name} sort de l'écran`)
				local rond = o:IsA("ImageButton") and o.AnchorPoint.Y == 0.5
				for _, a in poses do
					local touche
					if rond and a.Rond then
						touche = math.sqrt(((x + x2) - (a.X + a.X2)) ^ 2 + ((y + y2) - (a.Y + a.Y2)) ^ 2) < (x2 - x) + (a.X2 - a.X) - 2
					else
						touche = math.min(x2, a.X2) - math.max(x, a.X) > 1 and math.min(y2, a.Y2) - math.max(y, a.Y) > 1
					end
					assert(not touche, `{a.Nom} et {g.Name}.{o.Name} se recouvrent`)
				end
				table.insert(poses, { Nom = `{g.Name}.{o.Name}`, X = x, Y = y, X2 = x2, Y2 = y2, Rond = rond })
			end
		end
	end
	-- La rangée de conseils se pose sur les jauges, jamais dessus.
	local jauges, conseils = dossier:WaitForChild("Combat"):WaitForChild("Etat"), dossier:WaitForChild("Aide"):WaitForChild("Conseils")
	if jauges.Visible and conseils.Visible then
		local _, haut = place(jauges, taille)
		local _, _, _, bas = place(conseils, taille)
		local vote = dossier:WaitForChild("Vote")
		for _, nom in { "Pastille", "Barre", "Fiche" } do
			haut = if vote:WaitForChild(nom).Visible then select(2, place(vote:WaitForChild(nom), taille)) else haut
		end
		assert(bas <= haut and bas > haut - 14, `les conseils (bas : {bas}) et ce qui est en dessous (haut : {haut})`)
	end
	return #poses
end
local function lire(o: any): string
	return if o.Visible then o.Text else ""
end

-- ---- À pied, dans le hangar : les boutons du haut ne se cachent plus l'un l'autre
arene = false
joueur:SetAttribute("Carte", "Hangar")
Preferences.changer()
image()
assert(dossier:WaitForChild("Vote"):WaitForChild("Barre").Visible, "le vote ne se montre pas au hangar")
assert(verifier(PC) == 3, "dans le hangar : combat libre, paramètres et vote")
assert(not gui:WaitForChild("Etat").Visible)
photo("À pied, dans le hangar", PC)

-- La rangée du haut, dans l'arène, sur le plus petit téléphone (667 de large, l'état du robot à gauche).
for lieu, rangee in ecran.charger(C .. "Habillage.luau").Rangee do
	for a, x in rangee do
		assert(x[1] - x[2] / 2 >= (if lieu == "Arene" then -178 else -300) and x[1] + x[2] / 2 <= 333, `{lieu} : {a} sort`)
		for b, y in rangee do
			assert(a == b or math.abs(x[1] - y[1]) >= (x[2] + y[2]) / 2 + 4, `{lieu} : {a} et {b} se recouvrent`)
		end
	end
end

-- ---- En combat, sur PC
arene, pilote = true, moi
joueur:SetAttribute("Carte", "Arene")
Preferences.changer()
image()
local mien, sien = gui:WaitForChild("MonRobot"), gui:WaitForChild("Adversaire")
local function pourcents(schema: any): string
	local t = {}
	for _, x in ecran.tous(schema, "TextLabel") do
		table.insert(t, x.Text)
	end
	return table.concat(t, " ")
end
assert(mien.Visible and sien.Visible)
assert(pourcents(mien):find("Tête 100 %%") and pourcents(mien):find("Corps 100 %%") and pourcents(mien):find("Bouclier 100 %%"), pourcents(mien))
assert(select(2, pourcents(mien):gsub("100 %%", "")) == 11, "huit pattes, la tête, le corps et le bouclier")
assert(pourcents(sien):find("Étincelle") and pourcents(sien):find("—") and pourcents(sien):find("45 %%") and pourcents(sien):find("80 %%"), pourcents(sien))
verifier(PC)
assert(dossier:WaitForChild("Vote"):WaitForChild("Pastille").Visible, "le vote ne se montre pas dans l'arène")
photo("En combat, tout va bien", PC)
-- On déplie le vote sans quitter le robot : rien ne se recouvre, même dans une petite fenêtre.
for nom, taille in { ["sur PC"] = PC, ["dans une petite fenêtre"] = { 1024, 700 } } do
	camera.ViewportSize = roblox.Vector2.new(taille[1], taille[2])
	image()
	assert(Vote.basculer())
	image()
	assert(dossier:WaitForChild("Vote"):WaitForChild("Barre").Visible)
	for _, g in { "MonRobot", "Adversaire" } do
		local _, _, x2 = place(gui:WaitForChild(g), taille)
		local x, _, fin = place(dossier.Vote.Barre, taille)
		local debut = place(gui:WaitForChild(g), taille)
		assert(x2 <= x or debut >= fin, `{nom} : le vote recouvre {g}`)
	end
	photo(`Voter en combat, {nom}`, taille)
	verifier(taille)
	Vote.basculer()
end
camera.ViewportSize = roblox.Vector2.new(PC[1], PC[2])
image()

-- Abîmé, avec un marteau, une grenade, une série, bouclier brisé.
for cle, v in { Tete = 14, Corps = 60, PattesPourcent = "0,55,100,25,80,100,0,100", Pattes = "09999909", Equilibre = 30, Eliminations = 4, Grenades = 1, Bouclier = 10, BouclierCasse = true } :: any do
	moi:SetAttribute(cle, v)
end
tenu = {}
image()
assert(gui:WaitForChild("Serie").Visible and pourcents(gui:WaitForChild("Serie")):find("SÉRIE 4 · GRENADE"))
assert(pourcents(mien):find("Bouclier brisé") and sousViseur.Vu)
verifier(PC)
local aide = dossier:WaitForChild("Aide")
assert(aide:WaitForChild("Touches").Visible and #aide:WaitForChild("Conseils"):GetChildren() > 2)
photo("Abîmé, un marteau en main, une grenade prête", PC)

-- En surchauffe : la jauge le dit, le viseur n'est plus prêt, et l'aide propose de bloquer, ou de s'écarter sans bouclier. Refroidi, plus rien.
do
	local panneau = gui:WaitForChild("Etat")
	assert(pourcents(panneau) == "Équilibre Turbos Chaleur Filet", pourcents(panneau))
	moi:SetAttribute("Chaleur", 100)
	moi:SetAttribute("Surchauffe", true)
	lui:SetAttribute("Surchauffe", true)
	tenu = nil
	moi:SetAttribute("Grenades", 0)
	image()
	assert(pourcents(panneau):find("Surchauffe") and not pourcents(panneau):find("Chaleur"), pourcents(panneau))
	assert(pourcents(aide:WaitForChild("Conseils")):find("surchauffe : écarte"), pourcents(aide:WaitForChild("Conseils")))
	moi:SetAttribute("BouclierCasse", nil)
	image()
	assert(pourcents(aide:WaitForChild("Conseils")):find("surchauffe : bloque"), pourcents(aide:WaitForChild("Conseils")))
	assert(pourcents(lui.PrimaryPart:WaitForChild("Etiquette")):find("SURCHAUFFE"))
	verifier(PC)
	photo("En surchauffe", PC)
	moi:SetAttribute("Chaleur", 40)
	moi:SetAttribute("Surchauffe", nil)
	moi:SetAttribute("BouclierCasse", true)
	lui:SetAttribute("Surchauffe", nil)
	tenu = {}
	moi:SetAttribute("Grenades", 1)
	image()
	assert(pourcents(panneau) == "Équilibre Turbos Chaleur Filet" and not pourcents(aide:WaitForChild("Conseils")):find("surchauffe"))
end

-- Étiquette au-dessus de l'autre robot.
local etiquette = lui.PrimaryPart:WaitForChild("Etiquette")
assert(pourcents(etiquette):find("Étincelle · série 2") and pourcents(etiquette):find("Tête %d+ %%"))
local vue = ecran.arbre(etiquette)
vue.Position, vue.AnchorPoint, vue.Classe = { 0.5, 0, 0.5, 0 }, { 0.5, 0.5 }, "Frame"
vue.BackgroundTransparency = 1
table.insert(vues, { Nom = "Au-dessus d'un robot", Bas = 0, Taille = { 300, 120 }, Arbre = vue })

-- ---- En combat, au doigt, sur un téléphone, avec chaque taille de boutons
tactile = true
Preferences.changer()
ecran.tirer(ecran.services.Entrees, "LastInputTypeChanged", Enum.UserInputType.Touch)
image()
for nom, taille in { Petit = { 667, 339 }, Tablette = { 1024, 732 }, Moyen = TELEPHONE } do
	camera.ViewportSize = roblox.Vector2.new(taille[1], taille[2] + 36)
	image()
	verifier(taille)
	for _, b in gui:GetChildren() do
		assert(not b:IsA("ImageButton") or b.Size.X.Offset >= 44, `{nom} : bouton {b.Name} trop petit`)
	end
	photo(`Au doigt : {nom}`, taille)
	-- On déplie le vote : il prend la main, les boutons du robot s'effacent.
	assert(Vote.basculer())
	image()
	assert(dossier:WaitForChild("Vote"):WaitForChild("Barre").Visible, `{nom} : pas de vote`)
	photo(`Voter au doigt : {nom}`, taille)
	verifier(taille)
	Vote.basculer()
	image()
end
local boutons = 0
for _, b in gui:GetChildren() do
	if b:IsA("ImageButton") then
		assert(b.Visible, `bouton {b.Name} caché`)
		boutons += 1
	end
end
assert(boutons == 11)
-- Chaque robot a sa capacité, un canon à balles n'a pas de rayon à choisir, et la jauge se remplit pendant le repos.
do
	local special, jauges = gui:WaitForChild("Special"), gui:WaitForChild("Etat")
	local Modifs = ecran.charger("src/shared/Robots/Modifs.luau")
	for chassis, nom in { Arachnide = "Filet", Scorpion = "Harpon", Crabe = "Carapace" } do
		local e = table.clone(Modifs.Defaut)
		e.Chassis, e.Canon = chassis, if chassis == "Crabe" then "Pompe" else "Standard"
		moi:SetAttribute("Equipement", Modifs.ecrire(e))
		image()
		assert(pourcents(jauges) == `Équilibre Turbos Chaleur {nom}`, pourcents(jauges))
		assert(gui:WaitForChild("Mode").Visible == (chassis ~= "Crabe"), `{chassis} : bouton du laser`)
	end
	moi:SetAttribute("Capacite", "Vide")
	moi:SetAttribute("CapaciteRepos", 9)
	image()
	assert(special.Visible)
	moi:SetAttribute("Capacite", nil)
	image()
	assert(not special.Visible, "sans capacité, pas de bouton")
	moi:SetAttribute("Capacite", "Pret")
	moi:SetAttribute("Equipement", nil)
	image()
end
assert(lire(gui:WaitForChild("Arracher").Texte) == "LANCER" and not sien.Visible)
tenu = nil
moi:SetAttribute("Grenades", 0)
image()
assert(not gui:WaitForChild("Grenade").Visible and lire(gui:WaitForChild("Arracher").Texte) == "ARRACHER")

-- ---- La roue des émotes : celles du robot aux commandes, celles du joueur à pied ; elle tient sur un téléphone
moi.Name = "Robot_42"
local emotes = dossier:WaitForChild("Emotes")
local ouvrir, roue = emotes:WaitForChild("Ouvrir"), emotes:WaitForChild("Roue")
local function rangee(): string
	local t = {}
	for i = 1, 8 do
		local b = roue:WaitForChild(`Geste{i}`)
		assert(b.Visible)
		table.insert(t, lire(b:WaitForChild("Texte")))
	end
	return table.concat(t, " ")
end
local function seule(oui: boolean)
	for _, g in dossier:GetChildren() do
		g.Enabled = not oui or g == emotes
	end
end
for _, cas in { { TELEPHONE, true, "au doigt" }, { PC, false, "sur PC" } } do
	tactile = cas[2]
	ecran.taille = roblox.Vector2.new(cas[1][1], cas[1][2])
	images.Emotes(1 / 60)
	assert(ouvrir.Visible and not roue.Visible, "le bouton des émotes")
	ecran.tirer(ouvrir, "Activated")
	images.Emotes(1 / 60)
	local x, y, x2, y2 = place(roue, cas[1])
	assert(x >= 0 and y >= 0 and x2 <= cas[1][1] and y2 <= cas[1][2], `{cas[3]} : la roue sort de l'écran`)
	assert(roue.Visible and Preferences.bloque() and rangee() == "Salut Danse Victoire Toupie Pompes Muscles Colère Dodo", rangee())
	ecran.tirer(roue:WaitForChild("Geste3"), "MouseEnter")
	assert(lire(roue:WaitForChild("Centre"):FindFirstChildWhichIsA("TextLabel")) == "VICTOIRE")
	seule(true)
	table.insert(vues, { Nom = `Émotes du robot, {cas[3]}`, Bas = 0, Taille = cas[1], Arbre = ecran.arbre(emotes) })
	seule(false)
	envois = {}
	ecran.tirer(roue:WaitForChild("Geste3"), "Activated")
	assert(not roue.Visible and not Preferences.bloque() and #envois == 1 and envois[1][1] == "Emote" and envois[1][2] == "Victoire")
end
moi:SetAttribute("Detruit", true)
images.Emotes(1 / 60)
assert(not ouvrir.Visible, "plus de robot, et pas encore à pied")
moi:SetAttribute("Detruit", nil)

-- ---- Tombé du robot, à pied dans l'arène : qui nous cherche, l'épave où monter, le temps qu'il reste
do
	local function corps(x: number): any
		local m = ecran.creer("Model")
		local r = ecran.creer("Part")
		r.Name, r.Position = "HumanoidRootPart", Vector3.new(x, 3, 0)
		r.Parent = m
		local h = ecran.creer("Humanoid", { Health = 100, PlatformStand = false })
		h.Name, h.Parent = "Humanoid", m
		return m
	end
	rawset(joueur, "Character", corps(0))
	rawset(proie, "Character", corps(30))
	lui.Name = "Robot_7"
	pilote = nil
	moi:SetAttribute("Detruit", true)
	joueur:SetAttribute("APied", true)
	joueur:SetAttribute("Chasseur", "Robot_7")
	local sortie = dossier:WaitForChild("Sortie")
	local retour, monter = sortie:WaitForChild("Retour"), sortie:WaitForChild("Monter")
	local conseils = dossier:WaitForChild("Aide"):WaitForChild("Conseils")
	local function dit(): string
		return if retour.Visible then pourcents(retour) else ""
	end
	local function conseil(): string
		return if conseils.Visible then pourcents(conseils) else ""
	end
	for _, cas in { { PC, false }, { { 667, 339 }, true }, { TELEPHONE, true } } do
		tactile = cas[2]
		camera.ViewportSize = roblox.Vector2.new(cas[1][1], cas[1][2] + 36)
		Preferences.changer()
		ecran.tirer(ecran.services.Entrees, "LastInputTypeChanged", if tactile then Enum.UserInputType.Touch else Enum.UserInputType.Keyboard)
		epave, loin = nil, math.huge
		image()
		assert(dit():find("Étincelle te cherche") and dit():find("Robot neuf s'il te tue"), dit())
		assert(not monter.Visible and not conseil():find("courir") and (conseil():find("foncer") ~= nil) ~= tactile, conseil())
		envois = {}
		epave, loin = lui, 30
		image()
		assert(not monter.Visible and not conseil():find("carcasse"), "elle est trop loin")
		loin = 5
		image()
		assert(monter.Visible == tactile and (conseil():find("piloter cette carcasse") ~= nil) ~= tactile, "près d'une épave")
		if tactile then
			ecran.tirer(monter, "Activated")
			assert(#envois == 1 and envois[1][1] == "Carcasse")
		end
		verifier(cas[1])
		photo(`Tombé du robot, {if tactile then `au doigt, {cas[1][1]}` else "sur PC"}`, cas[1])
	end
	tactile = false
	camera.ViewportSize = roblox.Vector2.new(1280, 720)
	Preferences.changer()
	ecran.tirer(ecran.services.Entrees, "LastInputTypeChanged", Enum.UserInputType.Keyboard)
	joueur:SetAttribute("Revient", os.clock() + 7.5)
	image()
	assert(dit():find("Robot neuf dans 8") and not dit():find("tue"), dit())
	joueur:SetAttribute("Revient", nil)
	-- Une seule vie : seulement tant que ça se joue.
	joueur:SetAttribute("Delai", os.clock() + 20.5)
	image()
	assert(dit() == "", dit())
	fiche = ecran.creer("Folder")
	fiche:SetAttribute("Etat", "Jeu")
	image()
	assert(dit():find("Trouve une carcasse : 21"), dit())
	photo("Une seule vie", PC)
	joueur:SetAttribute("Delai", nil)
	joueur:SetAttribute("Mort", true)
	image()
	assert(dit() == "" and not monter.Visible and not conseils.Visible, "tué, il n'y a plus rien à faire")
	-- Le pilote que notre robot doit tuer est entouré ; pas celui d'un autre.
	local trait = ecran.tous(ecran.services.Workspace, "Highlight")[1]
	assert(not trait.Enabled)
	proie:SetAttribute("Chasseur", "Robot_7")
	image()
	assert(not trait.Enabled)
	proie:SetAttribute("Chasseur", "Robot_42")
	image()
	assert(trait.Enabled and trait.Adornee == proie.Character)
	proie:SetAttribute("Mort", true)
	image()
	assert(not trait.Enabled)
	for _, a in { "APied", "Chasseur", "Mort" } do
		joueur:SetAttribute(a, nil)
	end
	rawset(joueur, "Character", nil)
end

-- ---- Nom de la carte à l'arrivée : il part en entier, contour compris
local voyage = ecran.creer("ScreenGui")
voyage.Name = "Voyage"
voyage.Parent = dossier
local Annonce = ecran.charger(C .. "Annonce.luau")
Annonce.preparer(voyage)
assert(not voyage:WaitForChild("Annonce").Visible)
Annonce.Duree = 0.2
Annonce.montrer("LA FONDERIE", "Attention au métal en fusion")
local annonce = voyage:WaitForChild("Annonce")
assert(#voyage:GetChildren() == 1 and annonce.Visible and annonce.GroupTransparency == 0 and pourcents(annonce) == "LA FONDERIE Attention au métal en fusion")
for _, g in dossier:GetChildren() do
	g.Enabled = g == voyage
end
table.insert(vues, { Nom = "Arrivée dans une carte", Bas = 0, Taille = PC, Arbre = ecran.arbre(voyage) })
task.wait(0.3)
Annonce.montrer("LES ABYSSES", "") -- on repart avant la fin : la première ne cache pas la deuxième
task.wait(0.4)
assert(annonce.Visible)
task.wait(0.8)
assert(not annonce.Visible and annonce.GroupTransparency == 1, "le nom de la carte reste à l'écran")

if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", vues))
end
print(`interface : OK`)
process.exit(0)
