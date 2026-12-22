--!strict
-- Seul juge du combat : tirs, dégâts, pattes arrachées, équilibre, destruction et score.
-- Les écrans demandent (Tirer, Frapper, Arracher) et montrent ; l'état d'un robot est dans ses attributs :
--   Vie (0 à 100), Pattes (un chiffre par patte), Equilibre (0 à 100), Chute, Prise, Protege, Detruit.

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
	Vie: number,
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
	Pousser: ((Vector3) -> ())?, -- robot IA : conduit par le serveur
	Refaire: () -> (),
}
type Projectile = { Tireur: Robot, Numero: number, Position: Vector3, Direction: Vector3, Fin: number }

local robots: { [Model]: Robot } = {}
local projectiles: { Projectile } = {}
local evenements: { [string]: RemoteEvent } = {}

local frapper: (Robot, number) -> ()

local function vivant(r: Robot): boolean
	return r.Vie > 0 and r.Racine:IsDescendantOf(workspace)
end

local function ecrire(r: Robot)
	r.Modele:SetAttribute("Vie", math.ceil(r.Vie))
	r.Modele:SetAttribute("Pattes", Combat.texte(r.Pattes))
	r.Modele:SetAttribute("Equilibre", math.round(r.Jauge))
end

local function detruire(r: Robot, auteur: Robot?)
	r.Vie = 0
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

-- Dégâts sur le corps (patte = nil) ou sur une patte. Renvoie vrai si une patte est arrachée.
local function blesser(r: Robot, auteur: Robot, corps: number, patte: number?, degatsPatte: number): boolean
	local arrachee = false
	if patte and r.Pattes[patte] > 0 then
		r.Pattes[patte] = math.max(0, r.Pattes[patte] - degatsPatte)
		if r.Pattes[patte] == 0 then
			arrachee = true
			corps += Combat.DegatsArrachee
			local z = r.Modele:FindFirstChild(`ZonePatte{patte}`)
			if z then
				z:Destroy()
			end
			r.Etat = Equilibre.etat(Combat.texte(r.Pattes))
			desequilibrer(r, 40)
		end
	end
	desequilibrer(r, 12)
	r.Vie = math.max(0, r.Vie - corps)
	if r.Vie <= 0 or r.Etat.Restantes == 0 then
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
	local arrachee = false
	if r and os.clock() >= r.Protege then
		local patte = tonumber(resultat.Instance.Name:match("^ZonePatte(%d)$"))
		arrachee = blesser(r, p.Tireur, if patte then Combat.DegatsPatteCorps else Combat.DegatsCorps, patte, Combat.DegatsPatte)
	end
	evenements.ImpactVu:FireAllClients(p.Tireur.Modele, p.Numero, resultat.Position, resultat.Normal, r and r.Modele, arrachee)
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
	if not vivant(r) then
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
	local patte: number?, place = nil, moi
	if cible then
		place = cible.Racine.Position
		local proche = math.huge
		for i, vie in cible.Pattes do
			local pied = cible.Racine.CFrame * Equilibre.pied(i)
			if vie > 0 and (pied - moi).Magnitude < proche then
				patte, place, proche = i, pied, (pied - moi).Magnitude
			end
		end
	end
	return cible, patte, place
end

local function lacetLocal(r: Robot, vers: Vector3): number
	local d = r.Racine.CFrame:VectorToObjectSpace(vers)
	return math.atan2(-d.X, -d.Z)
end

function frapper(r: Robot, lacet: number)
	local maintenant = os.clock()
	if not vivant(r) or maintenant < r.Releve or r.Prise then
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
	local arrachee, poussee = false, vers * Combat.Poussee * force
	if cible then
		cible.Pousse = maintenant
		desequilibrer(cible, Combat.ChocCoup * force)
		arrachee = blesser(cible, r, Combat.DegatsCoup * force, patte, Combat.DegatsCoupPatte * force)
		if cible.Pousser and vivant(cible) then
			cible.Pousser(poussee)
		end
	end
	evenements.CoupVu:FireAllClients(r.Modele, bras, lacet, cible and cible.Modele, place, poussee, lourd, arrachee)
end

