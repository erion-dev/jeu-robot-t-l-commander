--[[
	Fait tourner le vrai FilmController sur un faux écran (lib/ecran) : l'écran d'accueil attend une touche, n'importe laquelle ; le
	personnage garde ses cheveux et son chapeau, quelle que soit la façon dont Roblox les fixe ; PASSER est en bas à droite et finit le
	film ; après, tout est remis comme avant.
	  lune run dev/tests/cinematique.test.luau
]]

local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local ecran = require("./lib/ecran")
local Enum = roblox.Enum :: any
local V, C = roblox.Vector3.new, roblox.CFrame.new
local rien = function() end

-- ---- Un personnage de Roblox, comme on en reçoit aujourd'hui
local ATTACHES: { [string]: { [string]: any } } = {
	HumanoidRootPart = {},
	LowerTorso = { WaistRigAttachment = V(0, 0.2, 0), LeftHipRigAttachment = V(-0.5, -0.2, 0), RightHipRigAttachment = V(0.5, -0.2, 0) },
	UpperTorso = { WaistRigAttachment = V(0, -0.8, 0), NeckRigAttachment = V(0, 0.8, 0), LeftShoulderRigAttachment = V(-1, 0.563, 0), RightShoulderRigAttachment = V(1, 0.563, 0), BodyFrontAttachment = V(0, 0, -0.5) },
	Head = { NeckRigAttachment = V(0, -0.6, 0), HairAttachment = V(0, 0.6, 0), FaceFrontAttachment = V(0, 0, -0.6) },
}
for cote, s in { Left = -1, Right = 1 } do
	ATTACHES[cote .. "UpperArm"] = { [cote .. "ShoulderRigAttachment"] = V(-0.5 * s, 0.394, 0), [cote .. "ElbowRigAttachment"] = V(0, -0.334, 0) }
	ATTACHES[cote .. "LowerArm"] = { [cote .. "ElbowRigAttachment"] = V(0, 0.259, 0), [cote .. "WristRigAttachment"] = V(0, -0.501, 0) }
	ATTACHES[cote .. "Hand"] = { [cote .. "WristRigAttachment"] = V(0, 0.125, 0) }
	ATTACHES[cote .. "UpperLeg"] = { [cote .. "HipRigAttachment"] = V(0, 0.421, 0), [cote .. "KneeRigAttachment"] = V(0, -0.401, 0) }
	ATTACHES[cote .. "LowerLeg"] = { [cote .. "KneeRigAttachment"] = V(0, 0.379, 0), [cote .. "AnkleRigAttachment"] = V(0, -0.547, 0) }
	ATTACHES[cote .. "Foot"] = { [cote .. "AnkleRigAttachment"] = V(0, 0.102, 0) }
end
local function creer(classe: string, nom: string, parent: any): any
	local o = ecran.creer(classe)
	o.Name = nom
	o.Parent = parent
	return o
end
local function attache(nom: string, place: any, parent: any): any
	local a = creer("Attachment", nom, parent)
	a.CFrame, a.Position = place, place.Position
	return a
end

-- Quatre façons de tenir un accessoire, et sa place attendue. `Retard` : il arrive une fois le film commencé.
local ACCESSOIRES = {
	{ Nom = "Cheveux", Sur = "Head", Place = C(0, 0.5, 0.1), Tient = "RigidConstraint", Attache = "HairAttachment" },
	{ Nom = "CheveuxOs", Sur = "Head", Place = C(0, 0.4, 0.2), Tient = "RigidConstraint", Attache = "FaceFrontAttachment", Os = true },
	{ Nom = "CheveuxSouples", Sur = "Head", Place = C(0, 0.3, 0), Tient = "RigidConstraint", Attache = "HairAttachment", Souple = true },
	{ Nom = "Casquette", Sur = "Head", Place = C(0, 0.8, -0.1) * roblox.CFrame.Angles(0.1, 0, 0), Tient = "Weld" },
	{ Nom = "Lunettes", Sur = "Head", Place = C(0, 0.1, -0.6), Tient = "WeldConstraint" },
	{ Nom = "PasEncoreFixe", Sur = "Head", Place = C(0.1, 0.6, 0), Attache = "HairAttachment" },
	{ Nom = "Veste", Sur = "UpperTorso", Place = C(0, 0, -0.1), Tient = "RigidConstraint", Attache = "BodyFrontAttachment", Souple = true },
	{ Nom = "Couronne", Sur = "Head", Place = C(0, 0.9, 0), Tient = "RigidConstraint", Attache = "HairAttachment", Retard = true },
}
local function chausser(personnage: any, x: any)
	local a = ecran.creer("Accessory")
	a.Name = x.Nom
	local anse = creer("MeshPart", "Handle", a)
	local corps = personnage:FindFirstChild(x.Sur)
	anse.CFrame = corps.CFrame * x.Place
	if x.Souple then
		creer("WrapLayer", "WrapLayer", anse)
	end
	if x.Attache then
		local surCorps = corps:FindFirstChild(x.Attache)
		local ici
		if x.Os then
			-- Roblox range parfois l'attache dans un os.
			local os = creer("Bone", "Os", anse)
			os.CFrame = C(0, 0.3, 0)
			ici = attache(x.Attache, os.CFrame:Inverse() * x.Place:Inverse() * surCorps.CFrame, os)
		else
			ici = attache(x.Attache, x.Place:Inverse() * surCorps.CFrame, anse)
		end
		if x.Tient then
			local lien = creer(x.Tient, "AccessoryRigidConstraint", anse)
			lien.Attachment0, lien.Attachment1 = ici, surCorps
		end
	elseif x.Tient == "Weld" then
		local lien = creer("Weld", "AccessoryWeld", anse)
		lien.Part0, lien.Part1, lien.C0, lien.C1 = anse, corps, C(0, 0.2, 0), x.Place * C(0, 0.2, 0)
	else
		local lien = creer("WeldConstraint", "Soudure", anse)
		lien.Part0, lien.Part1 = corps, anse
	end
	a.Parent = personnage
	return a
