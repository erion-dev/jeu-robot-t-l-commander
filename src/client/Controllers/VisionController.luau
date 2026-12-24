--!strict
-- Vision du pilote : elle se trouble quand son robot est touché à la tête, puis revient. Tête presque
-- cassée, les bords de l'image restent rouges.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PreferencesController = require(script.Parent.PreferencesController)
local SonController = require(script.Parent.SonController)
local Croissant = require(ReplicatedStorage.Shared.Assets).Effets.Croissant

local VisionController = {}

local DUREE = 1.8 -- secondes pour retrouver une vue nette après un choc complet
local FAIBLE = 0.35 -- part de vie de la tête sous laquelle les bords rougissent

local trouble = 0
local flou: BlurEffect
local couleurs: ColorCorrectionEffect
local bords: { Frame } = {}
local secousse = 0
local alerte = false -- une grenade va sauter tout près : les bords battent
local mort, agonie = false, 0 -- notre personnage vient d'être tué : tout rougit et perd ses couleurs
local poussee = 0 -- élargit la vue pendant un élan
local pince = 0 -- resserre la vue d'un coup quand on touche ou qu'on détruit
local courant = false
local course = 0 -- 0 à 1 : la vue s'élargit un peu tant qu'on court
local elargie = false -- le champ de vision n'est pas celui des réglages

-- D'où viennent les coups reçus : un arc fin autour du viseur, tourné vers celui qui frappe. Bleu : on a paré.
local INDICES, INDICE = 3, 1.1 -- combien à la fois, secondes
type Indice = { Cadre: Frame, Arc: ImageLabel, De: any, Vers: Vector3, Debut: number }
local indices: { Indice } = {}
function VisionController.indiquer(de: any, vers: Vector3, pare: boolean)
	local choix = indices[1]
	for _, x in indices do
		if x.De == de then
			choix = x
			break
		elseif x.Debut < choix.Debut then
			choix = x
		end
	end
	if choix and (vers * Vector3.new(1, 0, 1)).Magnitude > 0.5 then
		choix.De, choix.Vers, choix.Debut = de, vers * Vector3.new(1, 0, 1), os.clock()
		choix.Arc.ImageColor3 = if pare then Color3.fromRGB(110, 185, 255) else Color3.fromRGB(255, 74, 58)
	end
end

local function indiquer(regard: Vector3)
	local maintenant = os.clock()
	for _, x in indices do
		local part = (maintenant - x.Debut) / INDICE
		x.Cadre.Visible = part < 1
		if part < 1 then
			local angle = math.atan2(regard.X * x.Vers.Z - regard.Z * x.Vers.X, regard.X * x.Vers.X + regard.Z * x.Vers.Z)
			x.Cadre.Rotation = math.deg(angle) + 180 -- l'image est un arc posé en bas
			x.Arc.ImageTransparency = 0.12 + 0.88 * part * part
			local large = 1 + 0.16 * math.max(0, 1 - part * 7) -- il se resserre en arrivant
			x.Arc.Size = UDim2.fromScale(large, large)
		end
	end
end

-- `force` : 0 à 1.
function VisionController.troubler(force: number)
	trouble = math.clamp(math.max(trouble, force) + force * 0.25, 0, 1)
end

-- Fait trembler la caméra un court instant.
function VisionController.secouer(force: number)
	secousse = math.clamp(math.max(secousse, force * PreferencesController.valeurs().Secousses / 100), 0, 1.6)
end

-- Danger immédiat : les bords de l'image battent en rouge.
function VisionController.alerter(oui: boolean)
	alerte = oui
end

-- Notre personnage est tué, ou de nouveau vivant.
function VisionController.mourir(oui: boolean)
	if oui and not mort then
		agonie = 1
	end
	mort = oui
end

-- Sensation de vitesse d'un élan.
function VisionController.elancer()
	poussee = 1
end

-- Un de nos coups porte : la vue se resserre un instant. `force` : 0 à 1.
function VisionController.pincer(force: number)
	pince = math.max(pince, force * PreferencesController.valeurs().Secousses / 100)
end

-- On court, robot ou à pied.
function VisionController.courir(oui: boolean)
	courant = oui
end

