--!strict
-- La roue des émotes : huit gestes du robot quand on le pilote, huit de son personnage quand on est à pied. Une touche l'ouvre ; un clic, un
-- chiffre, le stick droit de la manette ou un doigt choisit. En gardant la touche enfoncée, la relâcher sur un geste le joue.
-- Le serveur décide pour les robots (EmoteService) ; celles des joueurs passent par le script Animate de Roblox, que tout le monde voit.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Emotes = require(ReplicatedStorage.Shared.Robots.Emotes)
local DecorController = require(script.Parent.DecorController)
local Habillage = require(script.Parent.Habillage)
local PreferencesController = require(script.Parent.PreferencesController)
local SortieController = require(script.Parent.SortieController)
local ViseeController = require(script.Parent.ViseeController)

local EmoteController = {}

local C, P = Habillage.Couleurs, Habillage.Polices
local joueur = Players.LocalPlayer
local COTE, RAYON = 420, 154 -- la roue, et la distance du centre aux boutons
local ECROU = 100
local MAINTENU = 0.22 -- secondes : au-delà, relâcher la touche choisit
local CHIFFRES = { "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight" }

local ouvert = false
local gui: ScreenGui
local roue: Frame
local echelle: UIScale
local titre: TextLabel
local boutonHaut: Habillage.Bouton
local boutons: { Habillage.Bouton } = {}
local liste: { Emotes.Emote } = Emotes.Robots
local survole: number? = nil
local appui = 0
local souris = true
local assis = false

local montrer: (boolean) -> ()

-- Notre robot, en état de marche ; nil : on est à pied, ou spectateur.
local function robot(): Model?
	local robots = workspace:FindFirstChild("Robots")
	local modele = robots and robots:FindFirstChild(`Robot_{joueur.UserId}`)
	return if modele and not modele:GetAttribute("Detruit") then modele :: Model else nil
end

-- Son personnage, s'il marche pour de vrai.
local function pieton(): Humanoid?
	local personnage = joueur.Character
	local h = personnage and personnage:FindFirstChildOfClass("Humanoid")
	local racine = personnage and personnage:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (h and racine) or h.Health <= 0 or racine.Anchored or h.PlatformStand or SortieController.tenu() then
		return nil
	end
	return if not DecorController.arene() or SortieController.aPied() then h else nil
end

local function permis(): { Emotes.Emote }?
	return if DecorController.arene() and robot() then Emotes.Robots elseif pieton() then Emotes.Joueurs else nil
end

local function jouer(e: Emotes.Emote)
	if liste == Emotes.Robots then
		local evenement = ReplicatedStorage:FindFirstChild("Emote") :: RemoteEvent?
		if evenement and robot() then
			evenement:FireServer(e.Cle)
		end
		return
	end
	local h = pieton()
	if not h then
		return
	end
	assis = e.Cle == "sit"
	h.Sit = assis
	if not assis then
		local animate = (h.Parent :: Instance):FindFirstChild("Animate")
		local faire = animate and animate:FindFirstChild("PlayEmote") :: BindableFunction?
		if faire then
			-- Il doit être arrêté : le script de Roblox refuse un geste en pleine course.
			task.delay(0.08, function()
				pcall(function()
					faire:Invoke(e.Cle)
				end)
			end)
		end
	end
end

local function choisir(i: number?)
	local e = if i then liste[i] else nil
	if ouvert and e then
		montrer(false)
		jouer(e)
	end
end

local function peindre()
	for i, b in boutons do
		b.Peindre(if i == survole then C.Accent else C.Sombre, if i == survole then 0 else 0.08)
	end
	local e = if survole then liste[survole] else nil
	titre.Text = if e then e.Nom:upper() else "ÉMOTES"
end

local function habiller()
	for i, b in boutons do
		local e = liste[i]
		b.Objet.Visible = e ~= nil
		if e then
			b.Texte.Text = e.Nom
			Habillage.dessiner(b.Icone :: ImageLabel, e.Icone)
		end
	end
end

-- Elle tient sur un téléphone, et grandit sur un grand écran.
local function ajuster()
	echelle.Scale = math.clamp(math.min(gui.AbsoluteSize.Y - 10, gui.AbsoluteSize.X - 10) / COTE, 0.5, 1.5)
end

