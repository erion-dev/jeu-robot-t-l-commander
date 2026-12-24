--!strict
-- Ombres douces au sol : une large sous le corps de chaque robot, une petite sous chaque pied. Elles s'ajoutent aux vraies ombres
-- du soleil et restent là quand Roblox les coupe (téléphone, graphismes bas) : le robot a toujours l'air posé. En équipe, un anneau de
-- couleur sous le robot dit de quel côté il est.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Textures = require(ReplicatedStorage.Shared.Assets).Effets

local OmbreController = {}

type Tache = { Part: Part, Image: Decal, Taille: number, Haut: number, Force: number, Ici: Vector3, Sol: Vector3?, Normale: Vector3 }
export type Ombres = { Corps: Tache, Pieds: { Tache }, Anneau: Tache, Vu: boolean }

local CACHE = CFrame.new(0, -100, 0)
local arene = RaycastParams.new()
arene.FilterType = Enum.RaycastFilterType.Include

-- `haut` : hauteur où l'ombre a disparu. `force` : noirceur au contact du sol.
local function tache(parent: Instance, taille: number, haut: number, force: number): Tache
	local p = Instance.new("Part")
	p.Name = "Ombre"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(taille, 0.05, taille)
	p.CFrame = CACHE
	local image = Instance.new("Decal")
	image.Face = Enum.NormalId.Top
	image.Texture = `rbxassetid://{Textures.Halo}`
	image.Color3 = Color3.new(0, 0, 0)
	image.Transparency = 1
	image.Parent = p
	p.Parent = parent
	return { Part = p, Image = image, Taille = taille, Haut = haut, Force = force, Ici = Vector3.new(0, 1e6, 0), Sol = nil, Normale = Vector3.new(0, 1, 0) }
end

-- `taille` : celle du robot (Robots/Taille).
function OmbreController.creer(parent: Instance, pieds: number, taille: number?): Ombres
	local k = taille or 1
	arene.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	local liste = {}
	for _ = 1, pieds do
		table.insert(liste, tache(parent, 3 * k, 2.6 * k, 0.75))
	end
	local anneau = tache(parent, 12 * k, 18 * k, 0.95)
	anneau.Image.Texture = `rbxassetid://{Textures.Anneau}`
	return { Corps = tache(parent, 13 * k, 16 * k, 0.7), Pieds = liste, Anneau = anneau, Vu = false }
end

-- Sous ce point ; nil : rien à montrer.
local function poser(t: Tache, point: Vector3?, parts: { BasePart }, places: { CFrame })
	local force = 0
	if point then
		-- Le sol est cherché seulement quand le point a bougé.
		if ((point - t.Ici) * Vector3.new(1, 0, 1)).Magnitude > 0.12 or math.abs(point.Y - t.Ici.Y) > 1 then
			t.Ici = point
			local touche = workspace:Raycast(point + Vector3.new(0, 1, 0), Vector3.new(0, -t.Haut - 1, 0), arene)
			t.Sol, t.Normale = if touche then touche.Position else nil, if touche then touche.Normal else Vector3.new(0, 1, 0)
		end
		local sol = t.Sol
		if sol then
			local loin = math.clamp((point.Y - sol.Y) / t.Haut, 0, 1)
			force = t.Force * (1 - loin) ^ 2
			if force > 0.02 then
				local n = t.Normale
				local droite = (if math.abs(n.X) > 0.9 then Vector3.new(0, 1, 0) else Vector3.new(1, 0, 0)):Cross(n).Unit
				table.insert(parts, t.Part)
				table.insert(places, CFrame.fromMatrix(Vector3.new(point.X, sol.Y, point.Z) + n * 0.05, droite, n))
			end
		end
	end
	if math.abs(1 - force - t.Image.Transparency) > 0.015 then
		t.Image.Transparency = if force > 0.02 then 1 - force else 1
	end
end

-- `corps` : dessous du corps. `pieds` : bas de chaque pince, absent si la patte manque. `couleur` : celle de son équipe, s'il en a une.
-- Ajoute ce qu'il faut déplacer.
function OmbreController.suivre(o: Ombres, corps: Vector3, pieds: { [number]: Vector3 }, parts: { BasePart }, places: { CFrame }, couleur: Color3?)
	poser(o.Corps, corps, parts, places)
	if couleur or o.Vu then
		o.Vu = couleur ~= nil
		if couleur and o.Anneau.Image.Color3 ~= couleur then
			o.Anneau.Image.Color3 = couleur
		end
		poser(o.Anneau, if couleur then corps else nil, parts, places)
	end
	for i, t in o.Pieds do
		poser(t, pieds[i], parts, places)
	end
end

return OmbreController
