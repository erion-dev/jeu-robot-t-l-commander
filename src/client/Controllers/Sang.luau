--!strict
-- Le sang de quelqu'un qui meurt : des gouttes qui volent, tombent et tachent le sol ou les murs, une traînée derrière son corps, et une flaque
-- qui grandit sous lui. Rouge vif, en petits cubes et en disques plats : un dessin, pas du vrai sang. Le réglage « Sang » l'enlève.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Textures = require(ReplicatedStorage.Shared.Assets).Effets
local Appareil = require(script.Parent.Appareil)
local PreferencesController = require(script.Parent.PreferencesController)

local Sang = {}

local LEGER = Appareil.leger() -- téléphone : moins de gouttes
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local VIF, SOMBRE = Color3.fromRGB(205, 18, 22), Color3.fromRGB(140, 8, 12)
local GOUTTES, TACHES = 110, 90 -- à la fois ; le tiers si l'appareil peine
local TIENT = 10 -- secondes qu'une tache reste
local CHUTE = 90 -- studs par seconde, chaque seconde : un peu moins que la pesanteur, on les voit mieux

type Goutte = { Part: Part, Vitesse: Vector3, Fin: number }
type Tache = { Part: Part, Fin: number }
type Plaie = { Tronc: BasePart, Depuis: number, Goutte: number, Flaque: boolean }

local hasard = Random.new()
local dossier: Folder
local gouttes: { Goutte } = {}
local taches: { Tache } = {}
local plaies: { Plaie } = {}
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function piece(forme: Enum.PartType, taille: Vector3, couleur: Color3): Part
	local p = Instance.new("Part")
	p.Name = "Sang"
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
	p.Shape = forme
	p.Material = Enum.Material.SmoothPlastic
	p.Color = couleur
	p.Size = taille
	return p
end

