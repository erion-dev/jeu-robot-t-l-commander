--!strict
-- Robot IA : même robot, mêmes règles que les joueurs. Le serveur le conduit lui-même. Il ne vient que si un
-- joueur l'invoque (événement Invoquer, niveau 1 à 4, 0 pour le retirer) et ne revient pas tout seul.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Cerveau = require(Robots.Cerveau)
local Armes = require(Robots.Armes)
local Combat = require(Robots.Combat)
local Conduite = require(Robots.Conduite)
local Difficultes = require(Robots.Difficultes)
local Membre = require(Robots.Membre)
local Turbo = require(Robots.Turbo)
local CombatService = require(script.Parent.CombatService)
local RobotService = require(script.Parent.RobotService)

local IAService = {}

local DELAI = 1 -- secondes entre deux demandes d'un joueur
local PORTEE = 80
local ENVOI = 0.1

type Pilote = {
	Niveau: Difficultes.Niveau,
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
	Dash: number,
	Saut: number,
	Jet: number, -- lance ce qu'il porte à partir de ce moment
	Remet: number, -- ou se remet la patte qu'il porte
	Porte: boolean,
	Dessus: boolean, -- sa cible vole au-dessus de lui
	Vise: Vector2, -- écart de visée du rayon continu
}

local pilote: Pilote?
local evenement: RemoteEvent
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include
local hasard = Random.new()
local numero = 0

local function alea(): number
	return hasard:NextNumber()
end

local function retirer()
	local p = pilote
	pilote = nil
	evenement:SetAttribute("Niveau", 0)
	if p then
		p.Modele:Destroy()
	end
end

