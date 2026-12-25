--!strict
-- Donne un robot à chaque joueur arrivé dans une arène. Le joueur contrôle les mouvements de la racine (conduite fluide) ;
-- le serveur vérifie sa vitesse et sa position, et ramène le robot à la dernière bonne place.
-- Chaque fois qu'un joueur entre dans une arène, son écran joue l'entrée du robot (EntreeController) : l'attribut `Entree` du joueur le dit,
-- et le robot reste immobile et protégé jusqu'à ce que l'écran réponde, ou au plus `ENTREE` secondes. Un robot refait sur place (détruit,
-- nouvelle manche) n'a pas de scène.
-- Détruit, son pilote est à pied (PiloteService). Il a un robot neuf quand celui qui l'a fait sortir l'a tué, ou remonte dans une épave
-- (événement `Carcasse`) : elle marche encore, avec très peu de vie.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modes = require(ReplicatedStorage.Shared.Modes)
local Arachnide = require(ReplicatedStorage.Shared.Robots.Arachnide)
local Pieges = require(ReplicatedStorage.Shared.Cartes.Pieges)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Modifs = require(ReplicatedStorage.Shared.Robots.Modifs)
local Combat = require(ReplicatedStorage.Shared.Robots.Combat)
local Equilibre = require(ReplicatedStorage.Shared.Robots.Equilibre)
local Conduite = require(ReplicatedStorage.Shared.Robots.Conduite)
local Pilote = require(ReplicatedStorage.Shared.Robots.Pilote)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local Demolition = require(ReplicatedStorage.Shared.Cartes.Demolition)
local CarteService = require(script.Parent.CarteService)
local CapaciteService = require(script.Parent.CapaciteService)
local CombatService = require(script.Parent.CombatService)
local MembreService = require(script.Parent.MembreService)
local PiloteService = require(script.Parent.PiloteService)
local PreferencesService = require(script.Parent.PreferencesService)

local RobotService = {}

local CONTROLE = 0.25 -- secondes entre deux vérifications
local VITESSE = Arachnide.Vitesse * Arachnide.Course * 1.35 -- studs/s, avec toutes ses pattes : il court, et le réseau saccade
local MARGE_STUDS = 3
local MARGE_TRAINE = 14 -- tiré par la chaîne d'un harpon
local MARGE_COUP = 6 -- en plus, juste après avoir été repoussé
local MARGE_DASH = 11 -- en plus, juste après un élan
local DUREE_DASH = 0.8 -- secondes : l'élan, puis le temps de freiner
local ATTENTE_DASH = 0.6 -- le robot et l'annonce de son élan n'arrivent pas ensemble : secondes entre les deux, au plus
local REPOS_DASH = -0.5 -- secondes, sur le repos de ses turbos : le réseau rapproche parfois deux élans
local VOL_MAX = 3.7 -- secondes en l'air, en plus de ce que ses turbos poussent : au-delà, il triche
local VOL_EAU, VOL_LUNE = 5, 9 -- de plus sous l'eau, et sur la Lune
local MARGE_MUR = 3 -- studs : le centre d'un robot ne s'approche jamais autant de l'enceinte
local DANS_UN_MUR = { Rayon = 1.6, Bas = 4.4, Haut = 5.6, Bord = 0 } -- le cœur du robot : s'il touche, c'est qu'il est vraiment dans un mur
local COEUR_GEANT = { Rayon = 1.6 * Taille.Boss, Bas = 4.4 * Taille.Boss, Haut = 5.6 * Taille.Boss, Bord = 0 }
local ENTREE = 20 -- le décor arrive, puis la scène : bien assez pour un vieux téléphone
local BAS, HAUT = -10, 90 -- on peut voler depuis un toit ; la barrière des murs monte à 100

local murs: { [string]: Murs.Murs } = {} -- par carte
local mursGeant: { [string]: Murs.Murs } = {} -- sans ce qu'il casse

