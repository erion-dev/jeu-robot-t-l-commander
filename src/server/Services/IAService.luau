--!strict
-- Robot IA : même robot, mêmes règles que les joueurs. Le serveur le conduit lui-même. Un par arène ; il ne vient que si un
-- joueur qui y est l'invoque (événement Invoquer, niveau 1 à 4, 0 pour le retirer) et ne revient pas tout seul.
-- L'attribut `Niveau_<carte>` de l'événement dit aux écrans lequel est là.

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
local Eclair = require(Robots.Eclair)
local Membre = require(Robots.Membre)
local Turbo = require(Robots.Turbo)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local Relief = require(ReplicatedStorage.Shared.Cartes.Relief)
local CarteService = require(script.Parent.CarteService)
local CombatService = require(script.Parent.CombatService)
local RobotService = require(script.Parent.RobotService)

local IAService = {}

local DELAI = 1 -- secondes entre deux demandes d'un joueur
local PORTEE = 80
local ENVOI = 0.1
local SEUL = 20 -- secondes dans une arène vide avant de disparaître
local CHEMIN = 0.8 -- secondes entre deux calculs de chemin
local DEVANT, COTE = 8, 3.3 -- place qu'il lui faut devant lui, et de chaque côté

type Pilote = {
	Carte: Plan.Carte,
	Vu: number, -- dernier moment où il y avait un joueur
	Champ: Relief.Champ?, -- chemin vers sa cible, quand il ne peut pas aller tout droit
	ChampQuand: number,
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

local pilotes: { [string]: Pilote } = {} -- par nom de carte
local reliefs: { [string]: any } = {} -- où l'on peut marcher, calculé au démarrage
local evenement: RemoteEvent
local rayon = RaycastParams.new()
rayon.FilterType = Enum.RaycastFilterType.Include
local lieux: { [string]: Conduite.Lieu } = {} -- les murs de chaque arène
local hasard = Random.new()
local numero = 0

local function alea(): number
	return hasard:NextNumber()
end

local function retirer(nom: string)
	local p = pilotes[nom]
	pilotes[nom] = nil
	evenement:SetAttribute(`Niveau_{nom}`, 0)
	if p then
		p.Modele:Destroy()
	end
end

local function creer(carte: Plan.Carte, numeroNiveau: number)
	local nom = carte.Nom
	retirer(nom)
	local niveau = Difficultes[numeroNiveau]
	local depart = RobotService.depart(carte)
	local modele, racine = RobotService.fabriquer(`IA_{nom}`, `Robot IA ({niveau.Nom})`, 0, depart)
	CombatService.inscrire(modele, nil, function()
		-- Détruit : la place est libre, au joueur d'en invoquer un autre.
		if pilotes[nom] and pilotes[nom].Modele == modele then
			retirer(nom)
		end
	end, function(poussee, haut)
		local p = pilotes[nom]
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
	pilotes[nom] = {
		Carte = carte,
		Vu = os.clock(),
		Champ = nil,
		ChampQuand = 0,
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
	evenement:SetAttribute(`Niveau_{nom}`, numeroNiveau)
end

-- Peut-il avancer par là ? Trois rayons à la hauteur de son corps : ce qu'il enjambe passe dessous.
local function libre(p: Pilote, vers: Vector3): boolean
	local cote = Vector3.new(-vers.Z, 0, vers.X) * COTE
	for i = -1, 1 do
		if workspace:Raycast(p.Racine.Position + cote * i, vers * DEVANT, rayon) then
			return false
		end
	end
	return true
end

local function cible(p: Pilote): BasePart?
	local choix, record = nil, math.huge
	local dossier = workspace:FindFirstChild("Robots")
	for _, modele in if dossier then dossier:GetChildren() else {} do
		local r = (modele :: Model).PrimaryPart
		-- Les robots IA ne se battent pas entre eux.
		if r and (modele:GetAttribute("Pilote") or 0) ~= 0 and modele:GetAttribute("Carte") == p.Carte.Nom and CombatService.vivant(modele :: Model) then
			local d = (r.Position - p.Racine.Position).Magnitude
			if d < record then
				choix, record = r, d
			end
		end
	end
	return choix
end

local function dasher(p: Pilote, vers: Vector3, recul: boolean?): boolean
	local places = Conduite.dash(p.Conduite, p.Racine, vers, lieux[p.Carte.Nom], recul)
	if not places then
		return false
	end
	CombatService.elancer(p.Modele, Eclair.resume(places, p.Carte.Centre + Vector3.new(0, Arachnide.Racine.Hauteur, 0)), vers)
	return true
end

local function penser(p: Pilote, dt: number)
	local maintenant = os.clock()
	local n = p.Niveau
	local but = cible(p)
	local moi = p.Racine.Position
	local centre = p.Carte.Centre
	local voulu = Cerveau.decider(p.Cerveau, moi - centre, but and but.Position - centre, maintenant, alea, p.Carte.Bord)
	local relief = reliefs[p.Carte.Nom]
	local direct = true
	if but and (but.Position - moi).Magnitude > 11 then
		direct = not relief or relief:degage(moi - centre, but.Position - centre)
		if direct then
			voulu = Cerveau.contourner(p.Cerveau, voulu, function(vers)
				return libre(p, vers)
			end)
		else
			-- Un obstacle entre eux : il passe par où l'on peut passer.
			if maintenant - p.ChampQuand > CHEMIN then
				p.Champ, p.ChampQuand = relief:champ(but.Position - centre), maintenant
			end
			voulu = (if p.Champ then Cerveau.rejoindre(relief, p.Champ, moi - centre, but.Position - centre) else nil) or voulu
		end
	end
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
			-- Assez près et rien entre eux, il fonce droit sur sa cible pour la percuter.
			local vers = if loin < 20 and direct then ecart.Unit else voulu.Unit
			if dasher(p, vers) then
				p.Dash = maintenant + math.max(n.Dash * (0.8 + 0.4 * alea()), Turbo.ReposDash)
			end
		end
	end
	Conduite.avancer(p.Conduite, p.Racine, voulu, dt, lieux[p.Carte.Nom], vole)
	if not but or p.Modele:GetAttribute("Etourdi") then
		return -- seul, ou sonné : son bouclier vient de se briser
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
		if maintenant >= p.Dash and alea() < 2 * dt and recul.Magnitude > 1 and dasher(p, recul.Unit, true) then
			p.Dash = maintenant + math.max(n.Dash * (0.8 + 0.4 * alea()), Turbo.ReposDash)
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
	for nom, carte in Liste.Cartes do
		if #carte.Departs > 0 then
			lieux[nom] = { Murs = Murs.nouveau(carte), Rayon = rayon }
		end
	end
	evenement = Instance.new("RemoteEvent")
	evenement.Name = "Invoquer"
	for nom in Liste.Cartes do
		evenement:SetAttribute(`Niveau_{nom}`, 0)
	end
	local derniers: { [Player]: number } = {}
	evenement.OnServerEvent:Connect(function(joueur: Player, niveau: any)
		local maintenant = os.clock()
		if maintenant - (derniers[joueur] or 0) < DELAI then
			return
		end
		derniers[joueur] = maintenant
		local carte = CarteService.carteDe(joueur)
		if #carte.Departs == 0 then
			return
		elseif niveau == 0 then
			retirer(carte.Nom)
		elseif typeof(niveau) == "number" and Difficultes[niveau] then
			creer(carte, niveau)
		end
	end)
	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur] = nil
	end)
	evenement.Parent = ReplicatedStorage
	task.spawn(function()
		for nom, carte in Liste.Cartes do
			if #carte.Departs > 0 then
				local relief = Relief.nouveau(carte)
				relief:explorer(carte.Departs[1].Position, nil, nil, nil, function()
					task.wait()
				end)
				reliefs[nom] = relief
			end
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		for nom, p in table.clone(pilotes) do
			if CarteService.presents(nom) > 0 then
				p.Vu = os.clock()
			end
			if not p.Racine:IsDescendantOf(workspace) or os.clock() - p.Vu > SEUL then
				retirer(nom) -- tombé dans le vide, ou plus personne pour se battre
			elseif CombatService.vivant(p.Modele) then
				penser(p, dt)
			end
		end
	end)
end

return IAService