-- La pince saisit la patte ennemie la plus proche. Demande un effort d'équilibre.
local function arracher(r: Robot)
	local maintenant = os.clock()
	if not vivant(r) or r.Prise or maintenant < r.Releve or not r.Etat.Debout or r.Jauge < Combat.EquilibreArracher then
		return
	end
	local cible, patte = ennemiProche(r, Combat.PorteeArracher, nil)
	if not (cible and patte) then
		return
	end
	local prochain = Combat.recharger(maintenant, r.Arrache, Combat.RechargeArracher)
	if not prochain then
		return
	end
	r.Arrache = prochain
	r.Jauge -= Combat.EquilibreArracher
	r.Prise = { Cible = cible, Patte = patte, Fin = maintenant + Combat.DureePrise }
	retirerProtection(r)
	ecrire(r)
	r.Modele:SetAttribute("Prise", true)
	cible.Modele:SetAttribute("Prise", true)
	local vers = cible.Racine.Position - r.Racine.Position
	local bras = Combat.bras(Equilibre.Pieds, r.Etat.Absentes, lacetLocal(r, vers), false)
	evenements.PriseVue:FireAllClients(r.Modele, bras, cible.Modele, patte)
end

-- Fin d'une prise : la patte part, sauf si la cible s'est dégagée ou si l'attaquant est tombé.
local function conclure(r: Robot, prise: Prise)
	local cible: Robot = prise.Cible
	local tient = vivant(r) and vivant(cible) and os.clock() >= r.Releve and cible.Pattes[prise.Patte] > 0
	if tient then
		tient = (cible.Racine.Position - r.Racine.Position).Magnitude <= Combat.PorteeRompue
	end
	if not tient or os.clock() >= prise.Fin then
		r.Prise = nil
		r.Modele:SetAttribute("Prise", nil)
		cible.Modele:SetAttribute("Prise", nil)
		local place = cible.Racine.CFrame * Equilibre.pied(prise.Patte)
		if tient then
			blesser(cible, r, 0, prise.Patte, Combat.ViePatte)
		end
		evenements.ArracheVu:FireAllClients(r.Modele, cible.Modele, place, tient)
	end
end

local function equilibrer()
	local maintenant = os.clock()
	for _, r in robots do
		if r.Prise then
			conclure(r, r.Prise)
		end
		if not vivant(r) then
			continue
		end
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
			end
		end
		r.Modele:SetAttribute("Equilibre", math.round(r.Jauge))
	end
end

function CombatService.inscrire(modele: Model, joueur: Player?, refaire: () -> (), pousser: ((Vector3) -> ())?)
	local pattes = {}
	for i in Arachnide.Pattes do
		pattes[i] = Combat.ViePatte
	end
	local r: Robot = {
		Modele = modele,
		Racine = modele.PrimaryPart :: BasePart,
		Joueur = joueur,
		Vie = Combat.Vie,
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
		Pousser = pousser,
		Refaire = refaire,
	}
	robots[modele] = r
	ecrire(r)
	modele:SetAttribute("Protege", true)
	modele.Destroying:Connect(function()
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

function CombatService.frapper(modele: Model, lacet: number)
	local r = robots[modele]
	if r then
		frapper(r, lacet)
	end
end

-- Vient d'être repoussé par un coup : son déplacement est alors normal.
function CombatService.pousse(modele: Model): boolean
	local r = robots[modele]
	return r ~= nil and os.clock() - r.Pousse < 1.2
end

function CombatService.arracher(modele: Model)
	local r = robots[modele]
	if r then
		arracher(r)
	end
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

	for _, nom in { "Tirer", "Arracher", "TirVu", "ImpactVu", "ArracheVu", "Frapper", "CoupVu", "PriseVue" } do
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
	evenements.Frapper.OnServerEvent:Connect(function(joueur: Player, lacet: any)
		local r = robotDe(joueur)
		if r and typeof(lacet) == "number" and lacet == lacet and math.abs(lacet) < 10 then
			frapper(r, lacet)
		end
	end)
	evenements.Arracher.OnServerEvent:Connect(function(joueur: Player)
		local r = robotDe(joueur)
		if r then
			arracher(r)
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