type Suivi = { Taille: number, Turbos: Modifs.Turbos, Carte: Plan.Carte, Racine: BasePart, Depart: CFrame, Bonne: CFrame, Quand: number, Allure: number, Dash: number, Doute: number?, Sol: number, BonneSol: CFrame }
local suivis: { [Player]: Suivi } = {}

-- Partie en cours : son camp, sa place de départ, et sa taille (nil : 1).
export type Ordre = { Equipe: number?, Depart: CFrame?, Taille: number? }
-- Posés par PartieService : quel robot donner à ce joueur (nil : aucun, il regarde), et si l'on revient quand on est détruit.
-- `carcasse` : il voudrait remonter dans une épave.
local arbitre: ((Player, boolean) -> Ordre?)? = nil
local revient: ((Player) -> boolean)? = nil
local dossier: Folder

-- Place de départ de cette carte à bonne distance des autres robots, ou des adversaires de ce camp.
function RobotService.depart(carte: Plan.Carte, equipe: number?): CFrame
	local choix, record = CFrame.identity, -math.huge
	for _, place in carte.Departs do
		local depart = place + carte.Centre
		local proche = math.huge
		for _, modele in dossier:GetChildren() do
			local r = (modele :: Model).PrimaryPart
			if r and not modele:GetAttribute("Detruit") and not Modes.allies(equipe, modele:GetAttribute("Equipe") :: number?) then
				proche = math.min(proche, (r.Position - depart.Position).Magnitude)
			end
		end
		local note = if proche == math.huge then math.random() else Modes.noter(proche)
		if note > record then
			choix, record = depart, note
		end
	end
	return choix * CFrame.new(0, Arachnide.Racine.Hauteur, 0)
end

-- Zone invisible où un tir peut toucher ; suit la racine sans la freiner.
local function poserZone(racine: BasePart, nom: string, taille: Vector3, place: CFrame)
	local p = Instance.new("Part")
	p.Name = nom
	p.Size = taille
	p.CFrame = racine.CFrame * place
	p.Transparency = 1
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	local soudure = Instance.new("WeldConstraint")
	soudure.Part0, soudure.Part1 = racine, p
	soudure.Parent = p
	p.Parent = racine.Parent
end

