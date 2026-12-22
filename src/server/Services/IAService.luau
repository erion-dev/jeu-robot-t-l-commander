--!strict
-- Robots IA : mêmes robots, mêmes règles que les joueurs. Le serveur les conduit lui-même.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Cerveau = require(Robots.Cerveau)
local Combat = require(Robots.Combat)
local Conduite = require(Robots.Conduite)
local CombatService = require(script.Parent.CombatService)
local RobotService = require(script.Parent.RobotService)

local IAService = {}

local CADENCE = 8 -- secondes entre deux tirs
local CADENCE_COUP = 1.4
local CADENCE_PRISE = 9
local GARDE = 0.3 -- chance de bloquer après un coup reçu
local ERREUR = 0.14 -- radians, écart maximum de visée
local ROTATION = 1.7 -- radians par seconde
local PORTEE = 80
local ENVOI = 0.1

type Pilote = {
	Modele: Model,
	Racine: BasePart,
	Conduite: Conduite.Conduite,
	Cerveau: Cerveau.Cerveau,
	Lacet: number,
	Site: number,
	Tir: number,
	Coup: number,
	Prise: number,
	Tend: number, -- pince tendue jusqu'à ce moment
	Garde: number, -- bloque jusqu'à ce moment
	Choc: number,
	Envoi: number,
}

local pilotes: { [number]: Pilote } = {}
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include
local hasard = Random.new()
local numero = 0

local function alea(): number
	return hasard:NextNumber()
end

local function creer(i: number)
	local depart = RobotService.depart()
	local modele, racine = RobotService.fabriquer(`IA_{i}`, `Robot IA {i}`, 0, depart)
	CombatService.inscrire(modele, nil, function()
		pilotes[i] = nil
		modele:Destroy()
		creer(i)
	end, function(poussee)
		local p = pilotes[i]
		if p then
			Conduite.pousser(p.Conduite, poussee)
		end
	end)
	RobotService.placer(modele)
	racine:SetNetworkOwner(nil)
	local conduite = Conduite.nouvelle(racine)
	pilotes[i] = {
		Modele = modele,
		Racine = racine,
		Conduite = conduite,
		Cerveau = Cerveau.nouveau(os.clock(), alea),
		Lacet = conduite.Lacet,
		Site = 0,
		Tir = os.clock() + Combat.Protection + 2,
		Coup = 0,
		Prise = os.clock() + 5,
		Tend = 0,
		Garde = 0,
		Choc = 0,
		Envoi = 0,
	}
end

local function cible(p: Pilote): BasePart?
	local choix, record = nil, math.huge
	local dossier = workspace:FindFirstChild("Robots")
	for _, modele in if dossier then dossier:GetChildren() else {} do
		local r = (modele :: Model).PrimaryPart
		-- Les robots IA ne se battent pas entre eux.
		if r and (modele:GetAttribute("Pilote") or 0) ~= 0 and CombatService.vivant(modele :: Model) then
			local d = (r.Position - p.Racine.Position).Magnitude
			if d < record then
				choix, record = r, d
			end
		end
	end
	return choix
end

local function penser(p: Pilote, dt: number)
	local maintenant = os.clock()
	local but = cible(p)
	local moi = p.Racine.Position
	local voulu = Cerveau.decider(p.Cerveau, moi, but and but.Position, maintenant, alea)
	Conduite.avancer(p.Conduite, p.Racine, voulu, dt, rayon)
	if not but then
		return
	end

	-- La tourelle suit la cible à vitesse limitée.
	local bouche = Combat.tourelle(moi)
	local vers = but.Position + Vector3.new(0, 1, 0) - bouche
	local plat = math.max(Vector3.new(vers.X, 0, vers.Z).Magnitude, 0.1)
	local reste = (math.atan2(-vers.X, -vers.Z) - p.Lacet + math.pi) % (2 * math.pi) - math.pi
	p.Lacet += math.clamp(reste, -ROTATION * dt, ROTATION * dt)
	p.Site += math.clamp(math.atan2(vers.Y, plat) - p.Site, -ROTATION * dt, ROTATION * dt)
	if maintenant >= p.Envoi then
		p.Envoi = maintenant + ENVOI
		p.Modele:SetAttribute("ViseeLacet", p.Lacet % (2 * math.pi))
		p.Modele:SetAttribute("ViseeSite", p.Site)
	end

	-- Frappé : il se met parfois en garde un instant.
	local choc = CombatService.dernierChoc(p.Modele)
	if choc ~= p.Choc then
		p.Choc = choc
		if maintenant >= p.Garde and alea() < GARDE then
			p.Garde = maintenant + 0.8 + alea() * 0.6
			p.Coup = math.max(p.Coup, p.Garde)
		end
	end
	CombatService.bloquer(p.Modele, maintenant < p.Garde)

	local distance = (but.Position - moi).Magnitude
	-- Pince tendue un moment ; il la garde fermée tant qu'il tient, puis montre un peu sa prise.
	local tient, pleine = CombatService.occupe(p.Modele)
	if tient then
		p.Tend = maintenant + 1
	elseif pleine then
		p.Tend = math.min(p.Tend, maintenant + 1)
	end
	CombatService.tendre(p.Modele, maintenant < p.Tend)
	if maintenant < p.Tend then
		p.Coup = math.max(p.Coup, p.Tend + 0.3)
	elseif distance < 15 and maintenant >= p.Prise and maintenant >= p.Garde then
		p.Prise = maintenant + CADENCE_PRISE * (0.8 + 0.5 * alea())
		p.Tend = maintenant + 1.4
	elseif distance < Combat.PorteeCoup - 1 and maintenant >= p.Coup then
		p.Coup = maintenant + CADENCE_COUP * (0.7 + 0.6 * alea())
		local tirage = alea()
		local zone = if tirage < 0.35 then "Tete" elseif tirage < 0.6 then "Corps" else "Patte"
		CombatService.frapper(p.Modele, math.atan2(-vers.X, -vers.Z), Combat.site(zone, distance))
	end
	if maintenant >= p.Tir and math.abs(reste) < 0.15 and vers.Magnitude < PORTEE then
		if workspace:Raycast(bouche, vers, rayon) == nil then
			p.Tir = maintenant + CADENCE * (0.8 + 0.4 * alea())
			numero += 1
			local d = Combat.direction(p.Lacet + (alea() * 2 - 1) * ERREUR, p.Site + (alea() * 2 - 1) * ERREUR * 0.4)
			CombatService.tirer(p.Modele, bouche + d * Combat.LongueurBouche, d, numero)
		else
			p.Tir = maintenant + 0.3
		end
	end
end

function IAService.demarrer(nombre: number)
	rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	for i = 1, nombre do
		creer(i)
	end
	RunService.Heartbeat:Connect(function(dt)
		for i, p in pilotes do
			if not p.Racine:IsDescendantOf(workspace) then
				creer(i) -- tombé dans le vide
			elseif CombatService.vivant(p.Modele) then
				penser(p, dt)
			end
		end
	end)
end

return IAService
