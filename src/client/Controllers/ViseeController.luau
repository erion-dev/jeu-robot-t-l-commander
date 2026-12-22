--!strict
-- Regard du pilote : où le canon doit viser, caméra à la première personne et viseur à l'écran.
-- AnimationController appelle `viser` avant de placer le robot piloté, puis `suivre` une fois placé.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Accent = require(ReplicatedStorage.Shared.Robots.Arachnide).Couleurs.Accent

local ViseeController = {}

local PORTEE = 500
local RELEVE = 0.3 -- vue de derrière : la caméra regarde le robot de haut, le canon vise plus haut
local DISTANCE_MIN = 12
local ENVOIS = 0.1 -- secondes entre deux envois de la visée au serveur

local joueur = Players.LocalPlayer
local racine: BasePart?
local premiere = false
local lacet, site = 0, 0
local canon: CFrame?
local oeil: Part
local viseur: Frame
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include
local dernierEnvoi, lacetEnvoye, siteEnvoye = 0, math.huge, math.huge

function ViseeController.oeil(): BasePart
	return oeil
end

-- `r` : robot piloté, nil quand on marche avec son personnage.
function ViseeController.regler(r: BasePart?, premierePersonne: boolean)
	if r ~= racine then
		canon = nil
		if r then
			local _, y = r.CFrame:ToOrientation()
			lacet, site = y, 0
			oeil.CFrame = r.CFrame + Vector3.new(0, 7, 0)
		end
	end
	racine, premiere = r, premierePersonne
	viseur.Visible = false
end

local function envoyer()
	local evenement = ReplicatedStorage:FindFirstChild("Visee") :: UnreliableRemoteEvent?
	local maintenant = os.clock()
	if not evenement or maintenant - dernierEnvoi < ENVOIS then
		return
	end
	-- Un envoi peut se perdre : on répète la visée chaque seconde même sans changement.
	local change = math.abs(lacet - lacetEnvoye) + math.abs(site - siteEnvoye) > 0.01
	if change or maintenant - dernierEnvoi > 1 then
		dernierEnvoi, lacetEnvoye, siteEnvoye = maintenant, lacet, site
		evenement:FireServer(lacet, site)
	end
end

-- Visée voulue pour ce robot, ou nil si ce n'est pas celui qu'on pilote.
function ViseeController.viser(r: BasePart): (number?, number?)
	local camera = workspace.CurrentCamera
	if r ~= racine or not camera then
		return nil, nil
	end
	local regard = camera.CFrame.LookVector
	local plat = Vector3.new(regard.X, 0, regard.Z).Magnitude
	if plat > 1e-3 then
		lacet = math.atan2(-regard.X, -regard.Z)
	end
	site = math.atan2(regard.Y, plat)
	if not premiere then
		site += RELEVE
	elseif canon then
		-- L'œil est au-dessus du canon : on vise le point regardé, pas une ligne parallèle.
		local touche = workspace:Raycast(oeil.Position, regard * PORTEE, rayon)
		local distance = math.max(if touche then touche.Distance else PORTEE, DISTANCE_MIN)
		local point = oeil.Position + regard * distance - canon.Position
		site = math.atan2(point.Y, math.max(Vector3.new(point.X, 0, point.Z).Magnitude, 0.1))
	end
	envoyer()
	return lacet, site
end

-- Le robot piloté vient d'être placé : la caméra se cale sur l'œil et le viseur sur le point visé.
function ViseeController.suivre(r: BasePart, positionOeil: Vector3, nouveauCanon: CFrame)
	local camera = workspace.CurrentCamera
	if r ~= racine or not camera then
		return
	end
	canon = nouveauCanon
	oeil.CFrame = CFrame.new(positionOeil)
	if premiere then
		local cf = camera.CFrame.Rotation + positionOeil
		camera.CFrame = cf
		camera.Focus = cf * CFrame.new(0, 0, -1)
	end
	local bouche = nouveauCanon * Vector3.new(0, 0, -4.9)
	local touche = workspace:Raycast(bouche, nouveauCanon.LookVector * PORTEE, rayon)
	local point = if touche then touche.Position else bouche + nouveauCanon.LookVector * PORTEE
	local ecran, visible = camera:WorldToViewportPoint(point)
	viseur.Visible = visible
	viseur.Position = UDim2.fromOffset(ecran.X, ecran.Y)
end

function ViseeController.demarrer()
	oeil = Instance.new("Part")
	oeil.Name = "Oeil"
	oeil.Size = Vector3.one * 0.2
	oeil.Transparency = 1
	oeil.Anchored = true
	oeil.CanCollide = false
	oeil.CanTouch = false
	oeil.CanQuery = false
	oeil.Parent = workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "Viseur"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	viseur = Instance.new("Frame")
	viseur.Name = "Viseur"
	viseur.AnchorPoint = Vector2.new(0.5, 0.5)
	viseur.Size = UDim2.fromOffset(30, 30)
	viseur.BackgroundTransparency = 1
	viseur.Visible = false
	viseur.Parent = gui
	local function rond(taille: number, plein: boolean)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromOffset(taille, taille)
		f.BackgroundColor3 = Accent
		f.BackgroundTransparency = if plein then 0 else 1
		f.BorderSizePixel = 0
		local coin = Instance.new("UICorner")
		coin.CornerRadius = UDim.new(1, 0)
		coin.Parent = f
		if not plein then
			local trait = Instance.new("UIStroke")
			trait.Color = Accent
			trait.Thickness = 2
			trait.Parent = f
		end
		f.Parent = viseur
	end
	rond(26, false)
	rond(5, true)
	gui.Parent = joueur:WaitForChild("PlayerGui")

	task.spawn(function()
		rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene"), workspace:WaitForChild("Robots") }
	end)
end

return ViseeController