-- Construit la partie serveur d'un robot (joueur ou IA), sans la placer dans le monde. `equipement` : texte de Modifs.ecrire.
-- `taille` : voir Shared/Robots/Taille.
function RobotService.fabriquer(nom: string, titre: string, pilote: number, depart: CFrame, equipe: number?, equipement: string?, taille: number?): (Model, BasePart)
	local k = taille or 1
	local ancien = dossier:FindFirstChild(nom)
	if ancien then
		ancien:Destroy()
	end
	local modele = Instance.new("Model")
	modele.Name = nom
	modele:SetAttribute("Robot", "Arachnide")
	modele:SetAttribute("Pilote", pilote)
	modele:SetAttribute("Titre", titre)
	modele:SetAttribute("Equipe", equipe or 0)
	modele:SetAttribute("Poste", if pilote ~= 0 then true else nil) -- un siège pour son pilote
	local porte = Modifs.lire(equipement)
	modele:SetAttribute("Equipement", Modifs.ecrire(if k > 1 then Modifs.geant(porte) else porte))
	modele:SetAttribute("Carte", Liste.ici(depart.Position).Nom)
	modele:SetAttribute("Taille", if k > 1 then k else nil)

	local racine = Instance.new("Part")
	racine.Name = "Racine"
	racine.Size = Arachnide.Racine.Taille * k
	racine.CFrame = depart
	racine.Transparency = 1
	racine.CollisionGroup = "Robots"
	racine.CanCollide = false -- murs, sol et autres robots sont calculés (Murs, Conduite) : jamais de choc de Roblox
	racine.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)
	racine.Parent = modele
	modele.PrimaryPart = racine

	local attache = Instance.new("Attachment")
	attache.Name = "Centre"
	attache.Parent = racine

	local moteur = Instance.new("LinearVelocity")
	moteur.Name = "Moteur"
	moteur.Attachment0 = attache
	moteur.RelativeTo = Enum.ActuatorRelativeTo.World
	moteur.ForceLimitMode = Enum.ForceLimitMode.PerAxis
	moteur.MaxAxesForce = Vector3.new(1, 1, 1) * racine:GetMass() * 700
	moteur.VectorVelocity = Vector3.zero
	moteur.Parent = racine

	local cap = Instance.new("AlignOrientation")
	cap.Name = "Cap"
	cap.Mode = Enum.OrientationAlignmentMode.OneAttachment
	cap.Attachment0 = attache
	cap.CFrame = depart.Rotation
	cap.MaxTorque = 1e7
	cap.Responsiveness = 60
	cap.Parent = racine

	local bas = -Arachnide.Racine.Hauteur
	local function zone(ici: BasePart, nomZone: string, taille1: Vector3, place: CFrame)
		poserZone(ici, nomZone, taille1 * k, place.Rotation + place.Position * k)
	end
	zone(racine, "ZoneTete", Vector3.new(5.4, 4, 5.4), CFrame.new(0, 7.6 + bas, 0))
	if pilote ~= 0 then
		-- La vitre du pilote, derrière la tête ; brisée, seulement lui (CombatService dit laquelle des deux compte).
		zone(racine, "ZoneVitre", Vector3.new(5.2, 5.2, 2.9), CFrame.new(0, 8.35 + bas, 4.15))
		zone(racine, "ZonePilote", Vector3.new(2.4, 4.4, 1.9), CFrame.new(0, 8.1 + bas, 4.3))
	end
	for i, patte in Arachnide.Pattes do
		local sens = CFrame.new(patte.Hanche.X, 0, patte.Hanche.Z) * CFrame.Angles(0, -patte.Azimut, 0)
		zone(racine, `ZonePatte{i}`, Vector3.new(1.8, 4.6, 4.2), CFrame.new(0, bas + 2.4, 0) * sens * CFrame.new(0, 0, -2.3))
	end
	return modele, racine
end

function RobotService.placer(modele: Model)
	modele.Parent = dossier
end

local retirer: (Player) -> ()

-- Ce robot est cette épave : les mêmes pattes, plus celles qui traînent autour s'il lui en manque trop pour marcher.
local function relever(modele: Model, epave: MembreService.Objet)
	local f = epave.Fiche
	local x = Combat.Carcasse
	local outils = (f:GetAttribute("Outils") or Modifs.Pinces) :: string
	local pattes = (f:GetAttribute("Pattes") or "99999999") :: string
	local origines: { [number]: string } = {}
	for i = 1, #pattes do
		origines[i] = f:GetAttribute(`Patte{i}`) :: string
	end
	MembreService.prendre(epave)
	while true do
		local etat = Equilibre.etat(pattes)
		local i = if etat.Restantes < x.Pattes or not etat.Debout then Equilibre.placeVide(etat.Absentes) else nil
		if not i then
			break
		end
		local o = MembreService.autour(epave.Position, x.Autour)
		if o then
			MembreService.prendre(o)
		end
		-- Aucune autour : une patte toute simple, aux couleurs de l'épave.
		pattes = pattes:sub(1, i - 1) .. "9" .. pattes:sub(i + 1)
		outils = Modifs.changer(outils, i, if o then o.Fiche:GetAttribute("Outil") :: string? else nil)
		origines[i] = if o then o.Fiche:GetAttribute("Equipement") :: string else nil :: any
	end
	CombatService.carcasse(modele, pattes, outils, origines, f:GetAttribute("Vitre") :: number?)
end

