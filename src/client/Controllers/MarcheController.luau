--!strict
-- Le joueur à pied : son dash (dans le hangar, ou dans une arène quand il a lâché la télécommande), la traînée de lumière que tout
-- le monde voit derrière quelqu'un qui dashe, et la sensibilité de la vue de Roblox à la manette et au doigt.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Regard = require(ReplicatedStorage.Shared.Reglages.Regard)
local EffetsController = require(script.Parent.EffetsController)
local PreferencesController = require(script.Parent.PreferencesController)
local VisionController = require(script.Parent.VisionController)

local MarcheController = {}

local VITESSE = 64 -- studs/s au départ du dash ; un joueur marche à 16
local FIN = 26
local DUREE = 0.26
local REPOS = 1.1 -- secondes entre deux dashs
local RAPIDE = 34 -- au-dessus de cette vitesse, un personnage laisse une traînée
local BLEU = Color3.fromRGB(28, 27, 33)

local joueur = Players.LocalPlayer
local dernier = -REPOS
local bouton: TextButton
local plein: Frame
local avant: Vector3? -- direction regardée à l'image d'avant
local aPied = false
local traines: { [Player]: number } = {} -- prochaine silhouette de chacun

local function racineDe(j: Player): (BasePart?, Humanoid?)
	local p = j.Character
	if not p then
		return nil, nil
	end
	return p:FindFirstChild("HumanoidRootPart") :: BasePart?, p:FindFirstChildOfClass("Humanoid")
end

-- `oui` : le joueur dirige son personnage, pas un robot.
function MarcheController.marcher(oui: boolean)
	aPied = oui
	avant = nil
end

-- Élan au sol : là où on marche, ou tout droit.
function MarcheController.dash()
	local racine, h = racineDe(joueur)
	local maintenant = os.clock()
	if not (aPied and racine and h) or h.Health <= 0 or h.Sit or maintenant - dernier < REPOS or PreferencesController.bloque() then
		return
	end
	dernier = maintenant
	local vers = h.MoveDirection
	if vers.Magnitude < 0.1 then
		vers = racine.CFrame.LookVector
	end
	vers *= Vector3.new(1, 0, 1)
	vers = if vers.Magnitude > 0.01 then vers.Unit else Vector3.zAxis
	-- La poussée ne touche pas à la hauteur : on peut dasher en l'air, et on retombe normalement.
	local attache = Instance.new("Attachment")
	attache.Name = "Dash"
	attache.Parent = racine
	local poussee = Instance.new("LinearVelocity")
	poussee.Attachment0 = attache
	poussee.RelativeTo = Enum.ActuatorRelativeTo.World
	poussee.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	poussee.PrimaryTangentAxis = Vector3.xAxis
	poussee.SecondaryTangentAxis = Vector3.zAxis
	poussee.ForceLimitsEnabled = false
	poussee.PlaneVelocity = Vector2.new(vers.X, vers.Z) * VITESSE
	poussee.Parent = attache
	Debris:AddItem(attache, DUREE + 0.1)
	VisionController.elancer()
	task.spawn(function()
		while os.clock() - maintenant < DUREE and attache.Parent do
			local reste = 1 - (os.clock() - maintenant) / DUREE
			poussee.PlaneVelocity = Vector2.new(vers.X, vers.Z) * (FIN + (VITESSE - FIN) * reste)
			RunService.PreSimulation:Wait()
		end
		attache:Destroy()
	end)
end

-- Traînée derrière tous ceux qui dashent : on la voit à leur vitesse, personne n'a rien à envoyer.
local function trainer()
	local camera = workspace.CurrentCamera
	local maintenant = os.clock()
	for _, j in Players:GetPlayers() do
		local racine = racineDe(j)
		local personnage = j.Character
		if racine and personnage and camera then
			local v = racine.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			local vite = v.Magnitude > RAPIDE and v.Magnitude < 90 and not racine.Anchored
			if not vite then
				traines[j] = nil
			elseif (camera.CFrame.Position - racine.Position).Magnitude < 160 then
				local prochaine = traines[j]
				if not prochaine then
					EffetsController.elanPieton(racine.Position, v.Unit)
				end
				if not prochaine or maintenant >= prochaine then
					traines[j] = maintenant + 0.045
					local parts: { BasePart } = {}
					for _, d in personnage:GetChildren() do
						if d:IsA("BasePart") and d.Transparency < 0.9 and d.LocalTransparencyModifier < 0.5 then
							table.insert(parts, d)
						end
					end
					EffetsController.fantome(parts)
				end
			end
		end
	end
