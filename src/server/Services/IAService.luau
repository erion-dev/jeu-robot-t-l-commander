--!strict
-- Robots IA : mêmes robots, mêmes règles que les joueurs. Le serveur les conduit lui-même.
-- Combat libre : un par arène ; il ne vient que si un joueur qui y est l'invoque (événement Invoquer, niveau 1 à 4, 0 pour le
-- retirer) et ne revient pas tout seul. L'attribut `Niveau_<carte>` de l'événement dit aux écrans lequel est là.
-- Partie : PartieService en crée autant qu'il lui faut (`creer`), dans un camp ou seuls contre tous, et leur dit où aller (`guider`).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Robots = ReplicatedStorage.Shared.Robots
local Arachnide = require(Robots.Arachnide)
local Capacites = require(Robots.Capacites)
local Cerveau = require(Robots.Cerveau)
local Armes = require(Robots.Armes)
local Combat = require(Robots.Combat)
local Conduite = require(Robots.Conduite)
local Difficultes = require(Robots.Difficultes)
local Membre = require(Robots.Membre)
local Modifs = require(Robots.Modifs)
local Prise, ASSIS = require(Robots.Pilote).Prise, require(Robots.Pilote).Assis
local Equilibre = require(Robots.Equilibre)
local Taille = require(Robots.Taille)
local Turbo = require(Robots.Turbo)
local Demolition = require(ReplicatedStorage.Shared.Cartes.Demolition)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Murs = require(ReplicatedStorage.Shared.Cartes.Murs)
local Pieges = require(ReplicatedStorage.Shared.Cartes.Pieges)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local Relief = require(ReplicatedStorage.Shared.Cartes.Relief)
local CarteService = require(script.Parent.CarteService)
local CapaciteService = require(script.Parent.CapaciteService)
local CombatService = require(script.Parent.CombatService)
local DemolitionService = require(script.Parent.DemolitionService)
local MembreService = require(script.Parent.MembreService)
local EmoteService = require(script.Parent.EmoteService)
local PiloteService = require(script.Parent.PiloteService)
local RobotService = require(script.Parent.RobotService)

local IAService = {}

local DELAI = 1 -- secondes entre deux demandes d'un joueur
local PORTEE = 80
local RAMASSE = 9 -- studs : il ramasse une arme qui traîne aussi près, si personne n'est à moins de 18 studs
local ENVOI = 0.1
local SEUL = 20 -- secondes dans une arène vide avant de disparaître
local CHEMIN = 0.8 -- secondes entre deux calculs de chemin
local CHOIX = 1.2 -- secondes entre deux choix d'adversaire
local PARTAGE = 14 -- un adversaire déjà pris par un autre robot IA paraît plus loin d'autant
local FETE = 4 -- secondes où un robot IA fête sa victoire, le temps que le pilote éjecté s'éloigne
local FETES = { "Victoire", "Muscles", "Danse", "Toupie" }
local PROIE = 14 -- studs : un adversaire plus près que ça passe avant le pilote qu'il a fait sortir de son robot
local TRAQUE = 120 -- pour le tuer, il quitte la zone où on l'envoie s'il est à moins de cette distance
local NOIR = 2.2 -- pendant une panne de courant, il vise bien moins juste
local TIR = 5 -- secondes au plus entre deux salves quand il le poursuit
local CHASSE = 45 -- studs : jusqu'où il va chercher un pilote à pied, quand il n'a personne à combattre
local DEVANT, COTE = 8, 3.3 -- place qu'il lui faut devant lui, et de chaque côté

type Pilote = {
	Cible: Model?, -- son adversaire du moment
	Choix: number, -- quand il en choisira un autre
	Fini: (() -> ())?, -- partie : appelé quand il est détruit, à la place de sa disparition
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
	Capacite: number, -- prochain moment où il pense à sa capacité
	Jet: number, -- lance ce qu'il porte à partir de ce moment
	Remet: number, -- ou se remet la patte qu'il porte
	Porte: boolean,
	Ramasse: number, -- prochain regard aux armes par terre
	Dessus: boolean, -- sa cible vole au-dessus de lui
	Vise: Vector2, -- écart de visée du rayon continu
	ViseVitre: boolean, -- pour cette salve, il vise le pilote derrière sa vitre
	Fete: number, -- il vient de gagner : il fête ça jusqu'à cet instant, s'il n'a plus personne à combattre
}

