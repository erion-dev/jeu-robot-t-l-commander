--!strict
-- La cinématique d'ouverture, jouée sur cet écran seulement : le joueur, télécommande en main dans le hangar éteint, réveille son
-- robot. Le scénario (caméra, robot, lumières, instants) est dans shared/Film/Ouverture ; ici on le montre, on attend les appuis du
-- joueur (n'importe quelle touche), puis on remet tout comme avant. Elle passe à l'arrivée dans le jeu, après un écran d'accueil, sauf
-- si les réglages disent non.

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Shared = ReplicatedStorage.Shared
local Liste = require(Shared.Cartes.Liste)
local Attaches = require(Shared.Film.Attaches)
local Fiche = require(Shared.Film.TelecommandeFiche)
local Ouverture = require(Shared.Film.Ouverture)
local Posture = require(Shared.Film.Posture)
local Couleurs = require(Shared.Robots.Arachnide).Couleurs
local AnimationController = require(script.Parent.AnimationController)
local DecorController = require(script.Parent.DecorController)
local EffetsController = require(script.Parent.EffetsController)
local Habillage = require(script.Parent.Habillage)
local Plateau = require(script.Parent.Plateau)
local PreferencesController = require(script.Parent.PreferencesController)
local ReglagesController = require(script.Parent.ReglagesController)
local RobotPieces = require(script.Parent.RobotPieces)
local SonController = require(script.Parent.SonController)
local Telecommande = require(script.Parent.Telecommande)

local FilmController = {}

local Accent = Couleurs.Accent
local P = Habillage.Polices
local NOIR = Color3.fromRGB(8, 9, 12)
local BLANC = Color3.new(1, 1, 1)
local STATUE = Color3.fromRGB(87, 92, 107) -- le géant reste dans l'ombre : on voit mieux le robot devant lui
local AVANCE = 0.45 -- un appui donné un peu trop tôt compte
local PASSE = 0.35 -- secondes de fondu quand on passe
local LIMITE = 75 -- secondes : la cinématique ne peut pas durer plus, une fois commencée
-- Touches qui n'avancent pas l'histoire : celles de Roblox et de l'ordinateur ; B, à la manette, passe tout.
local HORS: { [string]: boolean } = {}
for _, nom in {
	"Unknown", "Escape", "F9", "F11", "F12", "Print", "LeftSuper", "RightSuper", "LeftMeta", "RightMeta", "ButtonB", "ButtonStart", "ButtonSelect",
} do
	HORS[nom] = true
end

type Neon = { Part: BasePart, Couleur: Color3, Matiere: Enum.Material, Rangee: number, Dose: number }
type Lampe = { Lumiere: Light, Force: number, Rangee: number }
type Statue = { Objet: Instance, Couleur: Color3 }
type Membre = { Nom: string, Part: BasePart }
type Accessoire = { Part: BasePart, Sur: string, Place: CFrame, Souple: boolean }
type Acteur = { Modele: Model, Gabarit: Posture.Gabarit, Membres: { Membre }, Accessoires: { Accessoire } }
type Vue = {
	Ecran: Plateau.Ecran,
	Gui: ScreenGui,
	Invite: Frame,
	Touche: Habillage.Capsule,
	Action: TextLabel,
	Anneau: UIStroke,
	Accueil: TextLabel,
	Ombre: UIStroke,
	Titre: CanvasGroup,
	Lettres: TextLabel,
	Grandeur: UIScale,
	Trait: ImageLabel,
	Reflet: UIGradient,
}

local joueur = Players.LocalPlayer
local enCours = false

local function mele(a: number, b: number, x: number): number
	return a + (b - a) * x
end

---- Ce qu'on voit par-dessus l'image.

local function texte(parent: Instance, contenu: string, police: Font, taille: number, couleur: Color3): TextLabel
	return Habillage.centrer(Habillage.texte(parent, contenu, taille, police, nil, nil, couleur))
end

local function interface(passer: () -> ()): Vue
	local ecran = Plateau.ecran("Film", passer)
	local gui = ecran.Gui

	-- Titre.
	local groupe = Instance.new("CanvasGroup")
	groupe.AnchorPoint = Vector2.new(0.5, 0.5)
	groupe.Position = UDim2.fromScale(0.5, 0.25)
	groupe.Size = UDim2.fromScale(1, 0.34)
	groupe.BackgroundTransparency = 1
	groupe.GroupTransparency = 1
	groupe.ZIndex = 3
	groupe.Parent = gui
	local lettres = texte(groupe, "MECHA ROBOTNICS", P.Choc, 40, BLANC)
	lettres.AnchorPoint = Vector2.new(0.5, 0.5)
	lettres.Position = UDim2.fromScale(0.5, 0.42)
	lettres.Size = UDim2.fromScale(0.62, 0.44) -- il entre plus grand, sans être coupé
	lettres.TextScaled = true
	local grandeur = Instance.new("UIScale")
	grandeur.Parent = lettres
	local reflet = Instance.new("UIGradient") -- un éclat orange traverse les lettres
	reflet.Rotation = 18
	reflet.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, BLANC),
		ColorSequenceKeypoint.new(0.42, BLANC),
		ColorSequenceKeypoint.new(0.5, Accent),
		ColorSequenceKeypoint.new(0.58, BLANC),
		ColorSequenceKeypoint.new(1, BLANC),
	})
	reflet.Parent = lettres
	local trait = Habillage.danger(groupe, UDim2.fromScale(0.5, 0.7), UDim2.new())
	trait.AnchorPoint = Vector2.new(0.5, 0.5)

	-- Ce qu'il faut faire : la touche dans un cadre, l'action à côté.
	local invite = Instance.new("Frame")
	invite.AnchorPoint = Vector2.new(0.5, 0.5)
	invite.Position = UDim2.fromScale(0.5, 0.75)
	invite.AutomaticSize = Enum.AutomaticSize.X
	invite.Size = UDim2.fromOffset(0, 54)
	invite.BackgroundTransparency = 1
	invite.Visible = false
	invite.ZIndex = 3
	invite.Parent = gui
	local file = Instance.new("UIListLayout")
	file.FillDirection = Enum.FillDirection.Horizontal
	file.VerticalAlignment = Enum.VerticalAlignment.Center
	file.SortOrder = Enum.SortOrder.LayoutOrder
	file.Padding = UDim.new(0, 16)
	file.Parent = invite
	local touche = Habillage.capsule(invite, 48, 25)
	touche.Fond.ImageColor3 = Accent
	touche.Fond.LayoutOrder = 1
	local marge = touche.Fond:FindFirstChildOfClass("UIPadding") :: UIPadding
	marge.PaddingLeft, marge.PaddingRight = UDim.new(0, 18), UDim.new(0, 18)
	local anneau = Instance.new("UIStroke")
	anneau.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	anneau.LineJoinMode = Enum.LineJoinMode.Miter
	anneau.Color = Accent
	anneau.Parent = touche.Fond
	local action = texte(invite, "", P.Choc, 36, BLANC)
	action.TextTruncate = Enum.TextTruncate.None
	action.AutomaticSize = Enum.AutomaticSize.X
	action.Size = UDim2.fromOffset(0, 48)
	action.LayoutOrder = 2
	Habillage.cerner(action, 2)

	-- Écran d'accueil : une seule ligne, sur le hangar endormi.
	local accueil = texte(gui, "", P.Choc, 36, BLANC)
	accueil.AnchorPoint = Vector2.new(0.5, 0.5)
	accueil.Position = UDim2.fromScale(0.5, 0.75)
	accueil.Size = UDim2.new(0.9, 0, 0, 42)
	accueil.TextScaled = true
	accueil.TextTransparency = 1
	accueil.ZIndex = 3
	local corps = Instance.new("UITextSizeConstraint")
	corps.MaxTextSize = 36
	corps.Parent = accueil
	local ombre = Habillage.cerner(accueil, 2)

	gui.Parent = joueur:WaitForChild("PlayerGui")
	return {
		Ecran = ecran, Gui = gui, Invite = invite, Touche = touche, Action = action, Anneau = anneau, Accueil = accueil, Ombre = ombre,
		Titre = groupe, Lettres = lettres, Grandeur = grandeur, Trait = trait, Reflet = reflet,
	}