end
local function habiller(): any
	local p = ecran.creer("Model")
	p.Name, p.Archivable = "Joueur", false
	for nom, attaches in ATTACHES do
		local part = creer("MeshPart", nom, p)
		part.Size, part.CFrame = V(1, 0.3, 1), C(3, 5, 2)
		for a, place in attaches do
			attache(a, C(place), part)
		end
	end
	local h = creer("Humanoid", "Humanoid", p)
	h.NameDisplayDistance, h.HealthDisplayDistance = 100, 100
	for _, x in ACCESSOIRES do
		if not x.Retard then
			chausser(p, x)
		end
	end
	return p
end

-- ---- Ce que le film trouve autour de lui
local appareil = Enum.UserInputType.Keyboard
local rendus: { [string]: (number) -> () } = {}
local sons: { [string]: number } = {}
local personnage = habiller()
local espace = ecran.creer("Folder", { Name = "Workspace", CurrentCamera = ecran.creer("Camera"), BulkMoveTo = function(_, parts: any, places: any)
	assert(#parts == #places)
	for i, p in parts do
		p.CFrame = places[i]
	end
end })
creer("Folder", "Robots", espace)
personnage.Parent = espace
local joueur = ecran.creer("Folder", { Name = "Joueur", Character = personnage, HasAppearanceLoaded = function() return true end })
joueur:SetAttribute("Carte", "Hangar")
local ecrans = creer("Folder", "PlayerGui", joueur)
local autre = creer("ScreenGui", "Combat", ecrans)
autre.Enabled = true
local entrees = ecran.creer("Folder")
ecran.services = {
	TweenService = ecran.services.TweenService,
	Workspace = espace, Players = { LocalPlayer = joueur, GetPlayers = function() return { joueur } end },
	ContentProvider = { PreloadAsync = rien }, GuiService = { TouchControlsEnabled = true }, Lighting = ecran.creer("Lighting"),
	ContextActionService = { BindAction = rien, BindActionAtPriority = rien, UnbindAction = rien }, StarterGui = { SetCoreGuiEnabled = rien }, SoundService = ecran.creer("Folder"),
	RunService = { BindToRenderStep = function(_, nom: string, _, faire: any) rendus[nom] = faire end, UnbindFromRenderStep = function(_, nom: string) rendus[nom] = nil end, RenderStepped = { Wait = function() task.wait() end } },
	UserInputService = setmetatable({ TouchEnabled = false, KeyboardEnabled = true, GetLastInputType = function() return appareil end, GetStringForKeyCode = function() return "" end, GetFocusedTextBox = rien }, { __index = entrees }) :: any,
}
local Liste = ecran.charger("src/shared/Cartes/Liste.luau")
local Fiche = ecran.charger("src/shared/Film/TelecommandeFiche.luau")
local Ouverture = ecran.charger("src/shared/Film/Ouverture.luau")
local modeles = ecran.creer("Folder")
local source = creer("Folder", "Telecommande", modeles)
for _, x in Fiche.Pieces do
	local p = creer("MeshPart", x.Nom, source)
	p.Size, p.Material, p.Color = V(1, 1, 1), Enum.Material.SmoothPlastic, roblox.Color3.new()
	p:SetAttribute("Place", C(0, 0, 0))
end
ecran.communs.ModelesRobots = modeles
local arrivee: any = nil
local filme = 0
ecran.modules["src/client/Controllers/DecorController.luau"] = { surArrivee = function(faire) arrivee = faire end, carte = function() return Liste.Cartes.Hangar end, eclairer = rien, arene = function() return false end, dossier = rien }
ecran.modules["src/client/Controllers/ReglagesController.luau"] = { surFilm = rien }
ecran.modules["src/client/Controllers/EffetsController.luau"] = { signal = rien, doubleSaut = rien }
ecran.modules["src/client/Controllers/AnimationController.luau"] = { film = function(_, pose) filme += if pose then 1 else 0 end, monte = function() return true end }
ecran.modules["src/client/Controllers/SonController.luau"] = { charger = rien, jouer = function(nom) sons[nom] = (sons[nom] or 0) + 1 end, boucle = function() return { { Son = ecran.creer("Sound", { Name = "Musique", IsPlaying = false, PlaybackSpeed = 1, Volume = 0, Play = rien, Stop = rien }) } } end }
ecran.modules["src/client/Controllers/RobotPieces.luau"] = { forme = function(parent, sorte, taille, couleur, matiere)
	local p = ecran.creer("Part")
	p.Shape, p.Size, p.Color, p.Material, p.Parent = sorte, taille, couleur, matiere, parent
	return p
end }
local FilmController = ecran.charger("src/client/Controllers/FilmController.luau")

-- ---- Un spectateur
local DT = 1 / 30
local function images(secondes: number, chaque: (() -> ())?)
	for n = 1, math.round(secondes / DT) do
		ecran.horloge += DT
		for _, nom in { "FilmScene", "FilmCamera" } do
			if rendus[nom] then
				rendus[nom](DT)
			end
		end
		if n % 10 == 0 then
			task.wait()
		end
		if chaque then
			chaque()
		end
	end
	task.wait()
end
local function appuyer(genre: any, touche: any, pris: boolean?)
	ecran.tirer(entrees, "InputBegan", { UserInputType = genre, KeyCode = touche, Position = V(0, 0, 0) }, pris == true)
end
local CLAVIER, MANETTE = Enum.UserInputType.Keyboard, Enum.UserInputType.Gamepad1
local camera = espace.CurrentCamera
local function plan(): number -- instant du film montré par la caméra
	local choix, record = 0, math.huge
	for t = 0, Ouverture.Duree, 0.05 do
		local e = (Ouverture.image(t, 0).Camera.Position - camera.CFrame.Position).Magnitude
		if e < record then
			choix, record = t, e
		end
	end
	return choix
end
local function vue(): any
	return ecrans:FindFirstChild("Film")
end
local function ligne(motif: string): any -- le texte visible qui contient ce mot
	for _, t in ecran.tous(vue(), "TextLabel") do
		if t.Text and t.Text:find(motif, 1, true) and t.Visible ~= false and (t.Parent:IsA("ScreenGui") or t.Parent.Visible ~= false) then
			return t
		end
	end
	return nil
end
local function lancer(accueil: boolean)
	ecran.horloge = 100
	table.clear(sons)
	task.spawn(FilmController.jouer, ecran.creer("Folder"), accueil)
	for _ = 1, 20 do
		task.wait()
	end
	assert(rendus.FilmScene and rendus.FilmCamera, "le film ne démarre pas")
end
local function fini()
	for _ = 1, 60 do
		ecran.horloge += DT
		task.wait()
	end
	assert(not next(rendus) and not vue(), "le film ne finit pas")
	assert(autre.Enabled and not personnage:FindFirstChild("HumanoidRootPart").Anchored and personnage:FindFirstChildOfClass("Humanoid").NameDisplayDistance == 100, "tout n'est pas remis comme avant")
	assert(#ecran.tous(espace, "Accoutrement") == #personnage:GetChildren() - 17, "le double est resté")
	for _, p in personnage:GetDescendants() do
		assert(not p:IsA("BasePart") or p.LocalTransparencyModifier == 0, `{p.Name} reste invisible`)
	end
	assert(personnage:FindFirstChild("CheveuxSouples"):FindFirstChild("Handle"):FindFirstChild("WrapLayer").Enabled ~= false, "le vrai personnage a été modifié")
end

local ok, erreur = xpcall(function()
	-- 1. Il arrive dans le jeu : le film attend sa touche.
	lancer(true)
	images(20)
	assert(math.abs(plan() - 2.4) < 0.11, `l'accueil n'attend pas : {plan()} s`)
	assert(ligne("APPUIE SUR N'IMPORTE QUELLE TOUCHE"), "l'accueil ne dit pas quoi faire")
	appuyer(CLAVIER, Enum.KeyCode.Escape)
	appuyer(Enum.UserInputType.MouseButton1, Enum.KeyCode.Unknown, true)
	images(1)
	assert(math.abs(plan() - 2.4) < 0.11, "Échap, ou un clic sur un bouton, a lancé le film")
	-- PASSER, en bas à droite de l'écran.
	local passer = vue():WaitForChild("Passer")
	assert(passer.Texte.Text == "PASSER" and passer.AnchorPoint == roblox.Vector2.new(1, 1) and passer.Position.X.Scale == 1 and passer.Position.Y.Scale == 1, "PASSER n'est pas en bas à droite")
	assert(passer.Position.X.Offset < 0 and passer.Position.Y.Offset < 0)

	-- Ce que porte le double, du début à la fin.
	local tard = chausser(personnage, ACCESSOIRES[#ACCESSOIRES])
	ecran.tirer(personnage, "ChildAdded", tard)
	local double = espace:FindFirstChild("Film"):FindFirstChild("Pilote")
	local pire = 0
	local function coiffure()
		for _, x in ACCESSOIRES do
			local a = assert(double:FindFirstChild(x.Nom), `{x.Nom} a disparu`)
			local anse, corps = a:FindFirstChild("Handle"), double:FindFirstChild(x.Sur)
			local ecart = (corps.CFrame:Inverse() * anse.CFrame) * x.Place:Inverse()
			pire = math.max(pire, ecart.Position.Magnitude, (ecart.LookVector - V(0, 0, -1)).Magnitude)
			assert(anse.Anchored and not anse:FindFirstChildWhichIsA("Constraint"), `{x.Nom} est encore accroché`)
			if x.Sur == "Head" then
				assert(anse.LocalTransparencyModifier == corps.LocalTransparencyModifier, `{x.Nom} ne se cache pas avec la tête`)
				local souple = anse:FindFirstChild("WrapLayer")
				assert(not souple or souple.Enabled == false)
			else
				assert(anse.LocalTransparencyModifier == 0 and anse:FindFirstChild("WrapLayer"), `{x.Nom} ne suit plus le corps`)
			end
		end
	end

	-- N'importe quelle touche : une lettre au hasard, puis les trois pauses, avec trois appareils.
	appuyer(CLAVIER, Enum.KeyCode.K)
	images(2.7, coiffure)
	assert(not ligne("APPUIE"), "l'accueil reste à l'écran")
	images(1.5, coiffure)
	assert(ligne("N'IMPORTE QUELLE TOUCHE") and ligne("ALLUMER"), "la pause ne dit pas quoi faire")
	appuyer(CLAVIER, Enum.KeyCode.M)
	images(0.3, coiffure)
	assert(not ligne("ALLUMER") and sons.FilmClic == 1, "une touche au hasard ne suffit pas")
	images(10.2, coiffure)
	appareil = MANETTE
	images(0.1, coiffure)
	assert(ligne("N'IMPORTE QUEL BOUTON") and ligne("AVANCER") and passer.Texte.Text == "PASSER (B)")
	appuyer(MANETTE, Enum.KeyCode.ButtonY)
	images(2.9, coiffure)
	appareil = Enum.UserInputType.Touch
	images(0.3, coiffure)
	assert(ligne("TOUCHE L'ÉCRAN") and ligne("SAUTER"))
	appuyer(Enum.UserInputType.Touch, Enum.KeyCode.Unknown)
	appareil = CLAVIER
	images(7.8, coiffure)
	images(1)
	assert(pire < 0.01, `un accessoire se décale de {pire}`)
	assert(sons.FilmTitre == 1 and filme > 500)
	fini()
	print(`cinématique : accueil, 3 pauses, {#ACCESSOIRES} accessoires en place du début à la fin`)

	-- 2. Personne n'appuie : elle se joue quand même, jusqu'au bout.
	lancer(true)
	images(92 + 26.4 + 5 + 4 + 4)
	fini()

	-- 3. PASSER pendant l'accueil ; et revoir la cinématique depuis les paramètres commence tout de suite.
	lancer(true)
	images(3)
	ecran.tirer(vue():WaitForChild("Passer"), "Activated")
	images(0.6)
	fini()
	lancer(false)
	images(4.5)
	assert(plan() > 4 and not ligne("APPUIE"), "revoir le film passe par l'accueil")
	ecran.tirer(vue():WaitForChild("Passer"), "Activated")
	images(0.6)
	fini()
	print("cinematique : OK")
end, function(x)
	return debug.traceback(tostring(x))
end)
if not ok then
	print(erreur)
end
process.exit(if ok then 0 else 1) -- le film attendrait sans fin derrière une erreur