local pilotes: { [string]: Pilote } = {} -- par nom de robot
local guide: ((Model, Vector3) -> Vector3?)? = nil -- où ce robot doit aller avant tout ; nil : il se bat comme il veut
local occupe: ((string) -> boolean)? = nil -- une partie se joue-t-elle sur cette carte ?
local champs: { [string]: { Champ: Relief.Champ?, Quand: number } } = {} -- chemins déjà calculés, partagés
local calcule = false -- un seul calcul de chemin par image
local GARDER = 3 -- secondes où un chemin peut encore servir à un autre
local reliefs: { [string]: any } = {} -- où l'on peut marcher, calculé au démarrage
local ouvertures: { { Carte: string, Place: Vector3, Loin: number } } = {} -- décor cassé : là où il faut regarder de nouveau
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
	if p then
		if nom == `IA_{p.Carte.Nom}` then
			evenement:SetAttribute(`Niveau_{p.Carte.Nom}`, 0)
		end
		p.Modele:Destroy()
	end
end

-- Robot d'une partie : `Nom` le distingue sur sa carte. Sans options : celui qu'un joueur invoque.
export type Options = { Nom: string, Titre: string, Equipe: number?, Depart: CFrame?, Fini: (() -> ())? }

function IAService.creer(carte: Plan.Carte, numeroNiveau: number, options: Options?): Model
	local nom = `IA_{carte.Nom}` .. (if options then `_{options.Nom}` else "")
	retirer(nom)
	local niveau = Difficultes[numeroNiveau]
	local equipe = if options then options.Equipe else nil
	local depart = if options and options.Depart then options.Depart else RobotService.depart(carte, equipe)
	local modele, racine = RobotService.fabriquer(nom, if options then options.Titre else `Robot IA ({niveau.Nom})`, 0, depart, equipe, Modifs.ecrire(Modifs.hasard(niveau.Modifs, alea)))
	CombatService.inscrire(modele, nil, function()
		-- Détruit : la place est libre, au joueur d'en invoquer un autre. Dans une partie, c'est elle qui décide.
		local p = pilotes[nom]
		if p and p.Modele == modele then
			retirer(nom)
			if p.Fini then
				p.Fini()
			end
		end
	end, function(poussee, haut, traine)
		local p = pilotes[nom]
		if p and p.Modele == modele then
			Conduite.pousser(p.Conduite, poussee)
			if traine then
				Conduite.trainer(p.Conduite, traine, haut)
			elseif haut then
				Turbo.rebondir(p.Conduite.Turbo, haut)
			end
		end
	end, niveau.Force)
	RobotService.placer(modele)
	racine:SetNetworkOwner(nil)
	local conduite = Conduite.nouvelle(racine)
	pilotes[nom] = {
		Cible = nil,
		Choix = 0,
		Fini = if options then options.Fini else nil,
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
		Capacite = os.clock() + 3 + 4 * alea(),
		Jet = 0,
		Remet = math.huge,
		Porte = false,
		Ramasse = 0,
		Dessus = false,
		Vise = Vector2.zero,
		ViseVitre = false,
		Fete = 0,
	}
	if not options then
		evenement:SetAttribute(`Niveau_{carte.Nom}`, numeroNiveau)
	end
	return modele
end

function IAService.retirer(modele: string)
	retirer(modele)
end

-- Plus aucun robot IA sur cette carte.
function IAService.vider(carte: Plan.Carte)
	for nom, p in table.clone(pilotes) do
		if p.Carte == carte then
			retirer(nom)
		end
	end
end