end

-- Vue de Roblox, à pied : la manette et le doigt n'ont pas de réglage de sensibilité à eux.
local function regarder()
	local camera = workspace.CurrentCamera
	if not (aPied and camera) or camera.CameraType ~= Enum.CameraType.Custom then
		avant = nil
		return
	end
	local ici = camera.CFrame.LookVector
	local facteur, inverse = PreferencesController.sensibilite()
	if avant and (facteur ~= 1 or inverse) and (avant - ici).Magnitude > 1e-4 then
		local lacet, site = Regard.ajuster(avant, ici, facteur, inverse)
		local recul = (camera.CFrame.Position - camera.Focus.Position).Magnitude
		local tour = CFrame.fromOrientation(site, lacet, 0)
		camera.CFrame = tour + camera.Focus.Position - tour.LookVector * recul
		ici = tour.LookVector
	end
	avant = ici
end

local function interface()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Marche"
	gui.ResetOnSpawn = false
	bouton = Instance.new("TextButton")
	bouton.Name = "Dash"
	bouton.AnchorPoint = Vector2.new(0.5, 0.5)
	bouton.BackgroundColor3 = BLEU
	bouton.BackgroundTransparency = 0.25
	bouton.TextColor3 = Color3.new(1, 1, 1)
	bouton.Font = Enum.Font.GothamBold
	bouton.Text = "DASH"
	bouton.Selectable = false
	bouton.Visible = false
	bouton.ClipsDescendants = true
	bouton.Parent = gui
	local coin = Instance.new("UICorner")
	coin.CornerRadius = UDim.new(1, 0)
	coin.Parent = bouton
	local trait = Instance.new("UIStroke")
	trait.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	trait.Color = Color3.fromRGB(40, 190, 255)
	trait.Thickness = 2
	trait.Parent = bouton
	plein = Instance.new("Frame") -- pastille éteinte pendant le repos
	plein.Size = UDim2.fromScale(1, 1)
	plein.BackgroundColor3 = Color3.new(0, 0, 0)
	plein.BackgroundTransparency = 0.5
	plein.BorderSizePixel = 0
	plein.Parent = bouton
	coin:Clone().Parent = plein
	bouton.Activated:Connect(MarcheController.dash)
	gui.Parent = joueur:WaitForChild("PlayerGui")
	-- À gauche du bouton de saut de Roblox, qui grandit sur tablette.
	local function placer()
		local petit = math.min(gui.AbsoluteSize.X, gui.AbsoluteSize.Y) <= 500
		local k = PreferencesController.valeurs().BoutonsTactiles / 100
		local cote = (if petit then 62 else 92) * k
		bouton.Size = UDim2.fromOffset(cote, cote)
		bouton.TextSize = cote * 0.22
		bouton.Position = if petit then UDim2.new(1, -108 - cote / 2, 1, -52) else UDim2.new(1, -186 - cote / 2, 1, -140)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placer)
	PreferencesController.surChangement(placer)
end

function MarcheController.demarrer()
	interface()
	Players.PlayerRemoving:Connect(function(j)
		traines[j] = nil
	end)
	RunService:BindToRenderStep("Marche", Enum.RenderPriority.Camera.Value + 1, function()
		regarder()
		trainer()
		bouton.Visible = aPied and UserInputService.TouchEnabled and PreferencesController.appareil() == "Tactile"
		plein.Visible = os.clock() - dernier < REPOS
	end)
end

return MarcheController