end

-- Tout avance l'histoire. Ici, ce que le joueur a sous la main.
local function commande(): string
	local appareil = PreferencesController.appareil()
	return if appareil == "Tactile" then "TOUCHE L'ÉCRAN" elseif appareil == "Manette" then "N'IMPORTE QUEL BOUTON" else "N'IMPORTE QUELLE TOUCHE"
end

-- Cet appui compte-t-il ? Tout, sauf les touches du menu de Roblox et de l'ordinateur, et les boutons à l'écran. `pris` : déjà utilisé.
local function compte(objet: InputObject, pris: boolean): boolean
	local genre, nom = objet.UserInputType, objet.KeyCode.Name
	if genre == Enum.UserInputType.Keyboard then
		return not HORS[nom] and not UserInputService:GetFocusedTextBox()
	elseif genre.Name:match("^Gamepad") then
		return not HORS[nom] and (nom:match("^Button") ~= nil or nom:match("^DPad") ~= nil) -- pas les sticks : ils bougent tout seuls
	end
	return not pris and (genre == Enum.UserInputType.Touch or genre.Name:match("^MouseButton") ~= nil)
end

---- Le personnage.

-- Plus rien ne tient ni ne bouge tout seul là-dedans : c'est nous qui plaçons chaque morceau.
local function figer(objet: Instance)
	for _, d in objet:GetDescendants() do
		if d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Constraint") or d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("Sound") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide, d.CanTouch, d.CanQuery = false, false, false
			d.LocalTransparencyModifier = 0
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
end

