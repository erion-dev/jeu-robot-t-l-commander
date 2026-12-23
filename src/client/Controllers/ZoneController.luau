--!strict
-- La zone à l'écran : le mur de lumière du battle royale, qui se referme, et le petit cercle à tenir du roi de la zone. Chaque écran
-- dessine le sien d'après l'heure du serveur ; les dégâts et les points sont l'affaire du serveur.

local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local ZoneController = {}

type Pan = { Trait: Part, Voiles: { Part }, Sol: number }
type Mur = { Dossier: Folder, Pans: { Pan }, Centre: Vector3, Rayon: number, Haut: number, Couleur: Color3, Quand: number }

local LEGER = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
local CADENCE = 1 / 20 -- secondes entre deux dessins quand la zone bouge
local CACHE = CFrame.new(0, -200, 0)
-- Trois voiles l'un devant l'autre, de plus en plus bas : la lumière est forte au sol et s'éteint vers le haut. Part de la hauteur, transparence.
local VOILES = { { 1, 0.93 }, { 0.5, 0.9 }, { 0.18, 0.84 } }

local murs: { [string]: Mur } = {}
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include

local function piece(dans: Instance, transparence: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	p.Transparency = transparence
	p.Size = Vector3.one
	p.CFrame = CACHE
	p.Parent = dans
	return p
end

-- `nombre` de pans en cercle : un trait vif au sol et ses voiles.
local function batir(nombre: number, haut: number): Mur
	local dossier = Instance.new("Folder")
	dossier.Name = "Zone"
	local pans = {}
	for i = 1, nombre do
		local voiles = {}
		for k, x in VOILES do
			voiles[k] = piece(dossier, x[2])
		end
		pans[i] = { Trait = piece(dossier, 0.1), Voiles = voiles, Sol = 0 }
	end
	return { Dossier = dossier, Pans = pans, Centre = Vector3.zero, Rayon = -1, Haut = haut, Couleur = Color3.new(), Quand = 0 }
end

-- Montre cette zone ; `cle` : une par sorte. `base` : hauteur du sol au centre de la carte.
function ZoneController.montrer(cle: string, centre: Vector3, r: number, couleur: Color3, base: number)
	local petite = cle ~= "Royale"
	local mur = murs[cle]
	if not mur then
		mur = batir(if petite then 20 elseif LEGER or GuiService:IsTenFootInterface() then 32 else 48, if petite then 2.2 else 15)
		murs[cle] = mur
		rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	end
	mur.Dossier.Parent = workspace
	if mur.Couleur ~= couleur then
		mur.Couleur = couleur
		for _, p in mur.Pans do
			p.Trait.Color = couleur
			for _, voile in p.Voiles do
				voile.Color = couleur
			end
		end
	end
	local maintenant = os.clock()
	if (math.abs(r - mur.Rayon) < 0.02 and (centre - mur.Centre).Magnitude < 0.02) or maintenant < mur.Quand then
		return
	end
	local neuf = mur.Rayon < 0 or math.abs(r - mur.Rayon) > 3
	mur.Centre, mur.Rayon, mur.Quand = centre, r, maintenant + CADENCE
	local n = #mur.Pans
	local large = 2 * r * math.tan(math.pi / n) + 0.05
	local tour = math.floor(maintenant / CADENCE)
	local parts: { BasePart }, places: { CFrame } = {}, {}
	for i, p in mur.Pans do
		local a = i / n * 2 * math.pi
		local vers = Vector3.new(math.sin(a), 0, math.cos(a))
		local ici = Vector3.new(centre.X, 0, centre.Z) + vers * r
		-- Le sol change peu d'une fois à l'autre : un pan sur quatre à la fois.
		if neuf or (i + tour) % 4 == 0 then
			local touche = workspace:Raycast(Vector3.new(ici.X, base + 14, ici.Z), Vector3.new(0, -30, 0), rayon)
			p.Sol = if touche then touche.Position.Y else base
		end
		local pied = CFrame.lookAlong(Vector3.new(ici.X, p.Sol, ici.Z), vers)
		p.Trait.Size = Vector3.new(large, if petite then 0.18 else 0.3, if petite then 0.18 else 0.3)
		table.insert(parts, p.Trait)
		table.insert(places, pied * CFrame.new(0, 0.15, 0))
		for k, voile in p.Voiles do
			local h = mur.Haut * VOILES[k][1]
			voile.Size = Vector3.new(large, h, 0.05)
			table.insert(parts, voile)
			table.insert(places, pied * CFrame.new(0, h / 2, 0.06 * (k - 1)))
		end
	end
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
end

function ZoneController.cacher(cle: string)
	local mur = murs[cle]
	if mur and mur.Dossier.Parent then
		mur.Dossier.Parent = nil
		mur.Rayon = -1
	end
end

return ZoneController