-- `epave` : il prend celle-là, à sa place, au lieu d'un robot neuf.
local function creer(joueur: Player, epave: MembreService.Objet?)
	local carte = CarteService.carteDe(joueur)
	if suivis[joueur] or #carte.Departs == 0 or not joueur:IsDescendantOf(Players) then
		return
	end
	local ordre: Ordre? = {}
	if arbitre then
		ordre = arbitre(joueur, epave ~= nil)
	end
	if not ordre then
		return
	end
	PiloteService.rentrer(joueur)
	local depart
	if epave then
		local p = epave.Position - carte.Centre
		local ici = murs[carte.Nom]
		local pieds = ici:degager(Vector3.new(p.X, ici:sol(p.X, p.Z, p.Y + 1) or 0, p.Z), Murs.Robot)
		local couchee = epave.Fiche:GetAttribute("Place") :: CFrame?
		local avant = if couchee then couchee.LookVector else Vector3.zAxis
		depart = RobotService.surPieds(carte, CFrame.new(pieds) * CFrame.Angles(0, math.atan2(-avant.X, -avant.Z), 0))
	else
		depart = ordre.Depart or RobotService.depart(carte, ordre.Equipe)
	end
	local k = if epave then 1 else ordre.Taille or 1
	if k > 1 then
		depart += Vector3.new(0, Arachnide.Racine.Hauteur * (k - 1), 0)
		if not mursGeant[carte.Nom] then
			mursGeant[carte.Nom] = Murs.nouveau(carte, Conduite.corps(k), Demolition.fragiles(carte))
		end
	end
	local equipement = if epave then epave.Fiche:GetAttribute("Equipement") :: string? else PreferencesService.robot(joueur)
	local modele, racine = RobotService.fabriquer(`Robot_{joueur.UserId}`, joueur.DisplayName, joueur.UserId, depart, ordre.Equipe, equipement, k)
	CombatService.inscrire(modele, joueur, function() end)
	if epave then
		relever(modele, epave)
	end
	RobotService.placer(modele)
	racine:SetNetworkOwner(joueur)
	suivis[joueur] = { Taille = k, Turbos = if k > 1 then Taille.Geant.Turbos else Modifs.turbos(Modifs.lire(modele:GetAttribute("Equipement"))), Carte = carte, Racine = racine, Depart = depart, Bonne = depart, Quand = os.clock(), Allure = 1, Dash = 0, Doute = nil, Sol = os.clock(), BonneSol = depart }
end

function retirer(joueur: Player)
	local suivi = suivis[joueur]
	suivis[joueur] = nil
	joueur:SetAttribute("Entree", nil)
	if suivi and suivi.Racine.Parent then
		suivi.Racine.Parent:Destroy()
	end
end

-- L'écran du joueur va montrer l'entrée de son robot, qui ne bouge pas en attendant.
local function entrer(joueur: Player)
	local suivi = suivis[joueur]
	if not suivi then
		return
	end
	CombatService.geler(suivi.Racine.Parent :: Model, ENTREE, true)
	joueur:SetAttribute("Entree", true)
	task.delay(ENTREE, function()
		if suivis[joueur] == suivi then
			joueur:SetAttribute("Entree", nil)
		end
	end)
end

-- La scène est finie, ou le joueur n'en veut pas.
local function finirEntree(joueur: Player)
	local suivi = suivis[joueur]
	if suivi and joueur:GetAttribute("Entree") then
		joueur:SetAttribute("Entree", nil)
		CombatService.degeler(suivi.Racine.Parent :: Model)
	end
end

local function ramener(suivi: Suivi, cf: CFrame)
	suivi.Racine.AssemblyLinearVelocity = Vector3.zero
	suivi.Racine.AssemblyAngularVelocity = Vector3.zero
	suivi.Racine.CFrame = cf
	suivi.Bonne = cf
end