-- Double du personnage du joueur, sans articulations : on place chaque morceau nous-mêmes. nil : personnage inconnu.
local function doubler(personnage: Model): Acteur?
	local gabarit = Telecommande.mesurer(personnage)
	if not gabarit then
		return nil
	end
	local avant = personnage.Archivable
	personnage.Archivable = true
	local double = personnage:Clone()
	personnage.Archivable = avant
	double.Name = "Pilote"
	local h = double:FindFirstChildOfClass("Humanoid")
	if h then -- gardé pour les vêtements
		h.RequiresNeck = false
		h.BreakJointsOnDeath = false
		h.EvaluateStateMachine = false
		h.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		h.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	for _, a in double:GetChildren() do
		if a:IsA("Accoutrement") or a:IsA("Tool") then
			a:Destroy() -- `habiller` les remet un par un
		end
	end
	figer(double)
	local membres: { Membre } = {}
	for _, d in double:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			table.insert(membres, { Nom = d.Name, Part = d })
		end
	end
	double.PrimaryPart = nil
	return { Modele = double, Gabarit = gabarit, Membres = membres, Accessoires = {} }
end

-- Donne au double tout ce que porte le personnage, et ce qui arrive encore pendant le film : Roblox l'envoie parfois en retard.
local function habiller(acteur: Acteur, personnage: Model): RBXScriptConnection
	local function ajouter(a: Instance)
		if not a:IsA("Accoutrement") then
			return
		end
		local anse = a:FindFirstChild("Handle") or a:WaitForChild("Handle", 10)
		if not anse or a.Parent ~= personnage then
			return
		end
		a.Archivable, anse.Archivable = true, true
		local copie = a:Clone()
		local part = copie:FindFirstChild("Handle")
		if not (anse:IsA("BasePart") and part and part:IsA("BasePart")) then
			return
		end
		local sur, place = Attaches.porter(personnage, anse) -- sur le vrai : la copie n'est attachée à rien
		local souple = part:FindFirstChildWhichIsA("WrapLayer")
		if souple and sur == "Head" then
			-- Une chevelure qui épouse la tête a besoin des articulations : ici elle garde sa forme et suit la tête d'un bloc.
			souple.Enabled = false
			souple = nil
		end
		figer(copie)
		copie.Parent = acteur.Modele
		table.insert(acteur.Accessoires, { Part = part, Sur = sur, Place = place, Souple = souple ~= nil })
	end
	for _, a in personnage:GetChildren() do
		task.spawn(ajouter, a)
	end
	return personnage.ChildAdded:Connect(ajouter)