-- `vers` : où un robot IA doit aller avant tout (zone à tenir, ou à rejoindre) ; `partie` : cette carte est-elle prise ?
function IAService.guider(vers: (Model, Vector3) -> Vector3?, partie: (string) -> boolean)
	guide, occupe = vers, partie
end

-- Peut-il avancer par là ? Trois rayons à la hauteur de son corps : ce qu'il enjambe passe dessous.
local function libre(p: Pilote, vers: Vector3): boolean
	local devant = p.Racine.Position - p.Carte.Centre - Vector3.new(0, Arachnide.Racine.Hauteur, 0)
	if #p.Carte.Laves > 0 and not Pieges.lave(p.Carte, devant) and (Pieges.lave(p.Carte, devant + vers * 5) or Pieges.lave(p.Carte, devant + vers * 9)) then
		return false -- la lave : il en fait le tour
	end
	local cote = Vector3.new(-vers.Z, 0, vers.X) * COTE
	for i = -1, 1 do
		if workspace:Raycast(p.Racine.Position + cote * i, vers * DEVANT, rayon) then
			return false
		end
	end
	return true
end

local function adversaire(p: Pilote): BasePart?
	local avant = p.Cible
	if avant and os.clock() < p.Choix and avant:IsDescendantOf(workspace) and CombatService.vivant(avant) then
		return avant.PrimaryPart
	end
	-- Combien de robots IA s'occupent déjà de chacun : ils ne vont pas tous sur le même.
	local pris: { [Model]: number } = {}
	for _, autre in pilotes do
		if autre ~= p and autre.Cible then
			pris[autre.Cible] = (pris[autre.Cible] or 0) + 1
		end
	end
	local choix: Model?, record = nil, math.huge
	local dossier = workspace:FindFirstChild("Robots")
	for _, x in if dossier then dossier:GetChildren() else {} do
		local modele = x :: Model
		local r = modele.PrimaryPart
		if r and modele ~= p.Modele and modele:GetAttribute("Carte") == p.Carte.Nom and not CombatService.allies(p.Modele, modele) and CombatService.vivant(modele) then
			local d = (r.Position - p.Racine.Position).Magnitude + PARTAGE * (pris[modele] or 0) - (if modele == avant then 8 else 0)
			if d < record then
				choix, record = modele, d
			end
		end
	end
	p.Cible, p.Choix = choix, os.clock() + CHOIX * (0.8 + 0.4 * alea())
	return if choix then choix.PrimaryPart else nil
end

-- Qui il attaque : un adversaire tout près, sinon le pilote qu'il a fait sortir de son robot (vrai), qui n'en aura un neuf qu'une fois
-- tué, sinon l'adversaire le plus proche. Il lui laisse d'abord le temps de sa petite fête pour s'éloigner.
local function cible(p: Pilote): (BasePart?, boolean)
	local robot = adversaire(p)
	local proie = if os.clock() >= p.Fete then PiloteService.proie(p.Modele) else nil
	if proie and not (robot and (robot.Position - p.Racine.Position).Magnitude < PROIE) then
		return proie, true
	end
	return robot, false
end

-- Chemin vers ce point, calculé une fois pour tous ceux qui y vont. nil : pas encore.
local function chemin(p: Pilote, relief: any, but: Vector3, moi: Vector3): Relief.Champ?
	if not relief:proche(moi) then
		return p.Champ -- en l'air, au-dessus d'un mur : il garde celui qu'il avait
	end
	local maintenant = os.clock()
	-- De loin, un chemin vers ses environs suffit : il sert plus longtemps.
	local grain = if (but - moi).Magnitude > 90 then 16 else 4
	local cle = `{p.Carte.Nom} {grain} {math.round(but.X / grain)} {math.round(but.Z / grain)}`
	local x = champs[cle]
	if not x or not relief:suivant(x.Champ or {}, moi) then
		if calcule then
			return p.Champ
		end
		calcule = true
		for vieux, y in table.clone(champs) do
			if maintenant - y.Quand > GARDER then
				champs[vieux] = nil
			end
		end
		x = { Champ = relief:champ(but, moi), Quand = maintenant }
		champs[cle] = x
	end
	x.Quand = maintenant
	p.ChampQuand = maintenant
	return x.Champ
