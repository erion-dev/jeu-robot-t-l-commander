--!strict
-- Ce que chaque carte a de particulier, sur cet écran (règles : Shared/Cartes/Pieges, dégâts : PiegeService) : robots qui brûlent dans la
-- lave, barils qui sautent, tremplins, passages, courant coupé et phares des robots, train qui passe, presses, foudre. Le courant, le
-- train et les presses suivent l'heure du serveur : tous les écrans voient la même chose au même moment.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Pieges = require(ReplicatedStorage.Shared.Cartes.Pieges)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local Appareil = require(script.Parent.Appareil)
local CielCarte = require(script.Parent.CielCarte)
local DecorController = require(script.Parent.DecorController)
local EffetsCarte = require(script.Parent.EffetsCarte)
local PilotageController = require(script.Parent.PilotageController)
local SonController = require(script.Parent.SonController)
local TrainController = require(script.Parent.TrainController)

local PiegesController = {}

local LEGER = Appareil.leger()
Appareil.suivre(function(x: boolean)
	LEGER = x
end)
local PAS = 0.1 -- secondes entre deux regards sur les robots
local BOND = 1.6 -- monté d'autant entre deux regards, sur un tremplin : il vient de le lancer
local SAUT = 40 -- déplacé d'autant : il a pris un passage
local PHARES = 8 -- 3 si l'appareil peine
local CHAUD = Color3.fromRGB(255, 236, 196)

local joueur = Players.LocalPlayer
local brulures: { [Model]: EffetsCarte.Brulure } = {}
local avant: { [Model]: Vector3 } = {}
local phares: { [Model]: BasePart } = {}
local prochain = 0
local noir = 0
local dedans: string? = nil -- carte où l'on est
local presses: { [number]: string } = {} -- ce que faisait chaque presse à la dernière image
local ENTEND = 300 -- plus loin, on ne dessine pas le choc d'une presse

local function robots(): { Model }
	local dossier = workspace:FindFirstChild("Robots")
	return if dossier then dossier:GetChildren() :: any else {}
end

local function mien(modele: Instance): boolean
	return modele:GetAttribute("Pilote") == joueur.UserId
end

-- Un phare devant le robot, qui regarde où il regarde. Une lampe par robot, seulement dans le noir.
local function phare(): BasePart
	local p = Instance.new("Part")
	p.Name = "Phare"
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	local spot = Instance.new("SpotLight")
	spot.Face = Enum.NormalId.Front
	spot.Angle, spot.Range, spot.Color, spot.Shadows = 62, 60, CHAUD, not LEGER
	spot.Parent = p
	local halo = Instance.new("PointLight")
	halo.Range, halo.Color, halo.Brightness = 14, CHAUD, 0.7
	halo.Parent = p
	p.Parent = workspace:FindFirstChild("Decor")
	return p
end

local function eteindre(modele: Model)
	local p = phares[modele]
	if p then
		phares[modele] = nil
		p:Destroy()
	end
end

local function eclairer()
	local camera = workspace.CurrentCamera
	if noir < 0.5 or not camera then
		for modele in phares do
			eteindre(modele)
		end
		return
	end
	-- Les plus proches d'abord, le nôtre toujours.
	local liste: { { Modele: Model, Racine: BasePart, Loin: number } } = {}
	for _, modele in robots() do
		local racine = modele.PrimaryPart
		if racine and not modele:GetAttribute("Detruit") and modele:GetAttribute("Carte") == dedans then
			table.insert(liste, { Modele = modele, Racine = racine, Loin = if mien(modele) then 0 else (racine.Position - camera.CFrame.Position).Magnitude })
		end
	end
	table.sort(liste, function(a: any, b: any)
		return a.Loin < b.Loin
	end)
	local garde = {}
	for i, x in liste do
		if i > (if LEGER then 3 else PHARES) then
			break
		end
		garde[x.Modele] = true
		local p = phares[x.Modele]
		if not p then
			p = phare()
			phares[x.Modele] = p
		end
		local k = Taille.de(x.Modele)
		local spot = p:FindFirstChildOfClass("SpotLight") :: SpotLight
		spot.Brightness = 5 * noir
		-- Le nôtre éclaire où l'on regarde ; celui des autres, droit devant eux.
		local cadre = x.Racine.CFrame * CFrame.new(0, 2.4 * k, -2.6 * k)
		p.CFrame = if mien(x.Modele) then CFrame.new(cadre.Position) * camera.CFrame.Rotation else cadre * CFrame.Angles(-0.12, 0, 0)
	end
	for modele in phares do
		if not garde[modele] then
			eteindre(modele)
		end
	end
end

local function pieds(c: Plan.Carte, modele: Model, racine: BasePart): Vector3
	return racine.Position - c.Centre - Vector3.new(0, Arachnide.Racine.Hauteur * Taille.de(modele), 0)
end