end

-- La tête ne gêne pas quand on regarde par ses yeux.
local function montrerTete(a: Acteur, oui: boolean)
	local voile = if oui then 0 else 1
	for _, x in a.Accessoires do
		if not x.Souple then
			x.Part.LocalTransparencyModifier = voile
		end
	end
	for _, m in a.Membres do
		if m.Nom == "Head" then
			m.Part.LocalTransparencyModifier = voile
			for _, d in m.Part:GetChildren() do
				if d:IsA("Decal") then
					d.LocalTransparencyModifier = voile
				end
			end
		end
	end
end

---- Le hangar.

local function rangee(z: number): number
	return math.clamp(math.floor((56 - z) / 22.4), 0, Ouverture.Rangees - 1) + 1
end

-- Tout ce qu'on va éteindre puis rallumer, avec son état d'origine.
local function inventaire(decor: Instance): ({ Neon }, { Lampe }, { Statue })
	local neons: { Neon }, lampes: { Lampe }, statues: { Statue } = {}, {}, {}
	for _, p in decor:GetChildren() do
		if p:IsA("BasePart") then
			local geant = p:GetAttribute("Geant") == true
			local lumiere = p:FindFirstChildWhichIsA("Light")
			local place = p.Position
			if lumiere then
				-- La lampe basse, sous le géant, éclaire le robot endormi.
				table.insert(lampes, { Lumiere = lumiere, Force = lumiere.Brightness, Rangee = if place.Y < 5 then 0 else rangee(place.Z) })
			elseif p.Material == Enum.Material.Neon then
				table.insert(neons, { Part = p, Couleur = p.Color, Matiere = p.Material, Rangee = if geant then 3 else rangee(place.Z), Dose = if geant then 0.25 else 1 })
			elseif geant then
				local surface = p:FindFirstChildOfClass("SurfaceAppearance")
				if surface then
					table.insert(statues, { Objet = surface, Couleur = surface.Color })
				else
					table.insert(statues, { Objet = p, Couleur = p.Color })
				end
			end
		end
	end
	return neons, lampes, statues
end

local function teinter(statues: { Statue }, k: Color3?)
	for _, s in statues do
		local c = s.Couleur
		local objet: any = s.Objet
		objet.Color = if k then Color3.new(c.R * k.R, c.G * k.G, c.B * k.B) else c
	end
end

local function projecteurs(dossier: Folder): { { Part: BasePart, Lumiere: Light, Force: number } }
	local liste = {}
	for _, l in Ouverture.Lampes do
		local p, lumiere = Plateau.projecteur(dossier, l, l.Nom == "Douche" or l.Nom == "Face")
		table.insert(liste, { Part = p, Lumiere = lumiere, Force = l.Force })
	end
	return liste
end

---- Le film.

-- Tous les personnages disparaissent, le temps du film ; le double du joueur les remplace.
local function cacher(oui: boolean)
	for _, j in Players:GetPlayers() do
		local p = j.Character
		if p then
			for _, d in p:GetDescendants() do
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = if oui then 1 else 0
				end
			end
		end
	end
end