-- `tete` : part de vie de la tête de son robot, nil quand on ne pilote pas. À appeler caméra placée.
function VisionController.avancer(tete: number?, dt: number)
	if not tete then
		trouble = 0
	end
	trouble = math.max(0, trouble - dt / DUREE)
	local force = trouble * trouble * (3 - 2 * trouble)
	SonController.etouffer(math.max(force * 0.9, agonie))
	flou.Enabled = force > 0
	flou.Size = 26 * force
	-- Mort : un voile rouge d'un coup, qui s'éclaircit pour laisser voir son corps.
	agonie += ((if mort then 0.45 else 0) - agonie) * (1 - math.exp(-(if mort then 1.6 else 5) * dt))
	couleurs.Enabled = force > 0 or agonie > 0.01
	couleurs.Saturation = -0.6 * math.max(force, agonie)
	couleurs.Contrast = 0.15 * math.max(force, agonie)
	couleurs.TintColor = Color3.new(1, 1 - 0.25 * force - 0.5 * agonie, 1 - 0.3 * force - 0.5 * agonie)

	local camera = workspace.CurrentCamera
	if camera then
		local normal = PreferencesController.valeurs().Champ
		poussee *= math.exp(-5 * dt)
		course += ((if courant then 1 else 0) - course) * (1 - math.exp(-7 * dt))
		pince *= math.exp(-9 * dt)
		local large = 14 * poussee + 6 * course - 7 * pince
		indiquer(camera.CFrame.LookVector)
		secousse = math.max(0, secousse - dt * (1 + secousse * 3.5))
		if tete and secousse > 0.01 then
			-- Déplacement et roulis seulement : le regard, donc la visée, ne bouge pas.
			local t, f = os.clock() * 34, secousse * secousse * 0.5 + secousse * 0.12
			camera.CFrame *= CFrame.new(math.noise(t, 0) * f * 1.6, math.noise(0, t) * f * 1.6, 0) * CFrame.Angles(0, 0, math.noise(t, t) * f * 0.09)
		end
		if force > 0 or math.abs(large) > 0.05 then
			-- Balancement lent : la vue tangue, le regard ne bouge pas.
			local t = os.clock()
			elargie = true
			camera.CFrame *= CFrame.Angles(0, 0, math.sin(t * 6) * 0.07 * force)
			camera.FieldOfView = normal + math.sin(t * 4.3) * 5 * force + large
		elseif elargie or camera.FieldOfView ~= normal then
			camera.FieldOfView = normal
			elargie = false
		end
	end

	local rouge = if tete and tete > 0 then math.clamp((FAIBLE - tete) / FAIBLE, 0, 1) * 0.5 else 0
	rouge = math.max(rouge, force * 0.6, if agonie > 0.01 then agonie * 0.9 else 0, if alerte and tete then 0.35 + 0.3 * math.sin(os.clock() * 14) else 0)
	for _, bord in bords do
		bord.Visible = rouge > 0
		bord.BackgroundTransparency = 1 - rouge
	end
end

function VisionController.demarrer()
	flou = Instance.new("BlurEffect")
	flou.Name = "Trouble"
	flou.Enabled = false
	flou.Parent = Lighting
	couleurs = Instance.new("ColorCorrectionEffect")
	couleurs.Name = "TroubleCouleurs"
	couleurs.Enabled = false
	couleurs.Parent = Lighting

	local gui = Instance.new("ScreenGui")
	gui.Name = "Vision"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = -1
	-- Quatre bords en dégradé : gauche, haut, droite, bas.
	for i = 0, 3 do
		local vertical = i % 2 == 1
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(200, 25, 20)
		f.Size = if vertical then UDim2.fromScale(1, 0.22) else UDim2.fromScale(0.16, 1)
		f.AnchorPoint = Vector2.new(if i == 2 then 1 else 0, if i == 3 then 1 else 0)
		f.Position = UDim2.fromScale(f.AnchorPoint.X, f.AnchorPoint.Y)
		f.Visible = false
		local d = Instance.new("UIGradient")
		d.Rotation = i * 90
		d.Transparency = NumberSequence.new(0, 1)
		d.Parent = f
		f.Parent = gui
		table.insert(bords, f)
	end
	for i = 1, INDICES do
		local cadre = Instance.new("Frame")
		cadre.Name = "Coup"
		cadre.AnchorPoint = Vector2.new(0.5, 0.5)
		cadre.Position = UDim2.fromScale(0.5, 0.5)
		cadre.Size = UDim2.fromScale(0.46, 0.46)
		cadre.SizeConstraint = Enum.SizeConstraint.RelativeYY
		cadre.BackgroundTransparency = 1
		cadre.Visible = false
		local arc = Instance.new("ImageLabel")
		arc.AnchorPoint = Vector2.new(0.5, 0.5)
		arc.Position = UDim2.fromScale(0.5, 0.5)
		arc.Size = UDim2.fromScale(1, 1)
		arc.BackgroundTransparency = 1
		arc.Image = `rbxassetid://{Croissant}`
		-- Seulement le milieu de l'arc.
		local fondu = Instance.new("UIGradient")
		fondu.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.22, 1), NumberSequenceKeypoint.new(0.42, 0),
			NumberSequenceKeypoint.new(0.58, 0), NumberSequenceKeypoint.new(0.78, 1), NumberSequenceKeypoint.new(1, 1),
		})
		fondu.Parent = arc
		arc.Parent = cadre
		cadre.Parent = gui
		indices[i] = { Cadre = cadre, Arc = arc, De = nil, Vers = Vector3.zero, Debut = -math.huge }
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return VisionController