-- Qui vient de décoller d'un tremplin, qui est ressorti d'un passage, qui brûle ?
local function regarder(c: Plan.Carte)
	local vus = {}
	for _, modele in robots() do
		local racine = modele.PrimaryPart
		if not racine or modele:GetAttribute("Carte") ~= c.Nom then
			continue
		end
		vus[modele] = true
		local p = pieds(c, modele, racine)
		local hier = avant[modele]
		avant[modele] = p
		if hier and p.Y - hier.Y > BOND and p.Y < 14 then
			local i = Pieges.tremplin(c, Vector3.new(hier.X, 0, hier.Z)) or Pieges.tremplin(c, Vector3.new(p.X, 0, p.Z))
			if i then
				EffetsCarte.tremplin(c.Tremplins[i] + c.Centre, Plan.Orange)
			end
		end
		if hier and #c.Passages > 0 and (p - hier).Magnitude > SAUT and Pieges.relie(c, hier, p) then
			for _, passage in c.Passages do
				local place = passage.Cadre.Position
				if (place - hier).Magnitude < 26 or (place - p).Magnitude < 26 then
					EffetsCarte.passage(passage.Cadre + c.Centre, Color3.fromRGB(255, 244, 190))
				end
			end
		end
		local brule = modele:GetAttribute("Brule") == true and not modele:GetAttribute("Detruit")
		if brule and not brulures[modele] then
			brulures[modele] = EffetsCarte.brulure()
		elseif not brule and brulures[modele] then
			EffetsCarte.eteindre(brulures[modele])
			brulures[modele] = nil
		end
	end
	for modele in avant do
		if not vus[modele] then
			avant[modele] = nil
			if brulures[modele] then
				EffetsCarte.eteindre(brulures[modele])
				brulures[modele] = nil
			end
		end
	end
end

-- Les presses : on entend chacune se verrouiller, puis tomber.
local function presser(c: Plan.Carte, t: number)
	local camera = workspace.CurrentCamera
	for i, x in c.Presses do
		local haut, attente = Pieges.presse(x, t)
		local etat = if attente then "Arme" elseif haut == 0 then "Pose" else "Libre"
		local avantCa = presses[i]
		if etat ~= avantCa then
			presses[i] = etat
			local cadre = x.Cadre + c.Centre
			if avantCa and camera and (cadre.Position - camera.CFrame.Position).Magnitude < ENTEND then
				if etat == "Arme" then
					EffetsCarte.armer(cadre)
				elseif etat == "Pose" then
					EffetsCarte.presse(cadre, Pieges.Presse.Large, Pieges.Presse.Long)
				end
			end
		end
	end
end

local function avancer()
	local c = DecorController.carte()
	if c.Nom ~= dedans then
		dedans = c.Nom
		noir = 0
		for modele in brulures do
			EffetsCarte.eteindre(brulures[modele])
			brulures[modele] = nil
		end
		table.clear(avant)
		table.clear(presses)
	end
	local maintenant = os.clock()
	if maintenant >= prochain then
		prochain = maintenant + PAS
		regarder(c)
	end
	for modele, b in brulures do
		local racine = modele.PrimaryPart
		if racine then
			b.Support.CFrame = CFrame.new(racine.Position - Vector3.new(0, Arachnide.Racine.Hauteur * 0.8, 0))
		end
	end
	local t = workspace:GetServerTimeNow()
	if c.Panne then
		local force = Pieges.noir(c, t)
		if force ~= noir then
			if noir == 0 or (force == 0 and noir > 0) then
				local dossier = DecorController.dossier() :: Instance
				if noir == 0 then
					SonController.jouer("Panne", dossier)
				else
					SonController.jouer("Courant", dossier)
				end
			end
			noir = force
			DecorController.assombrir(noir)
		end
	end
	eclairer()
	presser(c, t)
	TrainController.avancer(c, t)
end

-- Un choc de la carte : notre robot est poussé par notre écran, comme pour les coups.
local function pousser(touches: { any })
	for _, x in touches do
		if x.Modele and mien(x.Modele) then
			PilotageController.pousser(x.Poussee, if x.Poussee.Magnitude > 1 then x.Haut else nil)
		end
	end
end

function PiegesController.demarrer()
	local arene = workspace:WaitForChild("Arene")
	for nom, c in Liste.Cartes do
		if #c.Barils > 0 then
			task.spawn(function()
				local source = arene:WaitForChild(nom)
				local function lire()
					for i, debout in Pieges.lireBarils(c, source:GetAttribute("Barils") :: string?) do
						Pieges.marquer(c, i, debout)
					end
				end
				source:GetAttributeChangedSignal("Barils"):Connect(lire)
				lire()
			end)
		end
	end
	local evenement = ReplicatedStorage:WaitForChild("PiegeVu") :: RemoteEvent
	evenement.OnClientEvent:Connect(function(genre: string, nom: string, x: any, y: any)
		local c = Liste.Cartes[nom]
		if not c or DecorController.carte().Nom ~= nom then
			return
		elseif genre == "Meche" then
			EffetsCarte.meche(c.Barils[x] + c.Centre)
		elseif genre == "Baril" then
			EffetsCarte.baril(c.Barils[x] + c.Centre, Pieges.Baril.Rayon)
			pousser(y or {})
		elseif genre == "Train" then
			for _, t in x do
				local racine = if t.Modele then (t.Modele :: Model).PrimaryPart else nil
				if racine then
					EffetsCarte.train(racine.Position)
				end
			end
			pousser(x)
		elseif genre == "Presse" or genre == "Frappe" then
			pousser(x)
		elseif genre == "Foudre" then
			local delai = math.max(y - workspace:GetServerTimeNow(), 0.05)
			for _, place in x do
				EffetsCarte.viser(place + c.Centre, Pieges.Foudre.Rayon, delai)
			end
			task.delay(delai, function()
				if DecorController.carte().Nom == nom then
					CielCarte.eclairer(0.8)
					for _, place in x do
						EffetsCarte.foudre(place + c.Centre, Pieges.Foudre.Rayon)
					end
				end
			end)
		end
	end)
	RunService.RenderStepped:Connect(avancer)
end

return PiegesController