local function creer(numeroNiveau: number)
	retirer()
	local niveau = Difficultes[numeroNiveau]
	local depart = RobotService.depart()
	local modele, racine = RobotService.fabriquer("IA_1", `Robot IA ({niveau.Nom})`, 0, depart)
	CombatService.inscrire(modele, nil, function()
		-- Détruit : la place est libre, au joueur d'en invoquer un autre.
		if pilote and pilote.Modele == modele then
			retirer()
		end
	end, function(poussee, haut)
		local p = pilote
		if p and p.Modele == modele then
			Conduite.pousser(p.Conduite, poussee)
			if haut then
				Turbo.rebondir(p.Conduite.Turbo, haut)
			end
		end
	end, niveau.Force)
	RobotService.placer(modele)
	racine:SetNetworkOwner(nil)
	local conduite = Conduite.nouvelle(racine)
	pilote = {
		Niveau = niveau,
		Modele = modele,
		Racine = racine,
		Conduite = conduite,
		Cerveau = Cerveau.nouveau(os.clock(), alea, niveau.Pause, niveau.Charge),
		Lacet = conduite.Lacet,
		Site = 0,
		Tir = os.clock() + Combat.Protection + 2,
		Coup = 0,
		Prise = os.clock() + 5,
		Tend = 0,
		Garde = 0,
		Choc = 0,
		Envoi = 0,
		Dash = os.clock() + math.min(niveau.Dash, 1e6),
		Saut = os.clock() + math.min(niveau.Saut * 0.6, 1e6),
		Jet = 0,
		Remet = math.huge,
		Porte = false,
		Dessus = false,
		Vise = Vector2.zero,
	}
	evenement:SetAttribute("Niveau", numeroNiveau)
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
	local n = p.Niveau
	local but = cible(p)
	local moi = p.Racine.Position
	local voulu = Cerveau.decider(p.Cerveau, moi, but and but.Position, maintenant, alea)
	voulu *= n.Allure
	local vole = false
	if but then
		local ecart = (but.Position - moi) * Vector3.new(1, 0, 1)
		local loin = ecart.Magnitude
		if p.Conduite.Turbo.Air then
			-- Il vole jusqu'au-dessus de sa cible, assez haut pour l'écraser, puis coupe les turbos.
			local hauteur = moi.Y - Arachnide.Racine.Hauteur
			vole = loin > 3 or (hauteur < Combat.ChuteMin + 1.5 and p.Conduite.Turbo.VY > 0)
			voulu = if loin > 3 then ecart.Unit else Vector3.zero
		elseif maintenant >= p.Saut and loin > 8 and loin < 26 and maintenant >= p.Tend then
			if Conduite.sauter(p.Conduite, p.Racine) then
				p.Saut = maintenant + n.Saut * (0.8 + 0.4 * alea())
			end
		elseif maintenant >= p.Dash and loin > 12 and loin < 40 and voulu.Magnitude > 0.5 then
			-- Assez près, il fonce droit sur sa cible pour la percuter.
			local vers = if loin < 20 then ecart.Unit else voulu.Unit
			if Conduite.dash(p.Conduite, p.Racine, vers) then
				CombatService.elancer(p.Modele, vers)
				p.Dash = maintenant + math.max(n.Dash * (0.8 + 0.4 * alea()), Turbo.ReposDash)
			end
		end
	end
	Conduite.avancer(p.Conduite, p.Racine, voulu, dt, rayon, vole)
	if not but then
		return
	end

	-- La tourelle suit la cible à vitesse limitée.
	local bouche = Combat.tourelle(moi)
	local vers = but.Position + Vector3.new(0, 1, 0) - bouche
	local plat = math.max(Vector3.new(vers.X, 0, vers.Z).Magnitude, 0.1)
	local reste = (math.atan2(-vers.X, -vers.Z) - p.Lacet + math.pi) % (2 * math.pi) - math.pi
	p.Lacet += math.clamp(reste, -n.Rotation * dt, n.Rotation * dt)
	p.Site += math.clamp(math.atan2(vers.Y, plat) - p.Site, -n.Rotation * dt, n.Rotation * dt)
	if maintenant >= p.Envoi then
		p.Envoi = maintenant + ENVOI
		p.Modele:SetAttribute("ViseeLacet", p.Lacet % (2 * math.pi))
		p.Modele:SetAttribute("ViseeSite", p.Site)
	end

	-- Frappé : il se met parfois en garde un instant.
	local choc = CombatService.dernierChoc(p.Modele)
	if choc ~= p.Choc then
		p.Choc = choc
		if maintenant >= p.Garde and alea() < n.Garde then
			p.Garde = maintenant + 0.8 + alea() * 0.6
			p.Coup = math.max(p.Coup, p.Garde)
		end
	end
	-- Quelqu'un vole au-dessus : il regarde en l'air et lève parfois sa garde.
	local ecart = but.Position - moi
	local dessus = ecart.Y > 4 and Vector3.new(ecart.X, 0, ecart.Z).Magnitude < 8
	if dessus and not p.Dessus and alea() < n.Garde then
		p.Garde = maintenant + 1.6
		p.Coup = math.max(p.Coup, p.Garde)
	end
	p.Dessus = dessus
	CombatService.bloquer(p.Modele, maintenant < p.Garde)

	local distance = (but.Position - moi).Magnitude
	-- Pince tendue un moment ; il la garde fermée tant qu'il tient, puis montre un peu sa prise.
	local tient, porte = CombatService.occupe(p.Modele)
	if porte and not p.Porte then
		p.Jet = maintenant + 3 + 4 * alea()
		p.Remet = if alea() < 0.3 + n.Garde * 0.7 then maintenant + 0.7 + alea() else math.huge
	end
	p.Porte = porte
	if porte and maintenant >= p.Remet then
		p.Remet = math.huge
		CombatService.remettre(p.Modele) -- sans effet s'il a toutes ses pattes ou porte autre chose
	end
	if tient then
		p.Tend = maintenant + 1
		-- Il arrache parfois d'un coup, en s'élançant en arrière.
		local recul = (moi - but.Position) * Vector3.new(1, 0, 1)
		if maintenant >= p.Dash and alea() < 2 * dt and recul.Magnitude > 1 and Conduite.dash(p.Conduite, p.Racine, recul.Unit) then
			p.Dash = maintenant + math.max(n.Dash * (0.8 + 0.4 * alea()), Turbo.ReposDash)
			CombatService.elancer(p.Modele, recul.Unit)
		end
	elseif porte then
		p.Tend = 0
	end
	CombatService.tendre(p.Modele, maintenant < p.Tend)
	if maintenant < p.Tend then
		p.Coup = math.max(p.Coup, p.Tend + 0.3)
	elseif porte and distance > 13 and distance < 45 and maintenant >= p.Jet and maintenant >= p.Garde then
		local ecart2 = Vector3.new(alea() - 0.5, alea() - 0.5, alea() - 0.5) * n.Erreur * distance
		CombatService.jeter(p.Modele, Membre.viser(moi + Vector3.new(0, 3.2, 0), but.Position + Vector3.new(0, 1, 0) + ecart2))
	elseif not porte and distance < 15 and maintenant >= p.Prise and maintenant >= p.Garde then
		p.Prise = maintenant + n.Prise * (0.8 + 0.5 * alea())
		p.Tend = maintenant + 1.4
	elseif distance < (if porte then Armes.Liste.Patte.Portee else Combat.PorteeCoup) - 1 and maintenant >= p.Coup then
		p.Coup = maintenant + math.max(n.Coup * (0.7 + 0.6 * alea()), Combat.RechargeCoup)
		local tirage = alea()
		local zone = if tirage < n.ViseTete then "Tete" elseif tirage < n.ViseTete + 0.25 then "Corps" else "Patte"
		CombatService.frapper(p.Modele, math.atan2(-vers.X, -vers.Z), Combat.site(zone, distance))
	end
	if maintenant >= p.Tir and math.abs(reste) < 0.15 and vers.Magnitude < PORTEE then
		if workspace:Raycast(bouche, vers, rayon) == nil then
			p.Tir = maintenant + math.max(n.Tir * (0.8 + 0.4 * alea()), Combat.Recharge + 2.5)
			p.Vise = Vector2.new(alea() * 2 - 1, alea() * 2 - 1) * n.Erreur * 0.6
			CombatService.chauffer(p.Modele, if alea() < 0.6 then "Rafale" else "Continu")
		else
			p.Tir = maintenant + 0.3
		end
	end
	local mode = CombatService.salve(p.Modele)
	if mode then
		numero += 1
		local ecart = if mode == "Continu" then p.Vise else Vector2.new(alea() * 2 - 1, alea() * 2 - 1) * n.Erreur
		local d = Combat.direction(p.Lacet + ecart.X, p.Site + ecart.Y * 0.4)
		CombatService.tirer(p.Modele, bouche + d * Combat.LongueurBouche, d, numero)
	end
end

function IAService.demarrer()
	rayon.FilterDescendantsInstances = { workspace:WaitForChild("Arene") }
	evenement = Instance.new("RemoteEvent")
	evenement.Name = "Invoquer"
	evenement:SetAttribute("Niveau", 0)
	local derniers: { [Player]: number } = {}
	evenement.OnServerEvent:Connect(function(joueur: Player, niveau: any)
		local maintenant = os.clock()
		if maintenant - (derniers[joueur] or 0) < DELAI then
			return
		end
		derniers[joueur] = maintenant
		if niveau == 0 then
			retirer()
		elseif typeof(niveau) == "number" and Difficultes[niveau] then
			creer(niveau)
		end
	end)
	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur] = nil
	end)
	evenement.Parent = ReplicatedStorage
	RunService.Heartbeat:Connect(function(dt)
		local p = pilote
		if not p then
			return
		end
		if not p.Racine:IsDescendantOf(workspace) then
			retirer() -- tombé dans le vide
		elseif CombatService.vivant(p.Modele) then
			penser(p, dt)
		end
	end)
end

return IAService
