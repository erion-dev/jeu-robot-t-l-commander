--!strict
-- L'éclat des robots métallisés (or, chrome...) : une petite lampe se tient entre eux et la caméra, et son reflet court sur la coque quand on
-- tourne autour ; de temps en temps, un point brille. Roblox n'éclaire pas assez le métal dans une carte fermée. Seulement les plus proches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Modifs = require(ReplicatedStorage.Shared.Robots.Modifs)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local Appareil = require(script.Parent.Appareil)
local EffetsController = require(script.Parent.EffetsController)

local EclatController = {}

local LEGER = Appareil.leger()
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local PLUS = 3 -- robots éclairés à la fois ; un seul si l'appareil peine
local LOIN = 90
local REGARD = 0.25 -- secondes entre deux choix

type Eclat = { Robot: Model?, Part: Part, Lampe: PointLight, Point: Attachment, Brille: ParticleEmitter, Prochain: number }
local eclats: { Eclat } = {}
local hasard = Random.new()

-- La couleur métallisée de ce robot ; nil : il n'en a pas.
local function metal(modele: Instance): Color3?
	local equipement = Modifs.lire(modele:GetAttribute("Equipement"))
	local couleur, _, brillante = Modifs.couleur(equipement, "Coque")
	return if brillante then couleur else nil
end

local function choisir(camera: Vector3)
	local proches: { { Robot: Model, Loin: number, Couleur: Color3 } } = {}
	local robots = workspace:FindFirstChild("Robots")
	for _, m in if robots then robots:GetChildren() else {} do
		local r = if m:IsA("Model") then m.PrimaryPart else nil
		local loin = if r and not m:GetAttribute("Detruit") then (r.Position - camera).Magnitude else math.huge
		local couleur = if loin < LOIN then metal(m) else nil
		if couleur then
			table.insert(proches, { Robot = m :: Model, Loin = loin, Couleur = couleur })
		end
	end
	table.sort(proches, function(a: any, b: any)
		return a.Loin < b.Loin
	end)
	for i, e in eclats do
		local x = if LEGER and i > 1 then nil else proches[i]
		e.Robot = if x then x.Robot else nil
		e.Lampe.Enabled = x ~= nil
		if x then
			local k = Taille.de(x.Robot)
			e.Lampe.Color = x.Couleur:Lerp(Color3.new(1, 1, 1), 0.55)
			e.Lampe.Range = math.min(17 * k, 60)
			e.Brille.Color = ColorSequence.new(Color3.new(1, 1, 1), x.Couleur:Lerp(Color3.new(1, 1, 1), 0.4))
		end
	end
end

local attente = 0
local function suivre(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local oeil = camera.CFrame
	attente -= dt
	if attente <= 0 then
		attente = REGARD
		choisir(oeil.Position)
	end
	local maintenant = os.clock()
	for _, e in eclats do
		local r = if e.Robot then e.Robot.PrimaryPart else nil
		if not (e.Robot and r) then
			continue
		end
		local k = Taille.de(e.Robot)
		local vers = oeil.Position - r.Position
		vers = if vers.Magnitude > 1 then vers.Unit else Vector3.yAxis
		local balance = math.sin(maintenant * 0.6) * 4
		e.Part.Position = r.Position + (vers * 7.5 + oeil.RightVector * balance + Vector3.yAxis * 6) * k
		if maintenant > e.Prochain then
			e.Prochain = maintenant + hasard:NextNumber(0.5, 1.6)
			local cote, haut = hasard:NextNumber(-1, 1), hasard:NextNumber(0, 1)
			e.Point.WorldPosition = r.Position + (oeil.RightVector * cote * 3.4 + Vector3.yAxis * (1 + 2.6 * haut * (1 - 0.5 * math.abs(cote))) + vers * 2.6) * k
			e.Brille:Emit(1)
		end
	end
end

function EclatController.demarrer()
	for i = 1, PLUS do
		local part = Instance.new("Part")
		part.Name = "Eclat"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Transparency = 1
		part.Size = Vector3.one * 0.2
		local lampe = Instance.new("PointLight")
		lampe.Brightness = 1.7
		lampe.Shadows = false
		lampe.Enabled = false
		lampe.Parent = part
		local point = Instance.new("Attachment")
		point.Parent = part
		local brille = EffetsController.Outils.emetteur(point, { Texture = "Eclat", Couleur = Color3.new(1, 1, 1), Taille = { 0, 1.5, 0 }, Transparence = { 0.1, 0, 0.3 }, Vie = { 0.28, 0.4 }, Tourne = 40 })
		brille.LockedToPart = true
		part.Parent = workspace
		eclats[i] = { Robot = nil, Part = part, Lampe = lampe, Point = point, Brille = brille, Prochain = 0 }
	end
	RunService:BindToRenderStep("Eclats", Enum.RenderPriority.Camera.Value + 5, suivre)
end

return EclatController
