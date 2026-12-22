--!strict
-- Télécommande : les commandes habituelles de Roblox (clavier, manche tactile, manette) dirigent le
-- robot par rapport à la caméra. R, Y (manette) ou le bouton : passer du robot à son personnage.
-- V, croix haut (manette) ou le bouton : passer de la première personne à la vue de derrière.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Reglages = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Conduite = require(ReplicatedStorage.Shared.Robots.Conduite)
local ViseeController = require(script.Parent.ViseeController)

local PilotageController = {}

local joueur = Players.LocalPlayer
local commandes: any
local racine: BasePart?
local pilote = true
local premiere = true
local conduite: Conduite.Conduite?
local bouton: TextButton
local boutonVue: TextButton
local marcheAvant: { Vitesse: number, Saut: number, Puissance: number }?
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function humanoide(): Humanoid?
	return joueur.Character and joueur.Character:FindFirstChildOfClass("Humanoid")
end

-- Le personnage reste sur place pendant qu'on pilote : ses commandes servent au robot.
local function appliquer()
	local camera = workspace.CurrentCamera
	local h = humanoide()
	local enPilotage = pilote and racine ~= nil
	if h then
		if enPilotage and not marcheAvant then
			marcheAvant = { Vitesse = h.WalkSpeed, Saut = h.JumpHeight, Puissance = h.JumpPower }
			h.WalkSpeed, h.JumpHeight, h.JumpPower, h.AutoRotate = 0, 0, 0, false
		elseif not enPilotage and marcheAvant then
			h.WalkSpeed, h.JumpHeight, h.JumpPower = marcheAvant.Vitesse, marcheAvant.Saut, marcheAvant.Puissance
			h.AutoRotate = true
			marcheAvant = nil
		end
	end
	local detruit = racine ~= nil and racine.Parent ~= nil and racine.Parent:GetAttribute("Detruit") == true
	local cockpit = enPilotage and premiere and not detruit
	ViseeController.regler(if enPilotage and not detruit then racine else nil, cockpit)
	if camera then
		camera.CameraSubject = if cockpit then ViseeController.oeil() elseif enPilotage then racine else h
	end
	joueur.CameraMode = if cockpit then Enum.CameraMode.LockFirstPerson else Enum.CameraMode.Classic
	-- L'ordre compte : le minimum ne doit jamais dépasser le maximum.
	if cockpit then
		joueur.CameraMinZoomDistance = 0.5
		joueur.CameraMaxZoomDistance = 0.5
	elseif enPilotage then
		joueur.CameraMaxZoomDistance = 34
		joueur.CameraMinZoomDistance = 16
	else
		joueur.CameraMinZoomDistance = 0.5
		joueur.CameraMaxZoomDistance = 30
	end
	bouton.Text = if pilote then "Quitter le robot (R)" else "Piloter le robot (R)"
	boutonVue.Visible = enPilotage
	boutonVue.Text = if premiere then "Vue de derrière (V)" else "Première personne (V)"
end

local function changerVue()
	if pilote and racine then
		premiere = not premiere
		appliquer()
	end
end

-- Coup reçu par notre robot.
function PilotageController.pousser(poussee: Vector3)
	if conduite then
		Conduite.pousser(conduite, poussee)
	end
end

local function basculer()
	pilote = not pilote
	appliquer()
end

local function direction(): Vector3
	local camera = workspace.CurrentCamera
	if not (pilote and commandes and camera) then
		return Vector3.zero
	end
	local m = commandes:GetMoveVector()
	local avant = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	if avant.Magnitude < 1e-3 or m.Magnitude < 0.08 then
		return Vector3.zero
	end
	avant = avant.Unit
	local voulu = Vector3.new(-avant.Z, 0, avant.X) * m.X - avant * m.Z
	return if voulu.Magnitude > 1 then voulu.Unit else voulu
end

local function conduire(dt: number)
	if racine and conduite then
		Conduite.avancer(conduite, racine, direction(), dt, rayon)
	end
end

local function interface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Telecommande"
	gui.ResetOnSpawn = false
	local function creer(nom: string, x: number, action: () -> ()): TextButton
		local b = Instance.new("TextButton")
		b.Name = nom
		b.AnchorPoint = Vector2.new(0.5, 0)
		b.Position = UDim2.new(0.5, x, 0, 8)
		b.Size = UDim2.fromOffset(190, 44)
		b.BackgroundColor3 = Color3.fromRGB(32, 35, 42)
		b.TextColor3 = Color3.fromRGB(255, 255, 255)
		b.Font = Enum.Font.GothamBold
		b.TextSize = 15
		b.Selectable = false -- à la manette : touches Y et croix haut
		b.Parent = gui
		local coin = Instance.new("UICorner")
		coin.CornerRadius = UDim.new(0, 10)
		coin.Parent = b
		local trait = Instance.new("UIStroke")
		trait.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		trait.Color = Reglages.Couleurs.Accent
		trait.Thickness = 2
		trait.Parent = b
		b.Activated:Connect(function()
			action()
		end)
		return b
	end
	bouton = creer("Bascule", -100, basculer)
	boutonVue = creer("Vue", 100, changerVue)
	gui.Parent = joueur:WaitForChild("PlayerGui")
end

function PilotageController.demarrer()
	interface()
	ContextActionService:BindAction("BasculerPilotage", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			basculer()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonY)
	ContextActionService:BindAction("ChangerVue", function(_, etat)
		if etat == Enum.UserInputState.Begin then
			changerVue()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.V, Enum.KeyCode.DPadUp)

	task.spawn(function()
		local module = joueur:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: ModuleScript
		commandes = (require :: any)(module):GetControls()
	end)
	joueur.CharacterAdded:Connect(function(personnage)
		personnage:WaitForChild("Humanoid", 10)
		marcheAvant = nil
		task.wait() -- la caméra de Roblox choisit d'abord le personnage
		appliquer()
	end)
	task.spawn(function()
		rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
		local robots = workspace:WaitForChild("Robots")
		local function suivre(modele: Instance)
			if modele.Name == `Robot_{joueur.UserId}` then
				local r = modele:WaitForChild("Racine", 30) :: BasePart?
				if r then
					conduite = Conduite.nouvelle(r)
					-- Robot détruit : on regarde la scène de l'extérieur.
					modele:GetAttributeChangedSignal("Detruit"):Connect(appliquer)
					racine = r
					appliquer()
				end
			end
		end
		robots.ChildAdded:Connect(suivre)
		robots.ChildRemoved:Connect(function(modele)
			if racine and racine.Parent == modele then
				racine = nil
				appliquer()
			end
		end)
		for _, modele in robots:GetChildren() do
			suivre(modele)
		end
	end)
	RunService.PreSimulation:Connect(conduire)
end

return PilotageController
