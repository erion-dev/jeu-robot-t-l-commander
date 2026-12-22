--!strict
-- Seul juge du combat : tirs, dégâts, pattes arrachées, équilibre, destruction et score.
-- Les écrans demandent (Tirer, Frapper, Arracher, Bloquer) et montrent ; l'état d'un robot est dans ses attributs :
--   Tete, Corps, Equilibre (0 à 100), Pattes (un chiffre par patte), PattesPourcent (« 100,65,... »),
--   Chute, Prise, Tend (pince tendue), Repare, Bloque, Protege, Detruit.

local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Combat = require(Robots.Combat)
local Equilibre = require(Robots.Equilibre)

local CombatService = {}

local PAS_EQUILIBRE = 0.1
local DUREE_CHUTE = 1.9

type Prise = { Cible: any, Patte: number, Fin: number }
type Robot = {
	Modele: Model,
	Racine: BasePart,
	Joueur: Player?,
	Tete: number,
	Corps: number,
	VeutBloquer: boolean,
	Bloque: boolean,
	VeutTendre: boolean,
	Tend: boolean,
	Pleine: boolean, -- sa pince garde une patte arrachée : il doit lâcher avant de recommencer
	Pattes: { number },
	Etat: Equilibre.Etat,
	Jauge: number,
	Releve: number, -- moment où il se relève
	Protege: number,
	Tir: number,
	Arrache: number,
	Coup: number,
	Serie: number,
	DernierCoup: number,
	Pousse: number, -- dernier coup reçu
	Prise: Prise?,
	VeutReparer: boolean,
	Repare: boolean,
	Repousse: number, -- points déjà mis dans la patte qui revient
	Blesse: number, -- dernier dégât reçu
	Force: number, -- dégâts multipliés (niveau du robot IA)
	Pousser: ((Vector3) -> ())?, -- robot IA : conduit par le serveur
	Refaire: () -> (),
}
type Projectile = { Tireur: Robot, Numero: number, Position: Vector3, Direction: Vector3, Fin: number }

local robots: { [Model]: Robot } = {}
local projectiles: { Projectile } = {}
local evenements: { [string]: RemoteEvent } = {}

local frapper: (Robot, number, number) -> ()

local function vivant(r: Robot): boolean
	return r.Tete > 0 and r.Racine:IsDescendantOf(workspace)
end

local function ecrire(r: Robot)
	r.Modele:SetAttribute("Tete", math.ceil(r.Tete))
	r.Modele:SetAttribute("Corps", math.ceil(r.Corps))
	local pourcent = {}
	for i, vie in r.Pattes do
		pourcent[i] = tostring(math.ceil(vie / Combat.ViePatte * 100))
	end
	r.Modele:SetAttribute("PattesPourcent", table.concat(pourcent, ","))
	r.Modele:SetAttribute("Pattes", Combat.texte(r.Pattes))
	r.Modele:SetAttribute("Equilibre", math.round(r.Jauge))
end

local function detruire(r: Robot, auteur: Robot?)
	r.Tete = 0
	r.Racine.Anchored = true
	r.Racine.CanCollide = false
	for _, p in r.Modele:GetChildren() do
		if p:IsA("BasePart") then
			p.CanQuery = false
		end
	end
	ecrire(r)
	r.Modele:SetAttribute("Detruit", true)
	if auteur and auteur ~= r and auteur.Joueur then
		local score = auteur.Joueur:FindFirstChild("leaderstats")
		local valeur = score and score:FindFirstChild("Destructions") :: IntValue?
		if valeur then
			valeur.Value += 1
		end
	end
	task.delay(Combat.Retour, function()
		if r.Modele.Parent then
			r.Refaire()
		end
	end)
end

local function desequilibrer(r: Robot, force: number)
	r.Jauge = math.max(0, r.Jauge - Equilibre.choc(force, r.Etat.Stabilite))
end