local function verifier(joueur: Player, suivi: Suivi)
	local maintenant = os.clock()
	local dt = maintenant - suivi.Quand
	suivi.Quand = maintenant
	if not suivi.Racine:IsDescendantOf(workspace) then
		-- Tombé dans le vide : on en refait un.
		suivis[joueur] = nil
		creer(joueur)
		return
	end
	local modele = suivi.Racine.Parent :: Model
	if modele:GetAttribute("Detruit") then
		return
	end
	-- Un robot blessé doit aller moins vite ; la limite baisse en une seconde, le temps qu'il freine.
	suivi.Allure = math.max(CombatService.allure(modele), suivi.Allure - dt)
	local hauteur = CombatService.hauteur(modele)
	if hauteur > 1 then
		suivi.Allure = math.max(suivi.Allure, 0.85) -- en l'air, les pattes perdues ne freinent plus
	end
	if hauteur < 4 then
		suivi.Sol = maintenant
	end
	local k = suivi.Taille
	local elan = MARGE_DASH * (if k > 1 then Taille.Geant.Elan else 1)
	local marge = MARGE_STUDS
		+ (if CombatService.pousse(modele) then MARGE_COUP else 0)
		+ (if maintenant - suivi.Dash < DUREE_DASH then elan else 0)
		+ (if CapaciteService.traine(modele) then MARGE_TRAINE else 0)
		+ (if #suivi.Carte.Tapis > 0 then Pieges.Tapis.Vitesse * dt else 0)
	local p = suivi.Racine.Position - suivi.Carte.Centre
	local trajet = (suivi.Racine.Position - suivi.Bonne.Position) * Vector3.new(1, 0, 1)
	-- « not (a <= b) » refuse aussi les positions NaN.
	local pieds = p - Vector3.new(0, Arachnide.Racine.Hauteur * k, 0)
	local ici, coeur = murs[suivi.Carte.Nom], DANS_UN_MUR
	if k > 1 then
		ici, coeur = mursGeant[suivi.Carte.Nom], COEUR_GEANT
	end
	if not (p.Y >= BAS and p.Y <= HAUT and Plan.dedans(suivi.Carte, p, MARGE_MUR * k) and ici:libre(pieds, coeur)) then
		-- Dehors, ou dans un mur : retour à la dernière bonne place.
		ramener(suivi, suivi.Bonne)
	elseif trajet.Magnitude > 20 and k == 1 and Pieges.relie(suivi.Carte, suivi.Bonne.Position - suivi.Carte.Centre, p) then
		-- Il a pris un passage dans un mur.
		suivi.Doute = nil
		suivi.Bonne, suivi.BonneSol = suivi.Racine.CFrame, suivi.Racine.CFrame
	elseif not (trajet.Magnitude <= VITESSE * suivi.Allure * dt + marge) then
		local doute = suivi.Doute or maintenant
		if maintenant - suivi.Dash >= suivi.Turbos.Repos + REPOS_DASH and maintenant - doute < ATTENTE_DASH and trajet.Magnitude <= elan + VITESSE * dt + marge then
			-- Il s'est peut-être élancé : l'annonce arrive.
			suivi.Doute, suivi.Quand = doute, maintenant - dt
		else
			suivi.Doute = nil
			ramener(suivi, suivi.Bonne)
		end
	elseif maintenant - suivi.Sol > suivi.Turbos.Vol + VOL_MAX + (if suivi.Carte.Eau then VOL_EAU elseif suivi.Carte.Lune then VOL_LUNE else 0) then
		suivi.Sol = maintenant
		ramener(suivi, suivi.BonneSol)
	else
		suivi.Doute = nil
		suivi.Bonne = suivi.Racine.CFrame
		if hauteur < 1 then
			suivi.BonneSol = suivi.Bonne
		end
	end
end

-- Élan annoncé par le joueur : seulement si le précédent est assez vieux.
local function elancer(suivi: Suivi, vers: Vector3)
	local modele = suivi.Racine.Parent :: Model?
	local maintenant = os.clock()
	local plat = vers * Vector3.new(1, 0, 1)
	-- Une direction NaN est refusée aussi.
	if modele and not modele:GetAttribute("Gele") and maintenant - suivi.Dash >= suivi.Turbos.Repos + REPOS_DASH and plat.Magnitude > 0.1 and plat.Magnitude < 1e3 then
		suivi.Dash = maintenant
		CombatService.elancer(modele, plat.Unit)
	end
end

function RobotService.arbitrer(faire: (Player, boolean) -> Ordre?, retour: (Player) -> boolean)
	arbitre, revient = faire, retour
end

-- Un robot neuf, tout de suite : une partie commence, ou finit.
function RobotService.refaire(joueur: Player)
	local entrait = joueur:GetAttribute("Entree")
	retirer(joueur)
	creer(joueur)
	if entrait then
		entrer(joueur) -- la scène continue avec le robot neuf
	end
end

-- Plus de robot : il regarde, dans le public.
function RobotService.retirer(joueur: Player)
	retirer(joueur)
	PiloteService.rentrer(joueur)
end

-- Place au sol de cette carte (vue de son centre), à la hauteur d'un robot.
function RobotService.surPieds(carte: Plan.Carte, place: CFrame): CFrame
	return place + carte.Centre + Vector3.new(0, Arachnide.Racine.Hauteur, 0)
end

-- Le pilote à pied remonte dans l'épave la plus proche. La sienne attend un peu (Combat.Carcasse.Sienne).
local function monter(joueur: Player)
	local moi = PiloteService.debout(joueur)
	local sauf = if PiloteService.sienne(joueur) then nil else `Robot_{joueur.UserId}`
	local epave = if moi then MembreService.autour(moi, Combat.Carcasse.Portee, "Epave", sauf) else nil
	if epave then
		retirer(joueur) -- ce qui restait de son robot
		creer(joueur, epave)
	end
end

function RobotService.robotDe(joueur: Player): Model?
	local suivi = suivis[joueur]
	return if suivi then suivi.Racine.Parent :: Model? else nil
end

function RobotService.demarrer()
	for nom, carte in Liste.Cartes do
		murs[nom] = Murs.nouveau(carte)
	end
	dossier = Instance.new("Folder")
	dossier.Name = "Robots"
	dossier.Parent = workspace

	local elan = Instance.new("RemoteEvent")
	elan.Name = "Dash"
	elan.OnServerEvent:Connect(function(joueur: Player, vers: any)
		local suivi = suivis[joueur]
		if suivi and typeof(vers) == "Vector3" then
			elancer(suivi, vers)
		end
	end)
	elan.Parent = ReplicatedStorage
	local entree = Instance.new("RemoteEvent")
	entree.Name = "Entree"
	entree.OnServerEvent:Connect(finirEntree)
	entree.Parent = ReplicatedStorage
	local carcasse = Instance.new("RemoteEvent")
	carcasse.Name = "Carcasse"
	carcasse.OnServerEvent:Connect(monter)
	carcasse.Parent = ReplicatedStorage

	-- Un robot neuf dans chaque arène, aucun dans le hangar.
	CarteService.surChangement(function(joueur)
		PiloteService.oublier(joueur) -- il est déjà à sa place sur la nouvelle carte
		retirer(joueur)
		creer(joueur)
		entrer(joueur)
	end)
	Players.PlayerRemoving:Connect(retirer)
	-- Robot détruit : son pilote en sort.
	CombatService.surDestruction(function(modele, auteur, fin)
		local retour = revient
		for joueur, suivi in suivis do
			if suivi.Racine.Parent == modele then
				if not PiloteService.sortir(joueur, suivi.Racine.CFrame, not retour or retour(joueur), auteur, fin, suivi.Taille) then
					-- Pas de personnage en ce moment : le robot neuf vient tout seul.
					task.delay(Pilote.Retour, function()
						if suivis[joueur] == suivi then
							RobotService.refaire(joueur)
						end
					end)
				end
				break
			end
		end
	end)
	PiloteService.surFin(function(joueur)
		RobotService.refaire(joueur)
		PiloteService.rentrer(joueur) -- pas de robot pour lui : il regarde, dans le public
	end)
	task.spawn(function()
		while true do
			task.wait(CONTROLE)
			for joueur, suivi in table.clone(suivis) do
				verifier(joueur, suivi)
			end
		end
	end)
end

return RobotService
