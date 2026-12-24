--[[
	L'arrivée d'un robot dans une arène, des deux côtés :
	- sur le serveur, il est immobile et protégé tant que l'écran de son pilote montre la scène ; une partie l'attend, mais
	  pas pour toujours ; la scène revient à chaque arrivée, jamais quand un robot détruit est refait sur place ;
	- sur l'écran, la vraie scène (EntreeController) se joue jusqu'au bout, ou s'abrège, et remet tout comme avant.
	  lune run dev/tests/arrivee.test.luau [vues.json]    puis python3 tools/apercu_menu.py vues.json image.png 1 1280x720
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")
local serveur = require("./lib/serveur")
local Enum = roblox.Enum :: any
local V, C = roblox.Vector3.new, roblox.CFrame.new
local rien = function() end

-- ---- Le serveur
local function cote_serveur()
	serveur.garder("Arene")
	serveur.lancer()
	serveur.repond = false
	local Cartes = serveur.charger("src/server/Services/CarteService.luau")
	local Combat = serveur.charger("src/server/Services/CombatService.luau")
	local Parties = serveur.charger("src/server/Services/PartieService.luau")
	local fiche = serveur.commun:FindFirstChild("Parties"):FindFirstChild("Arene")
	local function mien(j: any): any
		return serveur.monde:FindFirstChild("Robots"):FindFirstChild(`Robot_{j.UserId}`)
	end
	local function sain(quand: string)
		assert(#serveur.erreurs == 0, `{quand} : {table.concat(serveur.erreurs, "\n")}`)
	end
	local un = serveur.entrer("Ana")
	serveur.avancer(1)
	assert(not un:GetAttribute("Entree"), "une scène dans le hangar")
	Cartes.aller(un, "Arene")
	serveur.avancer(5)
	sain("arrivée")
	local modele = mien(un)
	assert(un:GetAttribute("Entree") and modele:GetAttribute("Gele") and modele:GetAttribute("Protege"), "il devait attendre la fin de la scène")
	-- Une partie lancée pendant la scène : elle attend.
	assert(Parties.lancer("Duel", "Arene", 1))
	serveur.avancer(8)
	assert(fiche:GetAttribute("Etat") == "Attente" and mien(un) == modele, `la partie n'attend pas : {fiche:GetAttribute("Etat")}`)
	serveur.envoyer(un, "Entree")
	assert(not un:GetAttribute("Entree") and not modele:GetAttribute("Gele") and modele:GetAttribute("Protege"), "il devait être libre")
	serveur.avancer(1)
	assert(fiche:GetAttribute("Etat") == "Compte", "la partie devait partir")
	-- Dire encore que c'est fini ne libère pas avant les autres.
	serveur.envoyer(un, "Entree")
	assert(mien(un):GetAttribute("Gele"), "il part avant les autres")
	serveur.avancer(4)
	assert(fiche:GetAttribute("Etat") == "Jeu" and not mien(un):GetAttribute("Gele"), `{fiche:GetAttribute("Etat")}`)
	-- Quelqu'un arrive en pleine partie, puis la revanche refait son robot : sa scène continue, et il part avec les autres.
	serveur.envoyer(un, "Partie", "Arreter")
	serveur.avancer(1)
	assert(Parties.lancer("Chacun", "Arene", 1))
	serveur.avancer(1)
	serveur.envoyer(un, "Partie", "Commencer")
	serveur.avancer(0.6)
	assert(fiche:GetAttribute("Etat") == "Compte", fiche:GetAttribute("Etat"))
	local deux = serveur.entrer("Lou")
	Cartes.aller(deux, "Arene")
	serveur.avancer(0.5)
	sain("arrivée pendant le compte à rebours")
	assert(mien(deux) and deux:GetAttribute("Entree") and mien(deux):GetAttribute("Gele"), "pas de scène pour qui arrive en cours")
	serveur.avancer(6)
	assert(fiche:GetAttribute("Etat") == "Jeu" and mien(deux):GetAttribute("Gele") and mien(deux):GetAttribute("Protege"), "on peut l'attaquer pendant sa scène")
	-- Un écran qui ne répond jamais : le robot est rendu tout seul.
	serveur.avancer(16)
	assert(not deux:GetAttribute("Entree") and not mien(deux):GetAttribute("Gele"), "il reste bloqué")
	Cartes.aller(deux, "Hangar")
	serveur.avancer(1)
	serveur.envoyer(un, "Partie", "Arreter")
	serveur.avancer(1)
	-- Détruit, il revient sur place sans scène : en combat libre, puis en pleine partie.
	local function detruire(quand: string)
		serveur.avancer(6) -- la protection du départ passe
		local avant = mien(un)
		Combat.user(avant, 1e4)
		assert(avant:GetAttribute("Detruit"), `{quand} : il devait être détruit`)
		for _ = 1, 100 do
			serveur.avancer(0.1)
			assert(not un:GetAttribute("Entree"), `{quand} : une scène au retour`)
		end
		local apres = mien(un)
		assert(apres and apres ~= avant and not apres:GetAttribute("Detruit") and not apres:GetAttribute("Gele"), `{quand} : il ne revient pas, ou reste gelé`)
		sain(quand)
	end
	detruire("combat libre")
	assert(Parties.lancer("Chacun", "Arene", 1))
	serveur.avancer(1)
	serveur.envoyer(un, "Partie", "Commencer")
	serveur.avancer(5)
	assert(fiche:GetAttribute("Etat") == "Jeu", fiche:GetAttribute("Etat"))
	detruire("pendant une partie")
	serveur.envoyer(un, "Partie", "Arreter")
	serveur.avancer(1)
	-- Aller et retour : la scène revient à chaque fois, dans la même arène.
	for _ = 1, 3 do
		Cartes.aller(un, "Hangar")
		serveur.avancer(1)
		assert(not un:GetAttribute("Entree") and not mien(un), "une scène au hangar")
		Cartes.aller(un, "Arene")
		serveur.avancer(0.5)
		assert(mien(un) and un:GetAttribute("Entree") and mien(un):GetAttribute("Gele"), "pas de scène en revenant")
		serveur.envoyer(un, "Entree")
		assert(not un:GetAttribute("Entree") and not mien(un):GetAttribute("Gele"), "il reste bloqué")
		serveur.avancer(1)
	end
	-- Deux joueurs se relaient, l'un entre toujours pendant que l'autre sort : la partie part quand même.
	local relais = serveur.entrer("Max")
	serveur.avancer(1)
	Cartes.aller(relais, "Arene")
	assert(Parties.lancer("Duel", "Arene", 1))
	local attente = 0
	while fiche:GetAttribute("Etat") == "Attente" and attente < 90 do
		for _, j in { deux, relais } do
			Cartes.aller(j, "Hangar")
			serveur.avancer(1)
			Cartes.aller(j, "Arene")
			serveur.avancer(1)
			attente += 2
		end
	end
	assert(attente > 15 and attente < 60, `la partie a attendu {attente} s`)
	serveur.sortir(relais)
	Cartes.aller(deux, "Hangar")
	serveur.avancer(1)
	serveur.envoyer(un, "Partie", "Arreter")
	serveur.avancer(1)
	sain("allers et retours")
	-- Partir pendant la scène ne laisse rien derrière.
	local trois = serveur.entrer("Sam")
	Cartes.aller(trois, "Arene")
	serveur.avancer(0.5)
	assert(trois:GetAttribute("Entree"))
	serveur.avancer(1)
	Cartes.aller(trois, "Hangar")
	serveur.avancer(0.5)
	assert(not trois:GetAttribute("Entree") and not mien(trois), "son départ laisse un robot")
	serveur.sortir(deux)
	serveur.sortir(trois)
	serveur.avancer(1)
	sain("départs")
	print("arrivée, serveur : OK")
end

-- ---- L'écran
local rendus: { [string]: (number) -> () } = {}
local sons: { [string]: number } = {}
local touches: any = nil
local camera = ecran.creer("Camera")
local espace = ecran.creer("Folder", { Name = "Workspace", CurrentCamera = camera })
local robots = ecran.creer("Folder")
robots.Name, robots.Parent = "Robots", espace
local UID = 7
local joueur = ecran.creer("Folder", { Name = "Ana", DisplayName = "Ana la mécano", UserId = UID, Character = false })
local ecrans = ecran.creer("Folder")
ecrans.Name, ecrans.Parent = "PlayerGui", joueur
local hud = ecran.creer("ScreenGui")
hud.Name, hud.Enabled, hud.Parent = "Combat", true, ecrans
local souris = { MouseIconEnabled = false }
ecran.services = {
	TweenService = ecran.services.TweenService,
	Workspace = espace, Players = { LocalPlayer = joueur, GetPlayers = function() return { joueur } end }, Lighting = ecran.creer("Lighting"),
	GuiService = { TouchControlsEnabled = true }, StarterGui = { SetCoreGuiEnabled = rien }, SoundService = ecran.creer("Folder"), ContentProvider = { PreloadAsync = rien },
	ContextActionService = { BindAction = rien, UnbindAction = function() touches = nil end, BindActionAtPriority = function(_, _, faire) touches = faire end },
	RunService = { BindToRenderStep = function(_, nom, _, faire) rendus[nom] = faire end, UnbindFromRenderStep = function(_, nom) rendus[nom] = nil end },
	UserInputService = setmetatable(souris, { __index = ecran.creer("Folder", { TouchEnabled = false, KeyboardEnabled = true, MouseEnabled = true, GetLastInputType = function() return Enum.UserInputType.Keyboard end, GetStringForKeyCode = function() return "" end, GetFocusedTextBox = rien }) }) :: any,
}
local Liste = ecran.charger("src/shared/Cartes/Liste.luau")
local Arachnide = ecran.charger("src/shared/Robots/Arachnide.luau")
local Regard = ecran.charger("src/shared/Reglages/Regard.luau")
local ici = "Arene"
local arrivee: any, rideau: any, libre, cale = nil, nil, nil, 0
local place: any, films, dernier = nil, 0, nil
local monte = true
ecran.communs.Entree = { FireServer = function()
	table.insert(ecran.envois, { "Entree" })
	joueur:SetAttribute("Entree", nil)
end }
local CO = "src/client/Controllers/"
ecran.modules[CO .. "DecorController.luau"] = { surEntree = function(faire) arrivee = faire end, lever = function() rideau = true end, carte = function() return Liste.Cartes[ici] end }
ecran.modules[CO .. "AnimationController.luau"] = {
	monte = function() return monte end,
	film = function(_, pose) films += if pose then 1 else 0; dernier = pose end,
	detacher = function(_, part) place = part end,
}
ecran.modules[CO .. "ViseeController.luau"] = {
	liberer = function(oui) libre = oui end, caler = function() cale += 1 end,
	place = function(_, vers) return vers.Magnitude end,
	vue = function(sol, rotation, zoom)
		local point = Regard.point(sol, rotation.LookVector, zoom)
		return rotation + point - rotation.LookVector * zoom, point
	end,
}
ecran.modules[CO .. "SonController.luau"] = { charger = rien, jouer = function(nom) sons[nom] = (sons[nom] or 0) + 1 end }
ecran.modules[CO .. "RobotPieces.luau"] = { forme = function(parent, sorte, taille, couleur, matiere)
	local p = ecran.creer("Part")
	p.Shape, p.Size, p.Color, p.Material, p.Parent = sorte, taille, couleur, matiere, parent
	return p
end }

local vues: { any } = {}
local DT = 1 / 30
local function images(secondes: number, chaque: (() -> ())?)
	for n = 1, math.round(secondes / DT) do
		ecran.horloge += DT
		for _, nom in { "EntreeScene", "EntreeCamera" } do
			if rendus[nom] then
				rendus[nom](DT)
			end
		end
		if n % 5 == 0 then
			task.wait()
		end
		if chaque then
			chaque()
		end
	end
	task.wait()
end
local modele: any, depart: any = nil, nil
local function arriver(tard: boolean?): any
	local c = Liste.Cartes[ici]
	depart = c.Departs[1] + c.Centre + V(0, Arachnide.Racine.Hauteur, 0)
	modele = ecran.creer("Model")
	modele.Name = `Robot_{UID}`
	local racine = ecran.creer("Part")
	racine.Name, racine.CFrame, racine.Position, racine.Parent = "Racine", depart, depart.Position, modele
	modele.Parent = robots
	camera.CFrame, camera.Focus = C(0, 0, 24), C(0, 0, 0)
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Custom, 70
	joueur:SetAttribute("Entree", if tard then nil else true)
	rideau, libre, place, films, dernier = false, nil, nil, 0, nil
	table.clear(sons)
	table.clear(ecran.envois)
	local resultat = { Fini = false, Joue = nil :: boolean? }
	task.spawn(function()
		resultat.Joue = arrivee()
		resultat.Fini = true
	end)
	return resultat
end
local function range(r: any)
	for _ = 1, 50 do
		ecran.horloge += DT
		task.wait()
	end
	assert(r.Fini and not next(rendus) and not touches and not ecrans:FindFirstChild("Entree") and not espace:FindFirstChild("Entree"), "la scène ne finit pas")
	assert(hud.Enabled and libre == false and place == nil and dernier == nil and ecran.services.GuiService.TouchControlsEnabled, "tout n'est pas remis comme avant")
	assert(camera.CameraType == Enum.CameraType.Custom and camera.FieldOfView == 70, "la caméra n'est pas rendue")
	assert(#ecran.services.Lighting:GetChildren() == 0)
	assert(#ecran.envois == 1, `{#ecran.envois} réponses au serveur`)
	modele:Destroy()
end

local function cote_ecran()
	ecran.horloge = 100
	local Preferences = ecran.charger(CO .. "PreferencesController.luau")
	Preferences.demarrer()
	ecran.charger(CO .. "EntreeController.luau").demarrer()

	-- 1. Jusqu'au bout, dans chaque arène.
	for _, nom in Liste.Ordre do
		if nom == Liste.Accueil then
			continue
		end
		ici = nom
		local r = arriver()
		task.wait()
		assert(rideau and not hud.Enabled and libre and souris.MouseIconEnabled and Preferences.bloque(), `{nom} : la scène ne démarre pas`)
		assert(place.CFrame.Position.Y > depart.Position.Y + 10, `{nom} : il ne tombe pas du ciel`)
		local gui = ecrans:FindFirstChild("Entree")
		local titre, vu, rendu, t = gui:FindFirstChild("Titre"), 0, nil, 0
		images(6.4, function()
			t += DT
			if titre.Visible and titre.GroupTransparency < 0.05 then
				vu += DT
				if #vues == 0 and vu > 0.5 then
					table.insert(vues, { Nom = "Le titre", Bas = 0, Taille = { 1280, 720 }, Arbre = ecran.arbre(gui) })
					table.insert(vues, { Nom = "Le titre, au téléphone", Bas = 0, Taille = { 844, 390 }, Arbre = vues[1].Arbre })
				end
				assert(titre:GetChildren()[1].Text == "Ana la mécano")
			end
			rendu = rendu or (if #ecran.envois > 0 then t else nil)
		end)
		assert(vu > 0.9 and vu < 2, `{nom} : titre lisible {vu} s`)
		assert(sons.FilmReveil == 1 and sons.FilmTitre == 1 and sons.Geste == 2 and sons.Charge == 1)
		assert(rendu and rendu > 4 and rendu < 5.7, `{nom} : robot rendu à {rendu} s`)
		range(r)
		assert(r.Joue == true and films > 120 and camera.CFrame.LookVector:Dot(depart.LookVector) > 0.95, `{nom} : elle ne finit pas dans son dos`)
	end
	assert(cale == #Liste.Ordre - 1)
	ici = "Arene"

	-- 2. PASSER au bouton, puis à la touche : le robot est rendu tout de suite.
	for _, comment in { "bouton", "touche" } do
		local r = arriver()
		images(0.8)
		assert(#ecran.envois == 0)
		if comment == "bouton" then
			ecran.tirer(ecrans:FindFirstChild("Entree"):FindFirstChild("Passer"), "Activated")
		else
			touches("EntreePasser", Enum.UserInputState.Begin)
		end
		images(0.1)
		assert(#ecran.envois == 1, "le robot n'est pas rendu")
		images(0.4)
		range(r)
		assert(r.Joue == true and not sons.FilmTitre)
	end

	-- 3. On part, ou le robot disparaît, au milieu de la scène.
	local r = arriver()
	images(1)
	ici = "Casse"
	images(0.2)
	range(r)
	ici = "Arene"
	r = arriver()
	images(1)
	modele.Parent = nil
	images(0.2)
	range(r)

	-- 4. L'annonce du serveur arrive juste après le voyage : la scène a lieu quand même.
	r = arriver(true)
	images(0.1)
	assert(not r.Fini and not rideau)
	joueur:SetAttribute("Entree", true)
	images(0.3)
	assert(rideau, "la scène est manquée")
	touches("EntreePasser", Enum.UserInputState.Begin)
	images(0.5)
	range(r)

	-- 5. Le joueur n'en veut pas, ou il n'a pas de robot.
	Preferences.valeurs().Film = false
	r = arriver()
	task.wait()
	assert(r.Fini and r.Joue == false and #ecran.envois == 1 and not rideau, "une scène dont on ne veut pas")
	modele:Destroy()
	Preferences.valeurs().Film = true
	joueur:SetAttribute("Entree", nil)
	local reponse: any = nil
	task.spawn(function()
		reponse = arrivee()
	end)
	images(0.5)
	assert(reponse == false and not rideau)
	if process.args[1] then
		fs.writeFile(process.args[1], serde.encode("json", vues))
	end
	print("arrivée, écran : OK")
end

local ok, erreur = xpcall(function()
	cote_serveur()
	cote_ecran()
end, function(x)
	return debug.traceback(tostring(x))
end)
print(if ok then "arrivee : OK" else erreur)
process.exit(if ok then 0 else 1)