-- Une tache ronde, posée contre cette surface.
local function tacher(position: Vector3, normale: Vector3, large: number, duree: number)
	if #taches >= (if LEGER then TACHES // 3 else TACHES) then
		local vieille = table.remove(taches, 1)
		if vieille then
			vieille.Part:Destroy()
		end
	end
	local epais = hasard:NextNumber(0.04, 0.09) -- jamais deux à la même hauteur : elles scintilleraient
	local p = piece(Enum.PartType.Cylinder, Vector3.new(epais, large * 0.3, large * 0.3), VIF:Lerp(SOMBRE, hasard:NextNumber(0.2, 0.9)))
	p.Reflectance = 0.04
	local cote = if math.abs(normale.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
	p.CFrame = CFrame.fromMatrix(position, normale, cote:Cross(normale).Unit)
	p.Parent = dossier
	TweenService:Create(p, TweenInfo.new(duree, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(epais, large, large) }):Play()
	table.insert(taches, { Part = p, Fin = os.clock() + duree + TIENT })
end

local function perdre(position: Vector3, vitesse: Vector3, gros: number)
	if #gouttes >= (if LEGER then GOUTTES // 3 else GOUTTES) then
		return
	end
	local p = piece(Enum.PartType.Block, Vector3.one * gros, VIF:Lerp(SOMBRE, hasard:NextNumber(0, 0.6)))
	p.CFrame = CFrame.new(position) * CFrame.Angles(hasard:NextNumber(0, 6), hasard:NextNumber(0, 6), 0)
	p.Parent = dossier
	table.insert(gouttes, { Part = p, Vitesse = vitesse, Fin = os.clock() + 3 })
end

-- Un coup l'a tué là : le sang part dans le sens du coup. `force` : 0 à 1.
function Sang.gicler(position: Vector3, vers: Vector3, force: number)
	if not PreferencesController.valeurs().Sang then
		return
	end
	local sens = if vers.Magnitude > 1 then vers.Unit else Vector3.yAxis
	for _ = 1, math.round((if LEGER then 14 else 34) * force) do
		local vitesse = (sens * hasard:NextNumber(0.2, 1.3) + hasard:NextUnitVector() * 0.75 + Vector3.new(0, 0.45, 0)) * hasard:NextNumber(12, 34)
		perdre(position + hasard:NextUnitVector() * 0.5, vitesse, hasard:NextNumber(0.12, 0.38))
	end
	-- Un nuage très bref, au point touché.
	local p = piece(Enum.PartType.Block, Vector3.one * 0.2, VIF)
	p.Transparency = 1
	p.CFrame = CFrame.new(position)
	p.Parent = dossier
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Texture = `rbxassetid://{Textures.Volute}`
	e.Color = ColorSequence.new(VIF, SOMBRE)
	e.Size = NumberSequence.new(0.8 * force, 2.6 * force)
	e.Transparency = NumberSequence.new(0.25, 1)
	e.Lifetime = NumberRange.new(0.25, 0.5)
	e.Speed = NumberRange.new(4, 13)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 5
	e.LightInfluence = 1
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = p
	e:Emit(if LEGER then 5 else 10)
	task.delay(0.8, function()
		p:Destroy()
	end)
end

-- Son corps perd du sang en volant, puis une flaque grandit sous lui.
function Sang.saigner(tronc: BasePart)
	if PreferencesController.valeurs().Sang then
		table.insert(plaies, { Tronc = tronc, Depuis = os.clock(), Goutte = 0, Flaque = false })
	end
end

local function flaque(centre: Vector3, normale: Vector3)
	for i = 1, if LEGER then 3 else 6 do
		local loin = if i == 1 then Vector3.zero else hasard:NextUnitVector() * Vector3.new(1, 0, 1) * hasard:NextNumber(0.6, 1.7)
		tacher(centre + loin, normale, if i == 1 then 3.6 else hasard:NextNumber(1.2, 2.6), hasard:NextNumber(2, 3.4))
	end
end

local function avancer(dt: number)
	local maintenant = os.clock()
	for i = #gouttes, 1, -1 do
		local g = gouttes[i]
		local pas = g.Vitesse * dt
		local touche = workspace:Raycast(g.Part.Position, pas, rayon)
		if touche or maintenant > g.Fin then
			if touche then
				tacher(touche.Position + touche.Normal * 0.01, touche.Normal, g.Part.Size.X * hasard:NextNumber(2.2, 4.2), 0.12)
			end
			g.Part:Destroy()
			table.remove(gouttes, i)
		else
			g.Part.CFrame += pas
			g.Vitesse -= Vector3.new(0, CHUTE * dt, 0)
		end
	end
	for i = #plaies, 1, -1 do
		local x = plaies[i]
		local depuis = maintenant - x.Depuis
		local vitesse = if x.Tronc.Parent then x.Tronc.AssemblyLinearVelocity else Vector3.zero
		if not x.Tronc.Parent or depuis > 6 or x.Flaque then
			table.remove(plaies, i)
		elseif depuis < 2 and vitesse.Magnitude > 6 then
			if maintenant - x.Goutte > (if LEGER then 0.09 else 0.04) then
				x.Goutte = maintenant
				perdre(x.Tronc.Position + hasard:NextUnitVector() * 0.6, vitesse * 0.35 + hasard:NextUnitVector() * 5, hasard:NextNumber(0.12, 0.28))
			end
		elseif depuis > 0.5 and vitesse.Magnitude < 4 then
			local sol = workspace:Raycast(x.Tronc.Position + Vector3.new(0, 0.5, 0), Vector3.new(0, -4, 0), rayon)
			if sol then
				x.Flaque = true
				flaque(sol.Position + sol.Normal * 0.01, sol.Normal)
			end
		end
	end
	for i = #taches, 1, -1 do
		local t = taches[i]
		if maintenant > t.Fin then
			table.remove(taches, i)
			TweenService:Create(t.Part, TweenInfo.new(1.5), { Transparency = 1 }):Play()
			task.delay(1.6, function()
				t.Part:Destroy()
			end)
		end
	end
end

function Sang.demarrer()
	dossier = Instance.new("Folder")
	dossier.Name = "Sang"
	dossier.Parent = workspace
	rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	game:GetService("RunService").Heartbeat:Connect(avancer)
end

return Sang