-- `apres` : garde ce qu'il faudra remettre comme avant, même si le film s'arrête sur une erreur. `accueil` : le joueur arrive dans le
-- jeu, il appuie d'abord sur une touche.
local function lancer(decor: Folder, vue: Vue, apres: Plateau.Apres, veutPasser: () -> boolean, accueil: boolean)
	local passe = false
	local function saute(): boolean
		passe = passe or veutPasser()
		return passe
	end
	Plateau.isoler(vue.Gui, apres)
	local racine = joueur.Character and joueur.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if racine then
		racine.Anchored = true
		apres(function()
			racine.Anchored = false
		end)
	end

	-- Les acteurs et le plateau.
	local dossier = Instance.new("Folder")
	dossier.Name = "Film"
	local depart = Ouverture.image(0, 0)
	local robot = Instance.new("Model")
	robot.Name = "RobotFilm"
	robot:SetAttribute("Robot", "Arachnide")
	robot:SetAttribute("Carte", Liste.Accueil)
	robot:SetAttribute("Film", true)
	local corps = RobotPieces.forme(robot, Enum.PartType.Block, Vector3.one, BLANC, Enum.Material.SmoothPlastic)
	corps.Name = "Racine"
	corps.Transparency = 1
	corps.CFrame = depart.Robot.Cadre
	apres(function()
		AnimationController.film(robot, nil)
		robot:Destroy()
		dossier:Destroy()
	end)

	local function pose(i: Ouverture.Image, t: number): AnimationController.Film
		local r = i.Robot
		return {
			Vitesse = Ouverture.vitesse(t), Penche = r.Penche, Baisse = r.Baisse, Tete = r.Tete, Bras = r.Bras, Ouverture = r.Ouverture,
			Lumiere = r.Lumiere, Canon = r.Canon, Charge = r.Charge, Lacet = math.pi, Site = r.Site,
		}
	end
	AnimationController.film(robot, pose(depart, 0))
	robot.Parent = workspace:WaitForChild("Robots")

	local personnage = joueur.Character
	local attente = os.clock()
	while personnage and not joueur:HasAppearanceLoaded() and os.clock() - attente < 4 and not saute() do
		task.wait()
	end
	local acteur = if personnage then doubler(personnage) else nil
	local k = if acteur then Posture.echelle(acteur.Gabarit) else 1
	local tele = Telecommande.prendre(k)
	if acteur and personnage then
		acteur.Modele.Parent = dossier
		local arrivees = habiller(acteur, personnage)
		apres(function()
			arrivees:Disconnect()
		end)
	end
	if tele then
		tele.Modele.Parent = dossier
	end
	local neons, lampes, statues = inventaire(decor)
	local spots = projecteurs(dossier)
	dossier.Parent = workspace
	local net = Instance.new("DepthOfFieldEffect")
	net.Name = "FilmNet"
	net.Parent = Lighting
	local grade = Instance.new("ColorCorrectionEffect")
	grade.Name = "FilmCouleurs"
	grade.Contrast, grade.Saturation = 0.12, 0.06
	grade.Parent = Lighting
	local eclair = Instance.new("ColorCorrectionEffect") -- éclat blanc de l'atterrissage
	eclair.Name = "FilmEclair"
	eclair.Parent = Lighting
	apres(function()
		net:Destroy()
		grade:Destroy()
		eclair:Destroy()
		teinter(statues, nil)
		for _, n in neons do
			n.Part.Color, n.Part.Material = n.Couleur, n.Matiere
		end
		for _, l in lampes do
			l.Lumiere.Brightness = l.Force
			l.Lumiere.Enabled = true
		end
		DecorController.eclairer()
	end)
	teinter(statues, STATUE)

	-- Sons prêts, robot monté : pas plus de quelques secondes d'écran noir.
	local prets = false
	task.spawn(function()
		SonController.charger({ "FilmNuit", "FilmClic", "FilmReveil", "FilmLampe", "FilmMoteur", "FilmTitre", "FilmTension", "Ecrase", "Dash", "Turbo" })
		if tele then
			pcall(ContentProvider.PreloadAsync, ContentProvider, { tele.Modele })
		end
		prets = true
	end)
	while os.clock() - attente < 8 and not (prets and AnimationController.monte(robot)) and not saute() do
		task.wait()
	end

	-- Appuis : n'importe quelle touche fait avancer l'histoire.
	local appui = -math.huge
	local liens: { RBXScriptConnection } = {}
	local function appuyer()
		appui = os.clock()
	end
	table.insert(liens, UserInputService.InputBegan:Connect(function(objet, pris)
		if compte(objet, pris) then
			appuyer()
		end
	end))
	table.insert(liens, UserInputService.InputChanged:Connect(function(objet)
		if objet.KeyCode == Enum.KeyCode.Thumbstick1 and objet.Position.Magnitude > 0.6 then
			appuyer()
		end
	end))
	ContextActionService:BindActionAtPriority("FilmPasser", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			passe = true
		end
		return Enum.ContextActionResult.Sink
	end, false, 4000, Enum.KeyCode.ButtonB)
	apres(function()
		ContextActionService:UnbindAction("FilmPasser")
		for _, l in liens do
			l:Disconnect()
		end
	end)

	local trembler = Plateau.trembler
	local function jouerSon(nom: string, force: number?, hauteur: number?)
		SonController.jouer(nom, vue.Gui, hauteur, force)
	end

	-- La musique tourne en boucle : elle attend le joueur, et ralentit avec l'image.
	local musique = SonController.boucle("FilmTension", vue.Gui)[1].Son

	local image = depart
	local titreA: number? = nil
	local eclat = 0
	local actions: { [string]: (number) -> () } = {
		Nuit = function()
			jouerSon("FilmNuit")
		end,
		Clic = function()
			jouerSon("FilmClic")
			trembler(0.08)
		end,
		Antenne = function()
			jouerSon("Marque", 0.8, 1.2)
		end,
		Signal = function()
			local x = image.Tele.Cadre
			EffetsController.signal(x * ((Fiche.Antenne + Vector3.new(0, 0, -1.4)) * k), x.LookVector)
		end,
		Lampes = function(n)
			jouerSon("FilmLampe", 0.7 + 0.08 * n, 1.08 - 0.05 * n)
			trembler(0.14)
		end,
		Reveil = function()
			jouerSon("FilmReveil")
		end,
		Pince = function()
			jouerSon("Geste", 1.1, 1.1)
		end,
		Oeil = function()
			jouerSon("Charge", 0.9, 0.8)
		end,
		Leve = function()
			jouerSon("FilmMoteur", 0.7)
			trembler(0.2)
		end,
		Pied = function()
			jouerSon("Pas", 2.4, 0.85)
			trembler(0.35)
		end,
		Pas = function()
			jouerSon("Pas", 1.3)
			trembler(0.16)
		end,
		Manche = function()
			jouerSon("Marque", 1, 0.8)
		end,
		Elan = function()
			jouerSon("Dash")
			trembler(0.35)
		end,
		Saut = function()
			EffetsController.doubleSaut(image.Robot.Cadre.Position - Vector3.new(0, 3, 0))
			jouerSon("Dash", 0.8, 0.8)
			trembler(0.4)
		end,
		Impact = function()
			jouerSon("Ecrase", 1.2, 0.9)
			trembler(1.5)
			eclat = 1
		end,
		Titre = function()
			jouerSon("FilmTitre")
			titreA = os.clock()
			trembler(0.25)
		end,
	}

	local camera = workspace.CurrentCamera :: Camera
	apres(function()
		camera.CameraType = Enum.CameraType.Custom
		local ici = joueur.Character
		local h = if ici then ici:FindFirstChildOfClass("Humanoid") else nil
		if h then
			camera.CameraSubject = h
		end
		camera.FieldOfView = PreferencesController.valeurs().Champ
		cacher(false)
	end)
	local ambiance = DecorController.carte().Ambiance
	local t, veille, pause, evenement = 0, 0, if accueil then 1 else 2, 1
	local attendu, fondu, invitation = 0, 0, 0
	local rangees: { number } = {}
	local debut = os.clock()
	local fini = false

	local function avancer(dt: number)
		local maintenant = os.clock()
		dt = math.min(dt, 0.1)
		local p = Ouverture.Pauses[pause]
		local rythme, invite = 1, false
		local debute = pause == 1 -- écran d'accueil : on peut appuyer dès qu'il se montre
		if debute then
			debut = maintenant
		end
		if p and (t >= p.A or (debute and appui > 0)) then
			attendu += dt
			if (debute and appui > 0) or maintenant - appui < AVANCE or attendu > p.Attente then
				if debute then
					jouerSon("Marque")
				end
				pause += 1
				attendu, appui = 0, -math.huge
			else
				rythme, invite = p.Rythme, true
			end
		end
		veille += dt * (1 - rythme)
		t = math.min(t + dt * rythme, Ouverture.Duree)
		if p and rythme == 1 and t > p.A and pause == table.find(Ouverture.Pauses, p) then
			t = p.A -- jamais au-delà d'une pause d'un seul bond
		end
		image = Ouverture.image(t, veille, k)
		local i = image

		-- Robot, personnage et télécommande.
		corps.CFrame = i.Robot.Cadre
		AnimationController.film(robot, pose(i, t))
		local parts: { BasePart }, places: { CFrame } = {}, {}
		if acteur then
			local q = i.Pilote
			local poses = Posture.poser(acteur.Gabarit, q.Cadre, {
				Baisse = q.Baisse * k, Penche = q.Penche, Tour = q.Tour, Site = q.Site, Lacet = q.Lacet, Ecart = q.Ecart * k,
				MainG = i.Tele.MainG, MainD = i.Tele.MainD,
			})
			for _, m in acteur.Membres do
				local ici = poses[m.Nom]
				if ici then
					table.insert(parts, m.Part)
					table.insert(places, ici)
				end
			end
			for _, x in acteur.Accessoires do
				local ici = poses[x.Sur]
				if ici then
					table.insert(parts, x.Part)
					table.insert(places, ici * x.Place)
				end
			end
			montrerTete(acteur, q.Tete)
		end
		if tele then
			Telecommande.tenir(tele, i.Tele, k, parts, places)
		end
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
		cacher(true)

		-- Lumières.
		for n, x in spots do
			x.Lumiere.Brightness = x.Force * i.Lampes[n]
			x.Lumiere.Enabled = i.Lampes[n] > 0.02
			if Ouverture.Lampes[n].Nom == "Poursuite" then
				x.Part.CFrame = CFrame.new(i.Suit)
			end
		end
		local change = false
		for n, x in i.Rangees do
			change = change or rangees[n] ~= x
		end
		if change then
			rangees = i.Rangees
			for _, n in neons do
				local x = rangees[n.Rangee] * n.Dose
				n.Part.Color = NOIR:Lerp(n.Couleur, x)
				n.Part.Material = if x > 0.05 then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
			for _, l in lampes do
				local x = if l.Rangee == 0 then 1 else rangees[l.Rangee]
				l.Lumiere.Brightness = l.Force * x
				l.Lumiere.Enabled = x > 0
			end
		end
		Lighting.ClockTime = 0
		Lighting.Brightness = mele(0.35, 1.1, i.Jour)
		Lighting.Ambient = Color3.fromRGB(22, 26, 40):Lerp(ambiance.Ambiant, 0.6 * i.Jour)
		Lighting.OutdoorAmbient = Color3.fromRGB(26, 31, 48):Lerp(ambiance.Dehors, 0.5 * i.Jour)
		Lighting.ExposureCompensation = ambiance.Exposition + 0.1
		net.FocusDistance = i.Net
		net.InFocusRadius = i.Net * 0.4
		net.FarIntensity, net.NearIntensity = i.Flou, i.Flou * 0.5
		net.Enabled = i.Flou > 0.02
		eclat *= math.exp(-9 * dt)
		eclair.Brightness = 0.22 * eclat

		musique.Volume = 0.85 * i.Musique
		musique.PlaybackSpeed += ((if rythme > 0 and rythme < 1 then 0.55 else 1) - musique.PlaybackSpeed) * (1 - math.exp(-9 * dt))
		if (i.Musique > 0) ~= musique.IsPlaying then
			if i.Musique > 0 then
				musique:Play()
			else
				musique:Stop()
			end
		end

		-- Image, titre et invitation.
		fondu = if saute() then fondu + dt / PASSE else 0
		Plateau.montrer(vue.Ecran, i.Bandes, math.max(i.Noir, math.min(fondu, 1)))
		invitation += ((if debute and pause == 1 and t > 0.8 and not saute() then 1 else 0) - invitation) * (1 - math.exp(-7 * dt))
		vue.Accueil.Visible = invitation > 0.02
		if vue.Accueil.Visible then
			vue.Accueil.Text = if PreferencesController.appareil() == "Tactile" then commande() else `APPUIE SUR {commande()}`
			vue.Accueil.TextTransparency = 1 - invitation * (0.72 + 0.28 * math.cos(maintenant * 3.2))
			vue.Ombre.Transparency = 1 - 0.6 * invitation
		end
		vue.Invite.Visible = invite and p ~= nil and p.Texte ~= nil
		if invite and p and p.Texte then
			vue.Touche.Texte.Text = commande()
			vue.Action.Text = p.Texte
			local bat = (maintenant * 1.4) % 1
			vue.Anneau.Thickness = 1 + 9 * bat
			vue.Anneau.Transparency = bat
		end
		local quand = titreA
		if quand then
			local u = maintenant - quand
			local entre = 1 - (1 - math.clamp(u / 0.5, 0, 1)) ^ 3
			vue.Titre.GroupTransparency = 1 - math.clamp(u / 0.22, 0, 1)
			vue.Grandeur.Scale = mele(1.35, 0.98, entre) + 0.008 * u
			vue.Trait.Size = UDim2.new(0.42 * entre, 0, 0, 10)
			vue.Reflet.Offset = Vector2.new(mele(-1, 1, math.clamp((u - 0.35) / 1.3, 0, 1)), 0)
		end

		while evenement <= #Ouverture.Evenements and t >= Ouverture.Evenements[evenement].A do
			local e = Ouverture.Evenements[evenement]
			evenement += 1
			local faire = actions[e.Nom]
			if faire and not passe then
				faire(e.N or 1)
			end
		end
		if fondu >= 1 or t >= Ouverture.Duree or maintenant - debut > LIMITE or joueur:GetAttribute("Carte") ~= Liste.Accueil then
			fini = true
		end
	end

	Plateau.tourner("Film", avancer, function()
		return image.Camera, image.Champ, image.Net
	end, function()
		return fini
	end, apres)
