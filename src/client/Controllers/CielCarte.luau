--!strict
-- Ce qu'il y a au-delà d'une carte (`Plan.Ciel`, `Mer`, `Terre`) : le ciel noir de la Lune, ses étoiles et la Terre ; les nuages bas de
-- l'orage, qui s'éclairent de l'intérieur ; la mer autour de la plateforme. Rien de tout ça n'existe ailleurs : le ciel ordinaire revient seul.

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Assets = require(game:GetService("ReplicatedStorage").Shared.Assets)
local Plan = require(game:GetService("ReplicatedStorage").Shared.Cartes.Plan)
local Appareil = require(script.Parent.Appareil)
local EffetsCarte = require(script.Parent.EffetsCarte)
local SonController = require(script.Parent.SonController)

local CielCarte = {}

local LEGER = Appareil.leger()
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local LOIN = 3000 -- distance de la Terre : elle ne bouge presque pas quand on se déplace
local NUAGES = Color3.fromRGB(58, 64, 78)
local LUEUR = Color3.fromRGB(176, 196, 255)
local CARREAU = 400 -- la mer se remplit par carreaux de ce côté
local FOND = 8 -- profondeur dessinée : on n'en voit que la surface

local carte: Plan.Carte? = nil
local etoiles: Sky? = nil
local terre: BasePart? = nil
local nuages: Clouds? = nil
local remplies: { [string]: boolean } = {}
local flash = 0 -- 0 à 1 : le ciel s'éclaire
local prochain = 0
local base = Color3.new()

local function etoiler(c: Plan.Carte)
	local ciel = etoiles or Instance.new("Sky")
	if not etoiles then
		local un, deux, trois = `rbxassetid://{Assets.Effets.Etoiles1}`, `rbxassetid://{Assets.Effets.Etoiles2}`, `rbxassetid://{Assets.Effets.Etoiles3}`
		ciel.Name = "Etoiles"
		ciel.SkyboxFt, ciel.SkyboxBk, ciel.SkyboxLf, ciel.SkyboxRt, ciel.SkyboxUp, ciel.SkyboxDn = un, deux, trois, un, deux, trois
		ciel.CelestialBodiesShown = false
		ciel.StarCount = 0
		etoiles = ciel
	end
	ciel.Parent = Lighting
	local x = c.Terre
	if x and not terre then
		-- Un panneau toujours face à nous, loin derrière les montagnes : elles passent devant.
		local p = Instance.new("Part")
		p.Name = "Terre"
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.one
		p.CFrame = CFrame.new(c.Centre + x.Vers.Unit * LOIN)
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(LOIN * x.Taille, LOIN * x.Taille)
		gui.LightInfluence = 0
		gui.Brightness = 1.15
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.Image = `rbxassetid://{Assets.Effets.Terre}`
		image.Parent = gui
		gui.Parent = p
		terre = p
	end
	if terre then
		terre.Parent = workspace
	end
end

-- La mer n'est dessinée que sur cet écran : personne n'y nage.
local function remplir(c: Plan.Carte)
	local x = c.Mer
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not x or not terrain then
		return
	end
	terrain.WaterColor = Color3.fromRGB(16, 34, 46)
	terrain.WaterReflectance = 0.5
	terrain.WaterTransparency = 0
	terrain.WaterWaveSize = if LEGER then 0.5 else 1
	terrain.WaterWaveSpeed = 26
	if remplies[c.Nom] then
		return
	end
	remplies[c.Nom] = true
	local n = math.ceil((if LEGER then x.Cote * 0.7 else x.Cote) / CARREAU)
	task.spawn(function()
		-- Du centre vers le large : ce qu'on voit de près est là tout de suite.
		for tour = 0, n - 1 do
			for i = -tour - 1, tour do
				for k = -tour - 1, tour do
					if math.max(if i < 0 then -i - 1 else i, if k < 0 then -k - 1 else k) == tour then
						terrain:FillBlock(CFrame.new(c.Centre + Vector3.new((i + 0.5) * CARREAU, x.Y - FOND / 2, (k + 0.5) * CARREAU)), Vector3.new(CARREAU, FOND, CARREAU), Enum.Material.Water)
					end
				end
			end
			task.wait()
		end
	end)
end

local function couvrir()
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if not terrain then
		return
	end
	local n = nuages or Instance.new("Clouds")
	nuages = n
	n.Cover, n.Density, n.Color = 0.86, 0.95, NUAGES
	n.Enabled = true
	n.Parent = terrain
end

function CielCarte.mettre(c: Plan.Carte)
	base = c.Ambiance.Dehors
	flash = 0
	if carte == c then
		return
	end
	carte = c
	if etoiles and c.Ciel ~= "Etoiles" then
		etoiles.Parent = nil
	end
	if terre and not c.Terre then
		terre.Parent = nil
	end
	if nuages and c.Ciel ~= "Orage" then
		nuages.Parent = nil
	end
	if c.Ciel == "Etoiles" then
		etoiler(c)
	elseif c.Ciel == "Orage" then
		couvrir()
		prochain = os.clock() + 2
	end
	remplir(c)
end

-- Un éclair, quelque part : tout le ciel le renvoie. Une seule lueur à la fois, douce : jamais de clignotement.
function CielCarte.eclairer(force: number)
	if carte and carte.Ciel == "Orage" then
		flash = math.max(flash, force)
	end
end

function CielCarte.demarrer()
	RunService.RenderStepped:Connect(function(dt: number)
		if not carte or carte.Ciel ~= "Orage" then
			return
		end
		if os.clock() > prochain then
			prochain = os.clock() + math.random(35, 100) / 10
			local force, loin = math.random(35, 70) / 100, math.random(8, 26) / 10
			CielCarte.eclairer(force)
			EffetsCarte.lointain(carte.Centre, force)
			task.delay(loin, function() -- le son arrive après
				if carte and carte.Ciel == "Orage" then
					SonController.jouer("Tonnerre", SoundService, 1, 0.5 + force)
				end
			end)
		end
		if flash > 0 then
			flash = math.max(0, flash - dt * 1.6)
			local k = flash * flash
			Lighting.OutdoorAmbient = base:Lerp(LUEUR, k * 0.6)
			if nuages then
				nuages.Color = NUAGES:Lerp(LUEUR, k)
			end
		end
	end)
end

return CielCarte
