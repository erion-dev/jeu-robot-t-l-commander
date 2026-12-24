--!strict
-- Parties : duel, équipes, battle royale, roi de la zone, chacun pour soi, combat de boss, survie (règles dans Shared/Modes). Lancées par le vote du serveur
-- (VoteService). Tous ceux qui sont dans l'arène jouent, dès qu'ils arrivent si le mode le permet ; les autres regardent. Des robots IA ne
-- prennent les places vides que si le vote l'a voulu (Niveau, 0 : sans). Le serveur décide seul des camps, des points et du gagnant.
-- Les écrans lisent la fiche ReplicatedStorage.Parties.<carte>, qui n'a pas de `Mode` quand rien ne se joue :
--   Mode, Etat (Attente, Compte, Jeu, Pause, Fin), Fin (heure du serveur où cet état finit), Niveau, Meneur (le premier arrivé), Joueurs (combien),
--   Manque (personne contre qui jouer),
--   Manche (ou vague), Score1, Score2, Titre1, Titre2, Vivants, Total, Depuis (heure du début du jeu),
--   Premier et PremierPoints (chacun pour soi : le meilleur), Tient (roi de la zone : 0 personne, 1, 2, 3 disputée),
--   ZoneCentre, ZoneRayon, ZoneFinale (battle royale), Gagnant (camp, ou nom de robot ; vide : égalité), GagnantTitre,
--   Boss (nom du robot géant), BossTitre, Debout (ses adversaires qui ont un robot), But (combat de boss : destructions qu'il lui faut),
--   Camp_<id>, Points_<id>, Rang_<id> (chaque joueur).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modes = require(ReplicatedStorage.Shared.Modes)
local Liste = require(ReplicatedStorage.Shared.Cartes.Liste)
local Plan = require(ReplicatedStorage.Shared.Cartes.Plan)
local Taille = require(ReplicatedStorage.Shared.Robots.Taille)
local CarteService = require(script.Parent.CarteService)
local CombatService = require(script.Parent.CombatService)
local DemolitionService = require(script.Parent.DemolitionService)
local IAService = require(script.Parent.IAService)
local MembreService = require(script.Parent.MembreService)
local PiloteService = require(script.Parent.PiloteService)
local RobotService = require(script.Parent.RobotService)

local PartieService = {}

local PAS = 0.1 -- secondes entre deux regards sur les parties
local DELAI = 0.6 -- entre deux demandes d'un joueur
local SEUL = 3 -- attente quand tout le serveur est déjà là, ou quand le premier n'arrive qu'à la fin
local VIDE = 25 -- secondes de plus si personne n'est encore venu
local NORMAL = 2 -- niveau des vagues de la survie, si le vote ne voulait pas de robots
local ENTREES = 20 -- secondes au plus à attendre ceux qui regardent leur robot entrer : d'autres peuvent arriver sans arrêt
local USURE = 0.5 -- secondes entre deux dégâts hors de la zone
local ARMES = { Debut = 5, Delai = 11, Maximum = 7 } -- battle royale : beaucoup d'armes
local PRUDENCE = 34 -- battle royale : un robot IA n'attaque que ceux qui sont plus près ; sinon il cherche une arme
local RETOUR_ROBOT = 1 -- un robot IA détruit revient un peu après son épave

type Place = {
	Nom: string, -- nom du robot
	Titre: string,
	Joueur: Player?,
	Camp: number,
	Points: number,
	Vivant: boolean,
	Mort: number, -- rang de sa destruction : le dernier détruit finit le mieux classé
	Depart: CFrame?, -- pour le début d'une manche
	Niveau: number,
}
type Partie = {
	Carte: Plan.Carte,
	Mode: Modes.Mode,
	Niveau: number,
	Meneur: Player?,
	Complet: boolean, -- tout le serveur est là
	Desert: number?, -- plus d'adversaire depuis cet instant
	Partis: { [Player]: boolean }, -- une seule vie : qui s'en va ne revient pas avec une autre
	Etat: "Attente" | "Compte" | "Jeu" | "Pause" | "Fin",
	Fin: number, -- de cet état
	Debut: number, -- du jeu : manche, vague ou partie
	Places: { Place },
	Scores: { number },
	Manche: number,
	Morts: number,
	Usure: number,
	Arme: number,
	Final: Vector3, -- où la zone se referme, vu du centre
	Rayon: number,
	Errances: { [string]: { But: Vector3, Fin: number } }, -- où chaque robot IA va en attendant de se battre
	Fiche: Configuration,
}

local parties: { [string]: Partie } = {} -- par nom de carte
local fiches: { [string]: Configuration } = {}
local dernierBoss: Player? = nil
local duels: { [Player]: number } = {} -- dernier duel de chacun : celui qui attend depuis le plus longtemps passe d'abord

local function heure(instant: number): number
	return workspace:GetServerTimeNow() + instant - os.clock()
end

local function robot(x: Place): Model?
	local dossier = workspace:FindFirstChild("Robots")
	return if dossier then dossier:FindFirstChild(x.Nom) :: Model? else nil
end

local function estBoss(p: Partie, x: Place): boolean
	return p.Mode.Cle == "Boss" and x.Camp == 2
end

-- Sa résistance et son but suivent le nombre d'adversaires.
local function ecrireBoss(p: Partie)
	local adversaires, debout = 0, 0
	for _, x in p.Places do
		adversaires += if x.Camp == 1 then 1 else 0
		debout += if x.Camp == 1 and x.Vivant then 1 else 0
	end
	p.Fiche:SetAttribute("Debout", debout)
	p.Fiche:SetAttribute("But", Modes.butBoss(adversaires))
	for _, x in p.Places do
		if x.Camp == 2 then
			p.Fiche:SetAttribute("Boss", x.Nom)
			p.Fiche:SetAttribute("BossTitre", x.Titre)
			local modele = robot(x)
			if modele then
				modele:SetAttribute("Resistance", Modes.resistance(adversaires))
			end
		end
	end
end

local function ecrire(p: Partie)
	local f = p.Fiche
	f:SetAttribute("Etat", p.Etat)
	f:SetAttribute("Fin", heure(p.Fin))
	f:SetAttribute("Manche", p.Manche)
	f:SetAttribute("Score1", math.floor(p.Scores[1]))
	f:SetAttribute("Score2", math.floor(p.Scores[2]))
	local vivants, total, joueurs = 0, 0, 0
	local premier: Place? = nil
	for _, x in p.Places do
		total += 1
		-- En survie, ce sont les robots de la vague qu'on compte.
		if x.Vivant and (p.Mode.Cle ~= "Survie" or x.Camp == 2) then
			vivants += 1
		end
		if not premier or x.Points > premier.Points then
			premier = x
		end
		if x.Joueur then
			joueurs += 1
			f:SetAttribute(Modes.cle("Camp", x.Joueur.UserId), x.Camp)
			f:SetAttribute(Modes.cle("Points", x.Joueur.UserId), x.Points)
		end
	end
	f:SetAttribute("Vivants", vivants)
	f:SetAttribute("Total", total)
	f:SetAttribute("Joueurs", joueurs)
	f:SetAttribute("Premier", if premier and premier.Points > 0 then premier.Titre else nil)
	f:SetAttribute("PremierPoints", if premier then premier.Points else 0)
	if p.Mode.Cle == "Boss" then
		ecrireBoss(p)
	end
end

local function passer(p: Partie, etat: any, duree: number)
	p.Etat, p.Fin = etat, os.clock() + duree
	ecrire(p)
end

local function placeDe(p: Partie, joueur: Player): Place?
	for _, x in p.Places do
		if x.Joueur == joueur then
			return x
		end
	end
	return nil
end

local function placeDuRobot(p: Partie, nom: string): Place?
	for _, x in p.Places do
		if x.Nom == nom then
			return x
		end
	end
	return nil
end

local function presents(carte: Plan.Carte): { Player }
	local liste = {}
	for _, j in Players:GetPlayers() do
		if CarteService.carteDe(j) == carte then
			table.insert(liste, j)
		end
	end
	return liste
end

local function nouvelle(titre: string, joueur: Player?, nom: string, camp: number, niveau: number): Place
	return { Nom = nom, Titre = titre, Joueur = joueur, Camp = camp, Points = 0, Vivant = true, Mort = 0, Depart = nil, Niveau = niveau }
end

-- Met le robot de cette place dans l'arène.
local function installer(p: Partie, x: Place)
	x.Vivant = true
	if x.Joueur then
		RobotService.refaire(x.Joueur)
	else
		local cle = x.Nom:sub(#`IA_{p.Carte.Nom}_` + 1)
		IAService.creer(p.Carte, x.Niveau, {
			Nom = cle,
			Titre = x.Titre,
			Equipe = x.Camp,
			Depart = x.Depart,
			Fini = function()
				task.delay(RETOUR_ROBOT, function()
					if parties[p.Carte.Nom] == p and p.Etat == "Jeu" and p.Mode.Retour and table.find(p.Places, x) then
						x.Vivant = true
						installer(p, x)
					end
				end)
			end,
		})
	end
	x.Depart = nil
end

local function robotIA(p: Partie, camp: number, niveau: number): Place
	-- Un nom que personne ne porte déjà.
	for i = 1, 100 do
		local rang = (p.Morts + #p.Places + i) % #Modes.Noms + 1
		local nom = `IA_{p.Carte.Nom}_{rang}`
		if not placeDuRobot(p, nom) then
			return nouvelle(Modes.Noms[rang], nil, nom, camp, niveau)
		end
	end
	return nouvelle("Robot", nil, `IA_{p.Carte.Nom}_{#p.Places + 100}`, camp, niveau)
end

-- Tout le monde à sa place de départ, immobile le temps du compte à rebours.
local function demarrer(p: Partie)
	p.Manche += 1
	p.Usure, p.Arme = 0, 0
	MembreService.vider(p.Carte)
	if p.Mode.Cle == "Boss" then
		DemolitionService.armer(p.Carte)
	end
	local departs = table.clone(p.Carte.Departs)
	if #p.Places > #departs then
		-- Plus de robots que de places : là où tombent les armes, il y a de quoi se poser aussi.
		for _, place in p.Carte.Largages do
			if (place * Vector3.new(1, 0, 1)).Magnitude > 20 then
				table.insert(departs, Plan.versCentre(place))
			end
		end
	end
	local points, camps = {}, {}
	for i, d in departs do
		points[i] = d.Position
	end
	for i, x in p.Places do
		camps[i] = x.Camp
	end
	local duree = if p.Mode.Cle == "Boss" then Modes.CompteBoss else Modes.Compte
	for i, k in Modes.placer(points, camps) do
		p.Places[i].Depart = RobotService.surPieds(p.Carte, departs[k])
	end
	passer(p, "Compte", duree)
	for _, x in table.clone(p.Places) do
		installer(p, x)
		local modele = robot(x)
		if modele then
			CombatService.geler(modele, p.Fin - os.clock())
		end
	end
	ecrire(p)
end

-- La vague suivante : ses robots seulement, les joueurs restent où ils sont, remis à neuf. Ceux qui viennent d'arriver s'y joignent.
local function vague(p: Partie)
	p.Manche += 1
	for i = #p.Places, 1, -1 do
		if not p.Places[i].Joueur then
			table.remove(p.Places, i)
		end
	end
	for _, j in presents(p.Carte) do
		if not placeDe(p, j) and #p.Places < Modes.joueurs(p.Mode) then
			local x = nouvelle(j.DisplayName, j, `Robot_{j.UserId}`, 1, p.Niveau)
			x.Vivant = false
			table.insert(p.Places, x)
		end
	end
	local joueurs = #p.Places
	for _, x in p.Places do
		local modele = robot(x)
		if x.Vivant and modele and not modele:GetAttribute("Carcasse") then
			CombatService.reparer(modele)
		else
			x.Vivant = true
			RobotService.refaire(x.Joueur :: Player)
		end
	end
	for _, niveau in Modes.vague(p.Manche, p.Niveau, joueurs) do
		local x = robotIA(p, 2, niveau)
		table.insert(p.Places, x)
		installer(p, x)
	end
	p.Debut = os.clock()
	passer(p, "Jeu", 0)
end

local function commencer(p: Partie)
	local libres = presents(p.Carte)
	-- Le meneur d'abord ; ensuite, pour un duel, celui qui n'en a pas fait depuis le plus longtemps.
	table.sort(libres, function(a: Player, b: Player): boolean
		local x: number, y: number = if a == p.Meneur then -1 else duels[a] or 0, if b == p.Meneur then -1 else duels[b] or 0
		return if x == y then a.UserId < b.UserId else x < y
	end)
	p.Places, p.Scores, p.Manche, p.Morts = {}, { 0, 0 }, 0, 0
	local mode = p.Mode
	if mode.Cle == "Boss" then
		-- Le géant d'abord, tiré au sort ; les autres aussi, s'ils sont trop nombreux.
		Random.new():Shuffle(libres)
		local rang = Modes.tirerBoss(#libres, math.random(), if dernierBoss then table.find(libres, dernierBoss) else nil)
		libres[1], libres[rang] = libres[rang], libres[1]
		dernierBoss = libres[1]
	end
	for i, j in libres do
		if i <= Modes.joueurs(mode) then
			table.insert(p.Places, nouvelle(j.DisplayName, j, `Robot_{j.UserId}`, Modes.camp(mode, i), p.Niveau))
			if mode.Cle == "Duel" then
				duels[j] = os.clock()
			end
		end
	end
	IAService.vider(p.Carte)
	for _, j in libres do
		RobotService.retirer(j) -- ceux qui regardent n'ont pas de robot
	end
	local joueurs = #p.Places
	if mode.Cle == "Survie" then
		for _, niveau in Modes.vague(1, p.Niveau, joueurs) do
			table.insert(p.Places, robotIA(p, 2, niveau))
		end
	else
		for i = joueurs + 1, Modes.effectif(mode, joueurs, p.Niveau) do
			table.insert(p.Places, robotIA(p, Modes.camp(mode, i), p.Niveau))
		end
	end
	local f = p.Fiche
	if mode.Cle == "Duel" then
		f:SetAttribute("Titre1", p.Places[1].Titre)
		f:SetAttribute("Titre2", p.Places[2].Titre)
	elseif mode.Cle == "Royale" then
		local final = p.Carte.Largages[math.random(#p.Carte.Largages)] * Vector3.new(1, 0, 1)
		p.Final = final
		local enclos: any = p.Carte.Enclos
		p.Rayon = if enclos.Rayon then enclos.Rayon else p.Carte.Limite
		f:SetAttribute("ZoneCentre", p.Carte.Centre)
		f:SetAttribute("ZoneRayon", p.Rayon)
		f:SetAttribute("ZoneFinale", p.Carte.Centre + final)
	elseif mode.Cle == "Roi" then
		f:SetAttribute("ZoneCentre", p.Carte.Centre + p.Carte.Zone)
		f:SetAttribute("ZoneRayon", Modes.RayonRoi)
	end
	demarrer(p)
end

local function oublier(p: Partie)
	for nom in p.Fiche:GetAttributes() do
		p.Fiche:SetAttribute(nom, nil)
	end
end

-- Plus de partie ici : l'arène redevient libre, chacun retrouve un robot neuf.
local function fermer(p: Partie)
	if parties[p.Carte.Nom] == p then
		parties[p.Carte.Nom] = nil
	end
	oublier(p)
	IAService.vider(p.Carte)
	DemolitionService.reparer(p.Carte)
	for _, j in presents(p.Carte) do
		RobotService.refaire(j)
	end
end

local function preparer(carte: Plan.Carte, mode: Modes.Mode, niveau: number)
	local ancienne = parties[carte.Nom]
	if ancienne then
		oublier(ancienne)
	end
	local fiche = fiches[carte.Nom]
	local p: Partie = {
		Carte = carte,
		Mode = mode,
		Niveau = niveau,
		Meneur = nil,
		Complet = false,
		Desert = nil,
		Partis = {},
		Etat = "Attente",
		Fin = 0,
		Debut = 0,
		Places = {},
		Scores = { 0, 0 },
		Manche = 0,
		Morts = 0,
		Usure = 0,
		Arme = 0,
		Final = Vector3.zero,
		Rayon = carte.Limite,
		Errances = {},
		Fiche = fiche,
	}
	parties[carte.Nom] = p
	fiche:SetAttribute("Mode", mode.Cle)
	fiche:SetAttribute("Niveau", niveau)
	passer(p, "Attente", Modes.Attente)
end

-- Rang de chacun à la fin : points, ou qui a tenu le plus longtemps.
local function classer(p: Partie, premier: Place?)
	local ordre = table.clone(p.Places)
	table.sort(ordre, function(a: Place, b: Place): boolean
		if (a == premier) ~= (b == premier) then
			return a == premier
		elseif p.Mode.Cle == "Royale" then
			return (if a.Vivant then 1e6 else a.Mort) > (if b.Vivant then 1e6 else b.Mort)
		end
		return a.Points > b.Points
	end)
	for rang, x in ordre do
		if x.Joueur then
			p.Fiche:SetAttribute(Modes.cle("Rang", x.Joueur.UserId), rang)
		end
	end
end

local function finir(p: Partie, gagnant: number)
	local camps = p.Mode.Equipes
	local place = if camps then nil else p.Places[gagnant]
	p.Fiche:SetAttribute("Gagnant", if camps then (if gagnant > 0 then tostring(gagnant) else "") elseif place then place.Nom else "")
	p.Fiche:SetAttribute("GagnantTitre", if place then place.Titre elseif p.Mode.Cle == "Duel" and gagnant > 0 then p.Fiche:GetAttribute(`Titre{gagnant}`) else nil)
	classer(p, place)
	for _, x in p.Places do
		if x.Joueur and (x == place or (camps and x.Camp == gagnant)) then
			local score = x.Joueur:FindFirstChild("leaderstats")
			local valeur = score and score:FindFirstChild("Victoires") :: IntValue?
			if valeur then
				valeur.Value += 1
			end
		end
	end
	passer(p, "Fin", Modes.Fin)
end

local function bilan(p: Partie): Modes.Bilan
	local x: Modes.Bilan = { Temps = os.clock() - p.Debut, Scores = p.Scores, Points = {}, Vivants = {}, Camps = {}, Vies = {}, Morts = {}, Humains = {}, Pietons = {} }
	for i, place in p.Places do
		local modele = robot(place)
		x.Points[i], x.Vivants[i], x.Camps[i], x.Humains[i], x.Morts[i] = place.Points, place.Vivant, place.Camp, place.Joueur ~= nil, place.Mort
		x.Pietons[i] = place.Joueur ~= nil and PiloteService.vivant(place.Joueur)
		x.Vies[i] = if modele then CombatService.vie(modele) else 0
	end
	return x
end

-- Le cercle du battle royale en ce moment, et les dégâts dehors.
local function zone(p: Partie): (Vector3, number, number)
	local part, degats = Modes.zone(os.clock() - p.Debut)
	local centre, rayon = Modes.cercle(p.Carte.Centre, p.Rayon, p.Carte.Centre + p.Final, part)
	return centre, rayon, degats
end

local function jouer(p: Partie)
	local maintenant = os.clock()
	if p.Mode.Cle == "Royale" then
		if maintenant >= p.Usure then
			p.Usure = maintenant + USURE
			local centre, rayon, degats = zone(p)
			for _, x in p.Places do
				local modele = robot(x)
				local racine = if modele and x.Vivant then modele.PrimaryPart else nil
				if modele and racine and ((racine.Position - centre) * Vector3.new(1, 0, 1)).Magnitude > rayon then
					CombatService.user(modele, degats * USURE)
				end
			end
		end
		if maintenant >= p.Arme then
			for _ = 1, if p.Arme == 0 then ARMES.Debut else 1 do
				MembreService.larguer(p.Carte, ARMES.Maximum)
			end
			p.Arme = maintenant + ARMES.Delai
		end
	elseif p.Mode.Cle == "Roi" then
		local dedans = { 0, 0 }
		for _, x in p.Places do
			local modele = robot(x)
			local racine = if modele and CombatService.vivant(modele) then modele.PrimaryPart else nil
			if racine and ((racine.Position - p.Carte.Centre - p.Carte.Zone) * Vector3.new(1, 0, 1)).Magnitude <= Modes.RayonRoi + 1 then
				dedans[x.Camp] += 1
			end
		end
		local tient = Modes.tient(dedans[1], dedans[2])
		p.Fiche:SetAttribute("Tient", tient)
		if tient == 1 or tient == 2 then
			local avant = math.floor(p.Scores[tient])
			p.Scores[tient] += PAS
			if math.floor(p.Scores[tient]) ~= avant then
				p.Fiche:SetAttribute(`Score{tient}`, math.floor(p.Scores[tient]))
			end
		end
	end
	local gagnant = Modes.juger(p.Mode, bilan(p))
	if not gagnant then
		return
	end
	if p.Mode.Cle == "Duel" then
		if gagnant > 0 then
			p.Scores[gagnant] += 1
		end
		p.Fiche:SetAttribute("Gagnant", if gagnant > 0 then tostring(gagnant) else "")
		if p.Scores[1] >= p.Mode.But or p.Scores[2] >= p.Mode.But then
			finir(p, gagnant)
		elseif p.Manche >= Modes.Manches then
			finir(p, if p.Scores[1] > p.Scores[2] then 1 elseif p.Scores[2] > p.Scores[1] then 2 else 0)
		else
			passer(p, "Pause", Modes.Pause)
		end
	elseif p.Mode.Cle == "Survie" then
		if gagnant == 2 or p.Manche >= p.Mode.But then
			finir(p, gagnant)
		else
			passer(p, "Pause", Modes.Pause)
		end
	else
		finir(p, gagnant)
	end
end

-- Quelqu'un regarde encore son robot entrer dans l'arène : la partie l'attend.
local function entrent(carte: Plan.Carte): boolean
	for _, j in presents(carte) do
		if j:GetAttribute("Entree") then
			return true
		end
	end
	return false
end

-- On attend ceux qui veulent jouer, puis au moins un adversaire s'il n'y a pas de robots IA.
local function attendre(p: Partie, ici: { Player })
	local maintenant = os.clock()
	if #ici == 0 then
		if maintenant >= p.Fin + VIDE then
			fermer(p) -- personne n'est venu
		end
		return
	end
	if not (p.Meneur and table.find(ici, p.Meneur)) then
		if not p.Meneur and p.Fin < maintenant + SEUL then
			passer(p, "Attente", SEUL)
		end
		p.Meneur = ici[1]
		p.Fiche:SetAttribute("Meneur", ici[1].UserId)
	end
	if not p.Complet and #ici >= #Players:GetPlayers() then
		p.Complet = true
		if p.Fin > maintenant + SEUL then
			passer(p, "Attente", SEUL)
		end
	end
	if maintenant < p.Fin or (maintenant < p.Fin + ENTREES and entrent(p.Carte)) then
		return
	end
	local manque = p.Fiche:GetAttribute("Manque") == true
	if not Modes.possible(p.Mode, #ici, p.Niveau) then
		if not manque then
			p.Fiche:SetAttribute("Manque", true)
		elseif maintenant >= p.Fin + Modes.Patience then
			fermer(p)
		end
	elseif manque then
		p.Fiche:SetAttribute("Manque", nil) -- le voilà : le temps qu'il s'installe
		passer(p, "Attente", SEUL)
	else
		commencer(p)
	end
end

-- Tout le monde d'en face est parti, et aucun robot IA ne prend les places : on laisse un moment à quelqu'un pour arriver.
local function deserte(p: Partie): boolean
	local camps = {}
	for _, x in p.Places do
		table.insert(camps, x.Camp)
	end
	if p.Niveau > 0 or not p.Mode.Retour or Modes.opposes(p.Mode, camps) then
		if p.Desert then
			p.Desert = nil
			p.Fiche:SetAttribute("Manque", nil)
		end
		return false
	end
	local depuis = p.Desert or os.clock()
	if not p.Desert then
		p.Desert = depuis
		p.Fiche:SetAttribute("Manque", true)
	end
	if os.clock() - depuis < Modes.Desert then
		return false
	elseif #camps == 0 then
		fermer(p)
	else
		finir(p, if p.Mode.Equipes then camps[1] else 1)
	end
	return true
end

-- Entre deux manches d'un duel, un joueur qui regarde prend la place du robot IA.
local function releve(p: Partie)
	for _, j in presents(p.Carte) do
		if not placeDe(p, j) and not p.Partis[j] then
			for i, x in p.Places do
				if not x.Joueur then
					IAService.retirer(x.Nom)
					p.Places[i] = nouvelle(j.DisplayName, j, `Robot_{j.UserId}`, x.Camp, p.Niveau)
					p.Fiche:SetAttribute(`Titre{x.Camp}`, j.DisplayName)
					duels[j] = os.clock()
					break
				end
			end
		end
	end
end

local function avancer(p: Partie)
	local ici = presents(p.Carte)
	if p.Etat == "Attente" then
		attendre(p, ici)
		return
	elseif #ici == 0 then
		fermer(p)
		return
	elseif p.Etat == "Jeu" then
		if not deserte(p) then
			jouer(p)
		end
		return
	elseif os.clock() < p.Fin then
		return
	end
	if p.Etat == "Compte" then
		p.Debut = os.clock()
		p.Fiche:SetAttribute("Depuis", heure(p.Debut))
		passer(p, "Jeu", 0)
	elseif p.Etat == "Pause" then
		if p.Mode.Cle == "Survie" then
			vague(p)
		else
			releve(p)
			demarrer(p)
		end
	else
		fermer(p)
	end
end

-- Un joueur arrive pendant la partie : il prend la place d'un robot IA, dans le camp qui a le moins de joueurs ; ou une place de plus.
local function rejoindre(p: Partie, joueur: Player): Place?
	local humains = { [0] = 0, 0, 0 }
	for _, x in p.Places do
		humains[x.Camp] += if x.Joueur then 1 else 0
	end
	local choix: Place? = nil
	for _, x in p.Places do
		if not x.Joueur and (x.Vivant or p.Mode.Retour) and (not choix or humains[x.Camp] < humains[choix.Camp]) then
			choix = x
		end
	end
	local camp = if choix then choix.Camp elseif p.Mode.Equipes then (if humains[1] <= humains[2] then 1 else 2) else 0
	if p.Mode.Cle == "Boss" then
		camp = 1 -- le géant est seul
	end
	if not choix and #p.Places >= Modes.joueurs(p.Mode) then
		return nil
	end
	local place = nouvelle(joueur.DisplayName, joueur, `Robot_{joueur.UserId}`, camp, p.Niveau)
	if choix then
		IAService.retirer(choix.Nom)
		p.Places[table.find(p.Places, choix) :: number] = place
	else
		table.insert(p.Places, place)
	end
	return place
end

-- Un joueur s'en va : si l'on revient dans ce mode, un robot IA prend sa place, ou personne quand on joue sans eux. Sinon il est éliminé.
local function quitter(joueur: Player, carte: Plan.Carte?)
	for _, p in table.clone(parties) do
		local x = placeDe(p, joueur)
		if not x or p.Carte == carte then
			continue
		end
		p.Fiche:SetAttribute(Modes.cle("Camp", joueur.UserId), nil)
		p.Fiche:SetAttribute(Modes.cle("Points", joueur.UserId), nil)
		local i = table.find(p.Places, x) :: number
		p.Partis[joueur] = true
		if estBoss(p, x) and p.Etat ~= "Fin" then
			x.Joueur, x.Vivant = nil, false -- le géant s'en va : les autres gagnent
		elseif p.Mode.Retour and p.Etat ~= "Fin" and p.Niveau == 0 then
			table.remove(p.Places, i)
		elseif p.Mode.Retour and p.Etat ~= "Fin" then
			local robotNeuf = robotIA(p, x.Camp, p.Niveau)
			p.Places[i] = robotNeuf
			if #presents(p.Carte) > 0 then
				installer(p, robotNeuf)
			end
		elseif p.Mode.Cle == "Survie" then
			table.remove(p.Places, i)
		else
			x.Joueur, x.Vivant = nil, false
			p.Morts += 1
			x.Mort = p.Morts
			if p.Mode.Cle == "Duel" and p.Etat ~= "Fin" then
				p.Scores[3 - x.Camp] = p.Mode.But -- l'autre gagne
				ecrire(p)
				finir(p, 3 - x.Camp)
			end
		end
		ecrire(p)
	end
end

-- Quel robot pour ce joueur, là où il est ? nil : il regarde.
local function arbitrer(joueur: Player, carcasse: boolean): RobotService.Ordre?
	local carte = CarteService.carteDe(joueur)
	quitter(joueur, carte)
	local p = parties[carte.Nom]
	if not p or p.Etat == "Attente" then
		return {}
	end
	local x = placeDe(p, joueur)
	local temps = if p.Etat == "Jeu" then os.clock() - p.Debut else 0
	if not x and (p.Etat == "Jeu" or p.Etat == "Compte") and Modes.entre(p.Mode, temps) and (p.Mode.Retour or not p.Partis[joueur]) then
		x = rejoindre(p, joueur)
		ecrire(p)
	end
	if not x then
		return nil
	elseif estBoss(p, x) and not x.Vivant then
		return nil -- le géant ne revient pas
	elseif not p.Mode.Retour and not x.Vivant then
		-- Une seule vie : il ne revient que s'il remonte dans une épave, tant que ça se joue.
		if not carcasse or p.Etat ~= "Jeu" then
			return nil
		end
		x.Vivant = true
		ecrire(p)
	end
	x.Vivant = true
	local depart = x.Depart
	return { Equipe = x.Camp, Depart = depart, Taille = if estBoss(p, x) then Taille.Boss else nil }
end

-- Dans la partie en cours, un robot détruit en retrouve-t-il un autre ?
local function revient(joueur: Player): boolean
	local p = parties[CarteService.carteDe(joueur).Nom]
	if not p or p.Etat == "Attente" then
		return true
	end
	local x = placeDe(p, joueur)
	return p.Mode.Retour and p.Etat ~= "Fin" and not (x and estBoss(p, x))
end

local function detruit(modele: Model, auteur: Model?)
	local p = parties[(modele:GetAttribute("Carte") or "") :: string]
	if not p or (p.Etat ~= "Jeu" and p.Etat ~= "Pause") then
		return
	end
	local victime = placeDuRobot(p, modele.Name)
	local tueur = if auteur then placeDuRobot(p, auteur.Name) else nil
	if victime then
		victime.Vivant = false
		p.Morts += 1
		victime.Mort = p.Morts
		if p.Mode.Cle == "Boss" and p.Etat == "Jeu" and victime.Camp == 1 then
			p.Scores[2] += 1 -- écrasé par un mur ou par le géant : c'est pareil
		end
	end
	if tueur and p.Etat == "Jeu" and not modele:GetAttribute("Carcasse") then
		tueur.Points += 1
		if p.Mode.Cle == "Equipes" then
			p.Scores[tueur.Camp] += 1
		end
	end
	ecrire(p)
end

-- Où ce robot IA doit aller avant tout.
local function guider(modele: Model, moi: Vector3): Vector3?
	local p = parties[(modele:GetAttribute("Carte") or "") :: string]
	if not p or p.Etat ~= "Jeu" then
		return nil
	end
	if p.Mode.Cle == "Royale" then
		-- Il part avant que la zone l'attrape, et ne traîne pas au bord.
		local part, _, avant, suivant = Modes.zone(os.clock() - p.Debut)
		local vise = if avant < 7 then suivant else part
		local centre, rayon = Modes.cercle(p.Carte.Centre, p.Rayon, p.Carte.Centre + p.Final, vise)
		local loin = ((moi - centre) * Vector3.new(1, 0, 1)).Magnitude
		if loin > math.max(rayon * 0.88, rayon - 8) then
			return Vector3.new(centre.X, moi.Y, centre.Z)
		elseif rayon < 30 then
			return nil -- plus de place pour se cacher
		end
		for _, x in p.Places do
			local autre = if x.Vivant and x.Nom ~= modele.Name then robot(x) else nil
			if autre and autre.PrimaryPart and (autre.PrimaryPart.Position - moi).Magnitude < PRUDENCE then
				return nil
			end
		end
		local maintenant = os.clock()
		local errance = p.Errances[modele.Name]
		if not errance or maintenant > errance.Fin or ((errance.But - moi) * Vector3.new(1, 0, 1)).Magnitude < 5 then
			-- L'arme libre la plus proche dans le cercle, s'il n'en a pas ; sinon une place au hasard.
			local but: Vector3?, record = nil, math.huge
			if not MembreService.porte(modele) then
				for _, place in MembreService.armes(p.Carte) do
					local d = (place - moi).Magnitude
					if d < record and d > 5 and ((place - centre) * Vector3.new(1, 0, 1)).Magnitude < rayon * 0.85 then
						but, record = place, d
					end
				end
			end
			for _ = 1, 8 do
				local place = p.Carte.Centre + p.Carte.Largages[math.random(#p.Carte.Largages)]
				if not but and ((place - centre) * Vector3.new(1, 0, 1)).Magnitude < rayon * 0.85 and (place - moi).Magnitude > 12 then
					but = place
				end
			end
			errance = { But = but or Vector3.new(centre.X, moi.Y, centre.Z), Fin = maintenant + 12 }
			p.Errances[modele.Name] = errance
		end
		return errance.But
	elseif p.Mode.Cle == "Roi" then
		local centre = p.Carte.Centre + p.Carte.Zone
		local loin = ((moi - centre) * Vector3.new(1, 0, 1)).Magnitude
		return if loin > Modes.RayonRoi * 0.85 then Vector3.new(centre.X, moi.Y, centre.Z) else nil
	end
	return nil
end

-- Prépare une partie dans cette arène. `niveau` : celui des robots IA, 0 sans. Faux : une autre s'y joue encore.
function PartieService.lancer(cle: string, nomCarte: string, niveau: number): boolean
	local mode, carte = Modes.ParCle[cle], Liste.Cartes[nomCarte]
	local p = parties[nomCarte]
	if not (mode and carte) or #carte.Departs == 0 or mode.Cle == "Libre" or (p and p.Etat ~= "Fin") then
		return false
	end
	preparer(carte, mode, if mode.Cle == "Survie" and niveau == 0 then NORMAL else niveau)
	return true
end

-- Où en est la partie de cette arène ; nil : rien ne s'y joue.
function PartieService.etat(nomCarte: string): string?
	local p = parties[nomCarte]
	return if p then p.Etat else nil
end

function PartieService.demarrer()
	local dossier = Instance.new("Folder")
	dossier.Name = "Parties"
	for nom, carte in Liste.Cartes do
		if #carte.Departs > 0 then
			local fiche = Instance.new("Configuration")
			fiche.Name = nom
			fiche.Parent = dossier
			fiches[nom] = fiche
		end
	end
	dossier.Parent = ReplicatedStorage

	RobotService.arbitrer(arbitrer, revient)
	CombatService.surDestruction(detruit)
	IAService.guider(guider, function(nom)
		return parties[nom] ~= nil
	end)

	-- Commencer (sans attendre les autres : le premier arrivé), Arreter (celui qui est seul dans l'arène).
	local evenement = Instance.new("RemoteEvent")
	evenement.Name = "Partie"
	local derniers: { [Player]: number } = {}
	evenement.OnServerEvent:Connect(function(joueur: Player, action: any)
		local maintenant = os.clock()
		if maintenant - (derniers[joueur] or 0) < DELAI then
			return
		end
		derniers[joueur] = maintenant
		local carte = CarteService.carteDe(joueur)
		local p = parties[carte.Nom]
		if not p then
			return
		end
		local seul = #presents(carte) == 1
		if action == "Commencer" and p.Etat == "Attente" and (seul or p.Meneur == joueur) then
			p.Fin = math.min(p.Fin, os.clock())
		elseif action == "Arreter" and seul then
			fermer(p)
		end
	end)
	evenement.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur], duels[joueur] = nil, nil
		quitter(joueur, nil)
	end)
	CarteService.surChangement(function(joueur, carte)
		quitter(joueur, carte)
	end)
	task.spawn(function()
		while true do
			task.wait(PAS)
			for _, p in table.clone(parties) do
				local ok, erreur = pcall(avancer, p)
				if not ok then
					-- Une partie abîmée ne doit pas bloquer l'arène.
					warn(`[PartieService] {erreur}`)
					fermer(p)
				end
			end
		end
	end)
end

return PartieService