-- (Une fonction : l'analyse de types se trompe sur un test direct de `r.Bloque`.)
local function enGarde(r: Robot): boolean
	return r.Bloque
end

-- Se réparer empêche de se battre.
local function enReparation(r: Robot): boolean
	return r.Repare
end

-- Répare un peu le robot à l'arrêt. Tout s'interrompt dès qu'il est touché, saisi ou qu'il tombe.
local function reparer(r: Robot, dt: number)
	local maintenant = os.clock()
	local entier = r.Tete >= Combat.Tete and r.Corps >= Combat.Corps
	for _, vie in r.Pattes do
		entier = entier and vie >= Combat.ViePatte
	end
	local repare: boolean = r.VeutReparer
		and vivant(r)
		and not entier
		and maintenant >= r.Releve
		and maintenant - r.Blesse >= Combat.AttenteReparer
		and not (r.Bloque or r.Tend or r.Modele:GetAttribute("Prise"))
	r.Repare = repare
	r.Modele:SetAttribute("Repare", if repare then true else nil)
	local v = r.Racine.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	if not repare or v.Magnitude > 2.5 then
		return
	end
	for _, i in Combat.reparer(r, Combat.Reparation * dt) do
		local z = r.Modele:FindFirstChild(`ZonePatte{i}`)
		if z and z:IsA("BasePart") then
			z.CanQuery = true
		end
		r.Etat = Equilibre.etat(Combat.texte(r.Pattes))
	end
	ecrire(r)
end

-- Met à jour la garde : impossible en tombant, tenu par une pince ou sans patte.
local function garder(r: Robot)
	local bloque: boolean = r.VeutBloquer
		and vivant(r)
		and os.clock() >= r.Releve
		and r.Etat.Restantes > 0
		and not r.Modele:GetAttribute("Prise")
	r.Bloque = bloque
	r.Modele:SetAttribute("Bloque", if bloque then true else nil)
end

-- Où il regarde (radians, dans le monde).
local function regard(r: Robot): number
	local _, cap = r.Racine.CFrame:ToOrientation()
	return (r.Modele:GetAttribute("ViseeLacet") or cap) :: number
end

-- Ce coup, qui avance vers `attaque`, est-il arrêté par la garde ?
local function pare(r: Robot, attaque: Vector3): boolean
	if not enGarde(r) then
		return false
	end
	return Combat.pare(Combat.direction(regard(r), 0), attaque)
end

type Zone = "Tete" | "Corps" | "Patte"

-- Abîme une partie. Renvoie vrai si une patte est arrachée. Seule la tête cassée détruit le robot.
local function blesser(r: Robot, auteur: Robot, zone: Zone, degats: number, patte: number?): boolean
	local arrachee = false
	r.Blesse = os.clock()
	if zone == "Tete" then
		r.Tete = math.max(0, r.Tete - degats * (if r.Corps <= 0 then Combat.TeteExposee else 1))
	elseif zone == "Patte" and patte and r.Pattes[patte] > 0 then
		r.Pattes[patte] = math.max(0, r.Pattes[patte] - degats)
		if r.Pattes[patte] == 0 then
			arrachee = true
			r.Corps = math.max(0, r.Corps - Combat.DegatsArrachee)
			local z = r.Modele:FindFirstChild(`ZonePatte{patte}`)
			if z and z:IsA("BasePart") then
				z.CanQuery = false
			end
			r.Etat = Equilibre.etat(Combat.texte(r.Pattes))
			desequilibrer(r, 40)
		end
	else
		r.Corps = math.max(0, r.Corps - degats)
	end
	if r.Tete <= 0 then
		detruire(r, auteur)
	else
		ecrire(r)
	end
	return arrachee
end

local function rayonPour(tireur: Robot): RaycastParams
	local liste: { Instance } = { workspace:FindFirstChild("Arene") :: Instance }
	for modele, r in robots do
		if r ~= tireur and vivant(r) then
			table.insert(liste, modele)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = liste
	return params
end

local function toucher(p: Projectile, resultat: RaycastResult)
	local modele = resultat.Instance:FindFirstAncestorOfClass("Model")
	local r = modele and robots[modele]
	local arrachee, bloque, zone = false, false, "Corps" :: Zone
	if r and os.clock() >= r.Protege then
		local patte = tonumber(resultat.Instance.Name:match("^ZonePatte(%d)$"))
		zone = if patte then "Patte" elseif resultat.Instance.Name == "ZoneTete" then "Tete" else "Corps"
		bloque = pare(r, p.Direction)
		desequilibrer(r, if bloque then Combat.ChocParade else 12)
		arrachee = blesser(r, p.Tireur, zone, (Combat.Tir :: { [string]: number })[zone] * p.Tireur.Force * (if bloque then Combat.Parade else 1), patte)
	else
		r = nil
	end
	evenements.ImpactVu:FireAllClients(p.Tireur.Modele, p.Numero, resultat.Position, resultat.Normal, r and r.Modele, {
		Zone = zone,
		Arrachee = arrachee,
		Bloque = bloque,
	})
end

local function avancerProjectiles(dt: number)
	local maintenant = os.clock()
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		local delta = p.Direction * Combat.Vitesse * dt
		local touche = workspace:Spherecast(p.Position, Combat.Rayon, delta, rayonPour(p.Tireur))
		if touche then
			toucher(p, touche)
		end
		p.Position += delta
		if touche or maintenant > p.Fin then
			table.remove(projectiles, i)
		end
	end
end

local function retirerProtection(r: Robot)
	r.Protege = 0
	r.Modele:SetAttribute("Protege", nil)
end

local function tirer(r: Robot, origine: any, direction: any, numero: number)
	if not vivant(r) or enGarde(r) or enReparation(r) then
		return
	end
	local depart, d = Combat.valider(r.Racine.Position, origine, direction)
	if not (depart and d) then
		return
	end
	local prochain = Combat.recharger(os.clock(), r.Tir, Combat.Recharge)
	if not prochain then
		return
	end
	r.Tir = prochain
	retirerProtection(r)
	-- Le recul bouscule un robot qui tient mal debout.
	desequilibrer(r, 18 * (1 - r.Etat.Stabilite))
	for _, joueur in Players:GetPlayers() do
		if joueur ~= r.Joueur then
			evenements.TirVu:FireClient(joueur, r.Modele, numero, depart, d)
		end
	end
	local p = { Tireur = r, Numero = numero, Position = depart, Direction = d, Fin = os.clock() + Combat.Duree }
	-- De la tourelle à la bouche : un mur ou un robot collé au canon arrête déjà le tir.
	local tourelle = Combat.tourelle(r.Racine.Position)
	local touche = workspace:Spherecast(tourelle, Combat.Rayon, depart - tourelle, rayonPour(r))
	if touche then
		toucher(p, touche)
	else
		table.insert(projectiles, p)
	end
end

-- Robot ennemi à portée, et sa patte restante la plus proche. `vers` : seulement de ce côté.
local function ennemiProche(r: Robot, portee: number, vers: Vector3?): (Robot?, number?, Vector3)
	local moi = r.Racine.Position
	local cible: Robot?, record = nil, portee
	for _, autre in robots do
		if autre ~= r and vivant(autre) and os.clock() >= autre.Protege then
			local ecart = autre.Racine.Position - moi
			local plat = Vector3.new(ecart.X, 0, ecart.Z)
			local devant = vers == nil or plat.Magnitude < 1 or plat.Unit:Dot(vers) > 0.35
			if devant and ecart.Magnitude <= record then
				cible, record = autre, ecart.Magnitude
			end
		end
	end
	if not cible then
		return nil, nil, moi
	end
	local patte, place = Equilibre.plusProche(cible.Racine.CFrame, cible.Etat.Absentes, moi)
	return cible, patte, place
end

local function lacetLocal(r: Robot, vers: Vector3): number
	local d = r.Racine.CFrame:VectorToObjectSpace(vers)
	return math.atan2(-d.X, -d.Z)
end

function frapper(r: Robot, lacet: number, site: number)
	local maintenant = os.clock()
	if not vivant(r) or maintenant < r.Releve or r.Prise or r.Tend or enGarde(r) or enReparation(r) or r.Etat.Restantes == 0 then
		return
	end
	local prochain = Combat.recharger(maintenant, r.Coup, Combat.RechargeCoup)
	if not prochain then
		return
	end
	r.Coup = prochain
	r.Serie = if maintenant - r.DernierCoup <= Combat.SerieMax then r.Serie % 3 + 1 else 1
	r.DernierCoup = maintenant
	retirerProtection(r)
	local vers = Combat.direction(lacet, 0)
	local bras = Combat.bras(Equilibre.Pieds, r.Etat.Absentes, lacetLocal(r, vers), r.Serie % 2 == 0)
	local lourd = r.Serie == 3
	local force = if lourd then Combat.Lourd else 1
	desequilibrer(r, 3 * force)
	local cible, patte, place = ennemiProche(r, Combat.PorteeCoup, vers)
	local poussee = vers * Combat.Poussee * force
	local arrachee, bloque, zone = false, false, "Corps" :: Zone
	if cible then
		local distance = (cible.Racine.Position - r.Racine.Position).Magnitude
		zone = Combat.zone(site, distance)
		if zone == "Patte" and not patte then
			zone = "Corps"
		end
		if zone ~= "Patte" then
			place = cible.Racine.Position + Vector3.new(0, if zone == "Tete" then 3.4 else 0.6, 0) - vers * 2.6
		else
			place += Vector3.new(0, 2.5, 0)
		end
		bloque = pare(cible, vers)
		cible.Pousse = maintenant
		if bloque then
			poussee *= 0.4
			desequilibrer(cible, Combat.ChocParade * force)
		else
			desequilibrer(cible, 12 + Combat.ChocCoup * force)
		end
		arrachee = blesser(cible, r, zone, (Combat.Coup :: { [string]: number })[zone] * force * r.Force * (if bloque then Combat.Parade else 1), patte)
		if cible.Pousser and vivant(cible) then
			cible.Pousser(poussee)
		end
	end
	evenements.CoupVu:FireAllClients(r.Modele, bras, lacet, cible and cible.Modele, place, poussee, {
		Lourd = lourd,
		Zone = zone,
		Arrachee = arrachee,
		Bloque = bloque,
	})
end

-- Tend ou replie la pince. Impossible en garde, en tombant ou sans patte.
local function tendre(r: Robot)
	if not r.VeutTendre then
		r.Pleine = false
	end
	local tend: boolean = r.VeutTendre
		and vivant(r)
		and not enGarde(r)
		and os.clock() >= r.Releve
		and r.Etat.Restantes > 0
	r.Tend = tend
	r.Modele:SetAttribute("Tend", if tend then true else nil)
end

-- La pince tendue se referme sur la patte ennemie qu'elle touche. Demande un effort d'équilibre.
local function arracher(r: Robot)
	local maintenant = os.clock()
	if not r.Tend or r.Prise or r.Pleine or maintenant < r.Arrache then
		return
	end
	local cible: Robot?, patte: number?, record = nil, nil, math.huge
	for _, autre in robots do
		if autre ~= r and vivant(autre) and maintenant >= autre.Protege then
			local i, ecart = Equilibre.saisissable(autre.Racine.CFrame, autre.Etat.Absentes, r.Racine.Position, regard(r))
			local loin = (autre.Racine.Position - r.Racine.Position).Magnitude > Combat.PorteeRompue
			if i and not loin and ecart < record then
				cible, patte, record = autre, i, ecart
			end
		end
	end
	if cible == nil or patte == nil then
		return
	end
	r.Arrache = maintenant + Combat.RechargeArracher
	r.Jauge = math.max(1, r.Jauge - Combat.EquilibreArracher)
	r.Pousse = maintenant
	r.Prise = { Cible = cible, Patte = patte :: number, Fin = maintenant + Combat.DureePrise }
	retirerProtection(r)
	ecrire(r)
	r.Modele:SetAttribute("Prise", true)
	garder(cible) -- une prise ouvre la garde
	cible.Modele:SetAttribute("Prise", true)
	local vers = (cible.Racine.Position - r.Racine.Position) * Vector3.new(1, 0, 1)
	local elan = if vers.Magnitude > 8 then vers.Unit * Combat.ElanPrise else Vector3.zero
	if r.Pousser then
		r.Pousser(elan)
	end
	evenements.PriseVue:FireAllClients(r.Modele, cible.Modele, patte, elan)
end

-- Fin d'une prise : la patte part, sauf si la cible s'est dégagée ou si l'attaquant a lâché ou est tombé.
local function conclure(r: Robot, prise: Prise)
	local cible: Robot = prise.Cible
	local tient = vivant(r) and vivant(cible) and r.Tend and cible.Pattes[prise.Patte] > 0
	if tient then
		tient = (cible.Racine.Position - r.Racine.Position).Magnitude <= Combat.PorteeRompue
	end
	if not tient or os.clock() >= prise.Fin then
		r.Prise = nil
		r.Modele:SetAttribute("Prise", nil)
		cible.Modele:SetAttribute("Prise", nil)
		local place = cible.Racine.CFrame * Equilibre.pied(prise.Patte)
		if tient then
			r.Pleine = true
			blesser(cible, r, "Patte", Combat.ViePatte, prise.Patte)
		end
		evenements.ArracheVu:FireAllClients(r.Modele, cible.Modele, place, tient)
	end
end

local function equilibrer()
	local maintenant = os.clock()
	for _, r in robots do
		tendre(r)
		if r.Prise then
			conclure(r, r.Prise)
		end
		if not vivant(r) then
			continue
		end
		garder(r)
		arracher(r)
		reparer(r, PAS_EQUILIBRE)
		if r.Protege > 0 and maintenant >= r.Protege then
			retirerProtection(r)
		end
		local chute = maintenant < r.Releve
		if not chute then
			if r.Modele:GetAttribute("Chute") then
				r.Modele:SetAttribute("Chute", nil)
				r.Jauge = 60
			end
			local v = r.Racine.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
			local effort = v.Magnitude / Arachnide.Vitesse + math.abs(r.Racine.AssemblyAngularVelocity.Y) * 0.15
			-- À terre pour de bon : il rampe, il ne peut plus tomber.
			r.Jauge = if r.Etat.Debout then Equilibre.jauge(r.Jauge, r.Etat.Stabilite, effort, PAS_EQUILIBRE) else 1
			if r.Jauge <= 0 then
				r.Releve = maintenant + DUREE_CHUTE
				r.Modele:SetAttribute("Chute", true)
				garder(r)
			end
		end
		r.Modele:SetAttribute("Equilibre", math.round(r.Jauge))
	end
end

function CombatService.inscrire(modele: Model, joueur: Player?, refaire: () -> (), pousser: ((Vector3) -> ())?, force: number?)
	local pattes = {}
	for i in Arachnide.Pattes do
		pattes[i] = Combat.ViePatte
	end
	local r: Robot = {
		Modele = modele,
		Racine = modele.PrimaryPart :: BasePart,
		Joueur = joueur,
		Tete = Combat.Tete,
		Corps = Combat.Corps,
		VeutBloquer = false,
		Bloque = false,
		VeutTendre = false,
		Tend = false,
		Pleine = false,
		Pattes = pattes,
		Etat = Equilibre.etat(nil),
		Jauge = 100,
		Releve = 0,
		Protege = os.clock() + Combat.Protection,
		Tir = 0,
		Arrache = 0,
		Coup = 0,
		Serie = 0,
		DernierCoup = 0,
		Pousse = 0,
		Prise = nil,
		VeutReparer = false,
		Repare = false,
		Repousse = 0,
		Blesse = 0,
		Force = force or 1,
		Pousser = pousser,
		Refaire = refaire,
	}
	robots[modele] = r
	ecrire(r)
	modele:SetAttribute("Protege", true)
	modele.Destroying:Connect(function()
		-- Retiré en pleine prise : sa victime est libre.
		if r.Prise then
			r.Prise.Cible.Modele:SetAttribute("Prise", nil)
			r.Prise = nil
		end
		robots[modele] = nil
	end)
end

function CombatService.allure(modele: Model): number
	local r = robots[modele]
	return if r then r.Etat.Allure else 1
end

function CombatService.vivant(modele: Model): boolean
	local r = robots[modele]
	return r ~= nil and vivant(r)
end

function CombatService.tirer(modele: Model, origine: Vector3, direction: Vector3, numero: number)
	local r = robots[modele]
	if r then
		tirer(r, origine, direction, numero)
	end
end

function CombatService.frapper(modele: Model, lacet: number, site: number)
	local r = robots[modele]
	if r then
		frapper(r, lacet, site)
	end
end

function CombatService.bloquer(modele: Model, veut: boolean)
	local r = robots[modele]
	if r then
		r.VeutBloquer = veut
		garder(r)
	end
end

-- Moment du dernier coup reçu.
function CombatService.dernierChoc(modele: Model): number
	local r = robots[modele]
	return if r then r.Pousse else 0
end

-- Vient d'être repoussé par un coup : son déplacement est alors normal.
function CombatService.pousse(modele: Model): boolean
	local r = robots[modele]
	return r ~= nil and os.clock() - r.Pousse < 1.2
end

-- Tendre la pince pour arracher une patte, ou la replier.
function CombatService.tendre(modele: Model, veut: boolean)
	local r = robots[modele]
	if r then
		r.VeutTendre = veut
		tendre(r)
	end
end

-- Il tient encore une patte ennemie, ou vient d'en arracher une.
function CombatService.occupe(modele: Model): (boolean, boolean)
	local r = robots[modele]
	return r ~= nil and r.Prise ~= nil, r ~= nil and r.Pleine
end

local function angle(x: any): boolean
	return typeof(x) == "number" and x == x and math.abs(x) < 10
end

local function robotDe(joueur: Player): Robot?
	for _, r in robots do
		if r.Joueur == joueur then
			return r
		end
	end
	return nil
end

function CombatService.demarrer()
	-- Les débris (sur chaque écran) ne doivent jamais bousculer les robots.
	PhysicsService:RegisterCollisionGroup("Robots")
	PhysicsService:RegisterCollisionGroup("Debris")
	PhysicsService:CollisionGroupSetCollidable("Robots", "Debris", false)

	for _, nom in { "Tirer", "Arracher", "TirVu", "ImpactVu", "ArracheVu", "Frapper", "CoupVu", "PriseVue", "Bloquer", "Reparer" } do
		local e = Instance.new("RemoteEvent")
		e.Name = nom
		e.Parent = ReplicatedStorage
		evenements[nom] = e
	end
	evenements.Tirer.OnServerEvent:Connect(function(joueur: Player, origine: any, direction: any, numero: any)
		local r = robotDe(joueur)
		if r and typeof(numero) == "number" and numero == numero and math.abs(numero) < 1e9 then
			tirer(r, origine, direction, numero)
		end
	end)
	evenements.Reparer.OnServerEvent:Connect(function(joueur: Player, veut: any)
		local r = robotDe(joueur)
		if r then
			r.VeutReparer = veut == true
		end
	end)
	evenements.Bloquer.OnServerEvent:Connect(function(joueur: Player, veut: any)
		local r = robotDe(joueur)
		if r then
			r.VeutBloquer = veut == true
			garder(r)
		end
	end)
	evenements.Frapper.OnServerEvent:Connect(function(joueur: Player, lacet: any, site: any)
		local r = robotDe(joueur)
		if r and angle(lacet) and angle(site) then
			frapper(r, lacet, site)
		end
	end)
	evenements.Arracher.OnServerEvent:Connect(function(joueur: Player, veut: any)
		local r = robotDe(joueur)
		if r then
			r.VeutTendre = veut == true
			tendre(r)
		end
	end)

	local function score(joueur: Player)
		if joueur:FindFirstChild("leaderstats") then
			return
		end
		local dossier = Instance.new("Folder")
		dossier.Name = "leaderstats"
		local valeur = Instance.new("IntValue")
		valeur.Name = "Destructions"
		valeur.Parent = dossier
		dossier.Parent = joueur
	end
	Players.PlayerAdded:Connect(score)
	for _, joueur in Players:GetPlayers() do
		score(joueur)
	end

	RunService.Heartbeat:Connect(avancerProjectiles)
	task.spawn(function()
		while true do
			task.wait(PAS_EQUILIBRE)
			equilibrer()
		end
	end)
end

return CombatService