end

local function dasher(p: Pilote, vers: Vector3): boolean
	if not Conduite.dash(p.Conduite, p.Racine, vers, lieux[p.Carte.Nom]) then
		return false
	end
	CombatService.elancer(p.Modele, vers)
	return true
end

-- Un pilote à pied est à portée : la pince se tend vers lui.
local function attraper(p: Pilote, moi: Vector3, pieton: Vector3?)
	local maintenant = os.clock()
	if pieton and (pieton - moi).Magnitude < Prise.Portee and maintenant >= p.Prise then
		local a = pieton - moi
		p.Lacet = math.atan2(-a.X, -a.Z)
		p.Modele:SetAttribute("ViseeLacet", p.Lacet % (2 * math.pi))
		p.Envoi, p.Tend = maintenant + 0.5, maintenant + 0.5
		p.Prise = maintenant + 1.5 + p.Niveau.Prise * 0.3 * alea()
	end
	CombatService.tendre(p.Modele, maintenant < p.Tend)
end

-- Quelqu'un dans sa pince : il le balade de tous les côtés, puis le lance. Faux s'il ne tient personne.
local function secouer(p: Pilote, dt: number): boolean
	if not PiloteService.captif(p.Modele) then
		return false
	end
	local maintenant = os.clock()
	if not p.Porte then
		p.Jet = maintenant + 1.6 + 1.8 * alea()
	end
	p.Porte, p.Tend = true, 0
	p.Lacet += 3.4 * dt
	p.Site = 0.35 + 0.75 * math.sin(maintenant * 5)
	if maintenant >= p.Envoi then
		p.Envoi = maintenant + ENVOI
		p.Modele:SetAttribute("ViseeLacet", p.Lacet % (2 * math.pi))
		p.Modele:SetAttribute("ViseeSite", p.Site)
	end
	CombatService.tendre(p.Modele, false)
	if maintenant >= p.Jet then
		CombatService.jeter(p.Modele, Combat.direction(p.Lacet, 0.5))
	end
	return true
end

-- Il se sert de ce que son robot est seul à savoir faire : le filet et le harpon de loin, la carapace quand on l'attaque.
local function utiliser(p: Pilote, but: BasePart, vers: Vector3, reste: number, distance: number, direct: boolean, choc: number)
	local maintenant = os.clock()
	local n = p.Niveau
	if maintenant < p.Capacite then
		return
	end
	p.Capacite = maintenant + 0.35
	local modele = p.Modele
	local genre = Capacites.de(Modifs.lire(modele:GetAttribute("Equipement")))
	if modele:GetAttribute("Carapace") then
		-- Fermé : il s'ouvre dès qu'il a de quoi rendre et quelqu'un à qui le rendre.
		if distance < Capacites.Carapace.Souffle - 2 and CapaciteService.stocke(modele) > 26 then
			CapaciteService.lancer(modele, p.Lacet, 0)
		end
		return
	elseif not CapaciteService.pret(modele) or maintenant < p.Garde and genre ~= "Carapace" then
		return
	end
	local cible = but.Parent :: Instance
	if genre == "Carapace" then
		local vise = cible:GetAttribute("Canon")
		local menace = maintenant - choc < 0.6 or (distance < 45 and (vise == "Tir" or vise == "Chauffe") and direct)
		if menace and distance < 45 and hasard:NextNumber() < n.Capacite then
			CapaciteService.lancer(modele, p.Lacet, 0)
		end
	elseif direct and math.abs(reste) < 0.2 and not cible:GetAttribute("Carapace") and not modele:GetAttribute("Prise") then
		local filet = genre == "Filet"
		if distance > (if filet then 11 else 17) and distance < (if filet then 46 else 44) and hasard:NextNumber() < n.Capacite then
			-- Il vise là où sa cible va être.
			local temps = vers.Magnitude / (if filet then Capacites.Filet.Vitesse else Capacites.Harpon.Vitesse)
			local v = but.AssemblyLinearVelocity * Vector3.new(1, 0, 1) * temps * (0.6 + 0.4 * n.Capacite)
			local la = vers + v
			local ecart = Vector2.new(hasard:NextNumber() * 2 - 1, hasard:NextNumber() * 2 - 1) * n.Erreur * 0.7
			CapaciteService.lancer(modele, math.atan2(-la.X, -la.Z) + ecart.X, math.atan2(la.Y, math.max((la * Vector3.new(1, 0, 1)).Magnitude, 0.1)) + ecart.Y * 0.3)
		end
	end