end

-- Joue la cinématique et attend sa fin. `accueil` : commence par l'écran d'accueil.
function FilmController.jouer(decor: Folder, accueil: boolean?)
	if enCours then
		return
	end
	enCours = true
	local passe = false
	local vue = interface(function()
		passe = true
	end)
	Plateau.jouer("Film", function(apres)
		lancer(decor, vue, apres, function()
			return passe
		end, accueil == true)
	end, function()
		vue.Ecran.Noir.BackgroundTransparency = 0
		vue.Invite.Visible, vue.Titre.Visible, vue.Accueil.Visible, vue.Ecran.Passer.Objet.Visible = false, false, false, false
	end)
	enCours = false
	task.spawn(function()
		local fin = os.clock()
		while os.clock() - fin < 0.6 do
			local e, part = vue.Ecran, (os.clock() - fin) / 0.6
			e.Noir.BackgroundTransparency, e.Haut.BackgroundTransparency, e.Bas.BackgroundTransparency = part, part, part
			for _, s in vue.Gui:GetChildren() do
				if s:IsA("Sound") then
					s.Volume *= 0.9
				end
			end
			RunService.RenderStepped:Wait()
		end
		vue.Gui:Destroy()
	end)
end

function FilmController.demarrer()
	DecorController.surArrivee(function(decor)
		-- Les réglages gardés disent si le joueur en veut.
		local debut = os.clock()
		while not PreferencesController.recues() and os.clock() - debut < 3 do
			task.wait()
		end
		if PreferencesController.valeurs().Film then
			FilmController.jouer(decor, true)
		end
	end)
	ReglagesController.surFilm(function()
		local decor = DecorController.dossier()
		if decor and not DecorController.arene() then
			FilmController.jouer(decor)
		end
	end)
end

return FilmController