local function brancher()
	local haute = Enum.ContextActionPriority.High.Value + 6
	ContextActionService:BindActionAtPriority("EmoteChiffre", function(_, etat, objet: InputObject)
		if etat == Enum.UserInputState.Begin then
			choisir(table.find(CHIFFRES, objet.KeyCode.Name))
		end
		return Enum.ContextActionResult.Sink
	end, false, haute, Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six, Enum.KeyCode.Seven, Enum.KeyCode.Eight)
	-- Le stick droit montre un geste ; la caméra ne bouge pas pendant ce temps.
	ContextActionService:BindActionAtPriority("EmoteStick", function(_, _, objet: InputObject)
		local p = objet.Position
		if math.sqrt(p.X ^ 2 + p.Y ^ 2) > 0.5 then
			survole = math.round(math.atan2(p.X, p.Y) / (math.pi / 4)) % 8 + 1
			peindre()
		end
		return Enum.ContextActionResult.Sink
	end, false, haute, Enum.KeyCode.Thumbstick2)
	ContextActionService:BindActionAtPriority("EmoteManette", function(_, etat, objet: InputObject)
		if etat == Enum.UserInputState.Begin then
			if objet.KeyCode == Enum.KeyCode.ButtonA and survole then
				choisir(survole)
			else
				montrer(false)
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, haute, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB)
end

function montrer(oui: boolean)
	if oui == ouvert then
		return
	end
	if oui then
		local choix = permis()
		if not choix then
			return
		end
		liste = choix
	end
	ouvert, survole = oui, nil
	PreferencesController.bloquer("Emotes", oui)
	ViseeController.liberer(oui)
	roue.Visible = oui
	if oui then
		souris = UserInputService.MouseIconEnabled
		UserInputService.MouseIconEnabled = true
		ajuster()
		habiller()
		peindre()
		brancher()
	else
		UserInputService.MouseIconEnabled = souris
		for _, nom in { "EmoteChiffre", "EmoteStick", "EmoteManette" } do
			ContextActionService:UnbindAction(nom)
		end
	end
end

local function interface()
	gui = Habillage.ecran("Emotes", 4)
	boutonHaut = Habillage.bouton(gui, "Ouvrir", "", UDim2.new(), UDim2.fromOffset(46, 38), C.Sombre, "Emote")
	boutonHaut.Objet.Selectable = false
	boutonHaut.Objet.Activated:Connect(function()
		if ouvert or not PreferencesController.bloque() then
			montrer(not ouvert)
		end
	end)

	roue = Instance.new("Frame")
	roue.Name = "Roue"
	roue.AnchorPoint = Vector2.new(0.5, 0.5)
	roue.Position = UDim2.fromScale(0.5, 0.5)
	roue.Size = UDim2.fromOffset(COTE, COTE)
	roue.BackgroundTransparency = 1
	roue.Visible = false
	roue.Parent = gui
	echelle = Instance.new("UIScale")
	echelle.Parent = roue
	local centre = Habillage.plaque(roue, "Panneau", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(168, 84))
	centre.Name = "Centre"
	centre.AnchorPoint = Vector2.new(0.5, 0.5)
	titre = Habillage.centrer(Habillage.texte(centre, "ÉMOTES", 24, P.Choc, UDim2.fromOffset(10, 26), UDim2.new(1, -20, 0, 30)))
	Habillage.ajuster(titre, 24)
	Habillage.filet(centre, UDim2.fromOffset(24, 62), UDim2.new(1, -48, 0, 2), true)
	for i = 1, 8 do
		local a = (i - 1) * math.pi / 4
		local b = Habillage.tactile(roue, `Geste{i}`, "Emote", " ", C.Sombre)
		b.Objet.Position = UDim2.new(0.5, math.round(math.sin(a) * RAYON), 0.5, math.round(-math.cos(a) * RAYON))
		b.Objet.Size = UDim2.fromOffset(ECROU, ECROU)
		Habillage.grossir(b.Texte, 16)
		b.Objet.Activated:Connect(function()
			choisir(i)
		end)
		b.Objet.MouseEnter:Connect(function()
			survole = i
			peindre()
		end)
		b.Objet.MouseLeave:Connect(function()
			if survole == i then
				survole = nil
				peindre()
			end
		end)
		boutons[i] = b
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(ajuster)
	gui.Parent = joueur:WaitForChild("PlayerGui")
	ajuster()
end

function EmoteController.demarrer()
	interface()
	PreferencesController.lier("Emote", function(etat)
		if etat == Enum.UserInputState.Begin then
			if not PreferencesController.pris("Emotes") then
				montrer(not ouvert)
				appui = os.clock()
			end
		elseif ouvert and survole and os.clock() - appui > MAINTENU then
			choisir(survole)
		end
		return nil
	end, nil, true)
	RunService:BindToRenderStep("Emotes", Enum.RenderPriority.Camera.Value + 4, function()
		local h = if assis then pieton() else nil
		if h and (h.MoveDirection.Magnitude > 0.1 or h.Jump) then
			h.Sit, assis = false, false -- il se relève en marchant
		end
		local choix = permis()
		if ouvert and choix ~= liste then
			montrer(false) -- robot détruit, attrapé, ou parti ailleurs
		end
		Habillage.ranger(boutonHaut, "Emote", DecorController.arene())
		boutonHaut.Objet.Visible = choix ~= nil
	end)
end

return EmoteController