end

local function penser(p: Pilote, dt: number)
	local maintenant = os.clock()
	local n = p.Niveau
	local erreur = n.Erreur * (if Pieges.noir(p.Carte, workspace:GetServerTimeNow()) > 0.5 then NOIR else 1)
	local but, traque = cible(p)
	local moi = p.Racine.Position
	local centre = p.Carte.Centre
	-- Où il va pour l'attaquer : sur lui, ou au pied d'un géant.
	local k = if but and not traque then Taille.de(but.Parent) else 1
	local place = if but then but.Position else Vector3.zero
	if but and k > 1 then
		local _, pied = Equilibre.plusProche(but.CFrame, Equilibre.etat((but.Parent :: Instance):GetAttribute("Pattes") :: string?).Absentes, moi, k)
		place = pied - Vector3.new(0, Arachnide.Racine.Hauteur * (k - 1), 0)
	end
	local voulu: Vector3 = Cerveau.decider(p.Cerveau, moi - centre, if but then place - centre else nil, maintenant, alea, p.Carte.Bord)
	local relief = reliefs[p.Carte.Nom]
	local direct = true
	-- La partie l'envoie quelque part (rejoindre la zone) : il y va, et se bat en chemin avec ceux qui sont à portée.
	local envoi: Vector3? = nil
	if guide and not (traque and but and (but.Position - moi).Magnitude < TRAQUE) then
		envoi = guide(p.Modele, moi)
	end
	local vers3 = envoi or (if but then place else nil)
	if traque and but and not envoi then
		-- Après un pilote à pied : droit sur lui, sans reculer ni tourner autour, à pleine vitesse même pour le plus lent.
		local ecart = (but.Position - moi) * Vector3.new(1, 0, 1)
		voulu = if ecart.Magnitude > 4 then ecart.Unit else Vector3.zero
	elseif envoi then
		local ecart = (envoi - moi) * Vector3.new(1, 0, 1)
		voulu = if ecart.Magnitude > 2 then ecart.Unit else Vector3.zero
	end
	if vers3 and (vers3 - moi).Magnitude > (if envoi then 3 else 11) then
		direct = not relief or relief:degage(moi - centre, vers3 - centre)
		if direct then
			voulu = Cerveau.contourner(p.Cerveau, voulu, function(vers)
				return libre(p, vers)
			end)
		else
			-- Un obstacle entre eux : il passe par où l'on peut passer.
			if maintenant - p.ChampQuand > CHEMIN then
				p.Champ = chemin(p, relief, vers3 - centre, moi - centre)
			end
			voulu = (if p.Champ then Cerveau.rejoindre(relief, p.Champ, moi - centre, vers3 - centre) else nil) or voulu
		end
	end
	-- Personne à combattre : il va voir le pilote qui marche par là, sans se presser.
	local pieton = if not but and not envoi and n.Modifs > 0 then PiloteService.proche(p.Carte.Nom, moi, CHASSE) else nil
	if pieton and (not relief or relief:degage(moi - centre, pieton - centre)) then
		local ecart = (pieton - moi) * Vector3.new(1, 0, 1)
		voulu = if ecart.Magnitude > 5 then ecart.Unit * 0.75 else Vector3.zero
	end
	local fete = not but and not envoi and maintenant < p.Fete
	if fete then
		voulu = Vector3.zero
	end
	voulu = (voulu :: Vector3) * (if traque then 1 else n.Allure)
	local vole = false
	if but then
		local ecart = (place - moi) * Vector3.new(1, 0, 1)
		local loin = ecart.Magnitude
		if p.Conduite.Turbo.Air then
			-- Il vole jusqu'au-dessus de sa cible, assez haut pour l'écraser, puis coupe les turbos.
			local hauteur = moi.Y - Arachnide.Racine.Hauteur
			vole = loin > 3 or (hauteur < Combat.ChuteMin / (if p.Carte.Eau then Combat.ChuteEau elseif p.Carte.Lune then Combat.ChuteLune else 1) + 1.5 and p.Conduite.Turbo.VY > 0)
			voulu = if loin > 3 then ecart.Unit else Vector3.zero
		elseif envoi then
			-- Pressé : il s'élance vers là où on l'envoie, seulement s'il est loin.
			if maintenant >= p.Dash and direct and (envoi - moi).Magnitude > 24 and voulu.Magnitude > 0.5 and dasher(p, voulu.Unit) then
				p.Dash = maintenant + math.max(n.Dash * (0.8 + 0.4 * alea()), p.Conduite.Turbo.Reglage.Repos)
			end
		elseif maintenant >= p.Saut and loin > 8 and loin < 26 and maintenant >= p.Tend then
			if Conduite.sauter(p.Conduite, p.Racine) then
				p.Saut = maintenant + n.Saut * (0.8 + 0.4 * alea())
			end
		elseif maintenant >= p.Dash and loin > 12 and loin < 40 and voulu.Magnitude > 0.5 then
			-- Assez près et rien entre eux, il fonce droit sur sa cible pour la percuter.
			local vers = if loin < 20 and direct then ecart.Unit else voulu.Unit
			if dasher(p, vers) then
				p.Dash = maintenant + math.max(n.Dash * (0.8 + 0.4 * alea()), p.Conduite.Turbo.Reglage.Repos)
			end
		end
	end
	if #p.Carte.Laves > 0 and not p.Conduite.Turbo.Air then
		voulu = Pieges.bord(p.Carte, moi - centre - Vector3.new(0, Arachnide.Racine.Hauteur, 0), voulu) or voulu -- ça brûle : dehors
	end
	if (p.Carte.Train or #p.Carte.Presses + #p.Carte.Eclairs > 0) and n.Allure >= 1 and not p.Conduite.Turbo.Air then
		voulu = Pieges.ecart(p.Carte, moi - centre, voulu, workspace:GetServerTimeNow()) or voulu -- train, presse, foudre : pas le robot le plus facile
	end
	-- Loin de là où il va, il court comme un joueur ; pas le plus facile. Une fois parti, il court jusqu'à être tout près.
	local reste = if vers3 then ((vers3 - moi) * Vector3.new(1, 0, 1)).Magnitude else 0
	local court = if traque then reste > 7 else n.Allure >= 1 and reste > (if p.Conduite.Court then 16 else 26)
	Conduite.avancer(p.Conduite, p.Racine, voulu, dt, lieux[p.Carte.Nom], vole, court)
	if p.Modele:GetAttribute("Etourdi") or p.Modele:GetAttribute("Gele") then
		return -- sonné (son bouclier vient de se briser), ou la partie n'a pas commencé
	elseif CombatService.vivant(p.Modele) and secouer(p, dt) then
		return
	elseif not but then
		if fete and p.Fete - maintenant < FETE - 0.7 and not p.Modele:GetAttribute("Emote") then
			EmoteService.jouer(p.Modele, FETES[math.floor(alea() * #FETES) + 1])
		elseif not fete then
			attraper(p, moi, pieton)
		end
		return
	end

	-- La tourelle suit la cible à vitesse limitée.
	local bouche = Combat.tourelle(moi)
	local vitre = if but.Parent then but.Parent:GetAttribute("Vitre") :: number? else nil -- nil : pas de pilote là-dedans
	local vers = (if p.ViseVitre and vitre then but.CFrame * (ASSIS * k) else but.Position + Vector3.new(0, 1, 0)) - bouche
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
	local ecart = place - moi
	local dessus = ecart.Y > 4 and Vector3.new(ecart.X, 0, ecart.Z).Magnitude < 8
	if dessus and not p.Dessus and alea() < n.Garde then
		p.Garde = maintenant + 1.6
		p.Coup = math.max(p.Coup, p.Garde)
	end
	p.Dessus = dessus
	CombatService.bloquer(p.Modele, maintenant < p.Garde)

	local distance = (place - moi).Magnitude
	-- Pince tendue un moment ; il la garde fermée tant qu'il tient, puis montre un peu sa prise.
	local tient, porte = CombatService.occupe(p.Modele)
	local objet = MembreService.porte(p.Modele)
	local arme = if objet then Armes.Liste[objet.Genre] else nil
	if porte and not p.Porte then
		-- Une vraie arme, il s'en sert longtemps ; une patte, il la lance vite.
		p.Jet = maintenant + (if arme and arme.Special then 14 + 12 * alea() else 3 + 4 * alea())
		p.Remet = if alea() < 0.3 + n.Garde * 0.7 then maintenant + 0.7 + alea() else math.huge
	end
	p.Porte = porte
	if porte and maintenant >= p.Remet then
		p.Remet = math.huge
		CombatService.remettre(p.Modele) -- sans effet s'il a toutes ses pattes ou porte autre chose
	end
	if not porte and not tient and distance > 18 and maintenant >= p.Ramasse then
		p.Ramasse = maintenant + 0.5
		if n.Modifs > 0 and alea() < 0.4 then
			attraper(p, moi, PiloteService.proche(p.Carte.Nom, moi, Prise.Portee))
		end
		for _, place in MembreService.armes(p.Carte) do
			local a = (place - moi) * Vector3.new(1, 0, 1)
			if a.Magnitude < RAMASSE then
				p.Modele:SetAttribute("ViseeLacet", math.atan2(-a.X, -a.Z) % (2 * math.pi))
				p.Envoi, p.Tend = maintenant + 0.4, maintenant + 0.4
				break
			end
		end
	end
	if tient then
		p.Tend = maintenant + 1
		-- Il arrache parfois d'un coup, en s'élançant en arrière.
		local recul = (moi - but.Position) * Vector3.new(1, 0, 1)
		if maintenant >= p.Dash and alea() < 2 * dt and recul.Magnitude > 1 and dasher(p, recul.Unit) then
			p.Dash = maintenant + math.max(n.Dash * (0.8 + 0.4 * alea()), p.Conduite.Turbo.Reglage.Repos)
		end
	elseif porte then
		p.Tend = 0
	end
	CombatService.tendre(p.Modele, maintenant < p.Tend)
	local chaud = p.Modele:GetAttribute("Surchauffe") == true -- ni coup ni laser : une ouverture pour l'adversaire
	if maintenant < p.Tend then
		p.Coup = math.max(p.Coup, p.Tend + 0.3)
	elseif porte and distance > 13 and distance < 45 and maintenant >= p.Jet and maintenant >= p.Garde then
		local ecart2 = Vector3.new(alea() - 0.5, alea() - 0.5, alea() - 0.5) * erreur * distance
		CombatService.jeter(p.Modele, Membre.viser(moi + Vector3.new(0, 3.2, 0), but.Position + Vector3.new(0, 1, 0) + ecart2))
	elseif not porte and distance < 15 and maintenant >= p.Prise and maintenant >= p.Garde then
		p.Prise = maintenant + n.Prise * (if vitre == 0 then 0.4 else 0.8 + 0.5 * alea()) -- un pilote à découvert : il insiste
		p.Tend = maintenant + 1.4
	elseif distance < (if arme then arme.Portee else Combat.PorteeCoup) - 1 and maintenant >= p.Coup and not chaud then
		p.Coup = maintenant + math.max(n.Coup * (0.7 + 0.6 * alea()), Combat.RechargeCoup)
		local tirage = alea()
		local zone = if tirage < n.ViseTete then "Tete" elseif tirage < n.ViseTete + 0.25 then "Corps" else "Patte"
		if vitre and alea() < n.ViseTete * (if vitre == 0 then 1 else 0.5) then
			zone = "Vitre"
		end
		local coup, loin = place - moi, if k > 1 then Taille.ecart(moi, 1, but.Position, k, Arachnide.Racine.Hauteur).Magnitude else distance
		CombatService.frapper(p.Modele, math.atan2(-coup.X, -coup.Z), Combat.site(zone, loin, k))
	end
	utiliser(p, but, vers, reste, distance, direct, choc)
	local ferme = but.Parent ~= nil and but.Parent:GetAttribute("Carapace") == true -- tirer dans une carapace, c'est se tirer dessus
	if maintenant >= p.Tir and not chaud and not (ferme and n.Capacite > 0.5) and math.abs(reste) < 0.15 and vers.Magnitude < PORTEE then
		if workspace:Raycast(bouche, vers, rayon) == nil then
			p.Tir = maintenant + math.max((if traque then math.min(n.Tir, TIR) else n.Tir) * (0.8 + 0.4 * alea()), Modifs.canon(Modifs.lire(p.Modele:GetAttribute("Equipement"))).Recharge + 2.5)
			p.ViseVitre = vitre ~= nil and alea() < n.ViseTete * 0.7
			p.Vise = Vector2.new(alea() * 2 - 1, alea() * 2 - 1) * erreur * 0.6
			CombatService.chauffer(p.Modele, if alea() < 0.6 then "Rafale" else "Continu")
		else
			p.Tir = maintenant + 0.3
		end
	end
	local mode = CombatService.salve(p.Modele)
	if mode then
		numero += 1
		local ecart = if mode == "Continu" then p.Vise else Vector2.new(alea() * 2 - 1, alea() * 2 - 1) * erreur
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
		if #carte.Departs == 0 or (occupe and occupe(carte.Nom)) then
			return
		elseif niveau == 0 then
			retirer(`IA_{carte.Nom}`)
		elseif typeof(niveau) == "number" and Difficultes[niveau] then
			IAService.creer(carte, niveau)
		end
	end)
	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur] = nil
	end)
	evenement.Parent = ReplicatedStorage
	CombatService.surDestruction(function(_, auteur)
		local p = if auteur then pilotes[auteur.Name] else nil
		if p and p.Modele == auteur then
			p.Fete = os.clock() + FETE
		end
	end)
	task.spawn(function()
		-- Un peu à chaque image, en commençant par les arènes où il y a du monde.
		local reste = table.clone(Liste.Ordre)
		while #reste > 0 do
			table.sort(reste, function(a, b)
				return CarteService.presents(a) < CarteService.presents(b)
			end)
			local carte = Liste.Cartes[table.remove(reste) :: string]
			if #carte.Departs > 0 then
				local relief = Relief.nouveau(carte)
				relief:explorer(carte.Departs[1].Position, nil, nil, nil, function()
					task.wait()
				end)
				relief:garder()
				reliefs[carte.Nom] = relief
			end
		end
	end)
	DemolitionService.surChangement(function(carte, numeros)
		if numeros then
			for _, i in numeros do
				local e = Demolition.elements(carte)[i]
				table.insert(ouvertures, { Carte = carte.Nom, Place = e.Centre, Loin = e.Loin })
			end
		elseif reliefs[carte.Nom] then
			for i = #ouvertures, 1, -1 do
				if ouvertures[i].Carte == carte.Nom then
					table.remove(ouvertures, i)
				end
			end
			reliefs[carte.Nom]:reprendre()
			table.clear(champs)
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		calcule = false
		-- Un seul à la fois : c'est long, et personne n'est pressé.
		local x = table.remove(ouvertures, 1)
		if x and reliefs[x.Carte] then
			reliefs[x.Carte]:rouvrir(x.Place, x.Loin)
		end
		for nom, p in table.clone(pilotes) do
			if CarteService.presents(p.Carte.Nom) > 0 then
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
