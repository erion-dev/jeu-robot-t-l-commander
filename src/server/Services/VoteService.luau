--!strict
-- Compte les votes de tout le serveur, fait tourner le cycle et lance la partie choisie (règles dans Shared/Vote, parties dans PartieService).
-- Personne n'est déplacé : on rejoint la partie si on veut, quand on veut, qu'on ait voté ou non.
-- Les écrans lisent la fiche ReplicatedStorage.Scrutin : Etat (Mode, Carte, Partie), Fin (heure du serveur où l'étape se ferme), Votants (à cette
-- étape), une voix par choix (Mode_Duel, Carte_Arene, Robots_0...), Arenes (celles du cycle, « A,B,C »), Mode (dès qu'il est choisi), et pendant une
-- partie Carte et Robots. Chaque joueur a son vote en attributs : VoteMode, VoteCarte, VoteRobots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vote = require(ReplicatedStorage.Shared.Vote)
local CarteService = require(script.Parent.CarteService)
local PartieService = require(script.Parent.PartieService)

local VoteService = {}

local PAS = 0.2
local DELAI = 0.12 -- entre deux demandes d'un joueur

local scrutin: Configuration
local voix: { [Player]: Vote.Voix } = {} -- ceux qui ont voté pendant ce cycle
local robots: { [Player]: number } = {} -- s'il veut des robots IA ; 0 s'il n'a rien dit
local etat: "Mode" | "Carte" | "Partie" = "Mode"
local fin = 0
local paquet: { string } = {} -- arènes pas encore proposées
local proposees: { string } = {}
local mode = "" -- celui qui a gagné la première étape
local carte = "" -- celle de la partie en cours

local function hasard(n: number): number
	return math.random(n)
end

local function bulletins(): { Vote.Voix }
	local liste = {}
	for _, v in voix do
		table.insert(liste, v)
	end
	return liste
end

-- Combien ont voté à cette étape.
local function votants(): number
	local n = 0
	for _, v in voix do
		n += if (v :: any)[etat] then 1 else 0
	end
	return n
end

local function ecrire()
	local n = Vote.compter(bulletins())
	for quoi, choix in { Mode = Vote.Modes, Carte = Vote.Cartes, Robots = Vote.Robots } :: { [string]: { any } } do
		for _, x in choix do
			scrutin:SetAttribute(`{quoi}_{x}`, n[`{quoi}_{x}`])
		end
	end
	scrutin:SetAttribute("Votants", votants())
	scrutin:SetAttribute("Arenes", if etat == "Carte" then table.concat(proposees, ",") else nil)
	scrutin:SetAttribute("Mode", if etat == "Mode" then nil else mode)
	scrutin:SetAttribute("Carte", if etat == "Partie" then carte else nil)
	scrutin:SetAttribute("Fin", if etat == "Partie" then nil else workspace:GetServerTimeNow() + fin - os.clock())
	scrutin:SetAttribute("Etat", etat)
end

local function effacer()
	for joueur in voix do
		joueur:SetAttribute("VoteMode", nil)
		joueur:SetAttribute("VoteCarte", nil)
	end
	table.clear(voix)
end

-- Un nouveau cycle.
local function ouvrir()
	etat, mode, carte = "Mode", "", ""
	fin = os.clock() + Vote.Duree.Mode
	effacer()
	scrutin:SetAttribute("Robots", nil)
	ecrire()
end

-- Tout le monde a voté : inutile d'attendre.
local function presser()
	if votants() > 0 and votants() >= #Players:GetPlayers() and fin > os.clock() + Vote.Presse then
		fin = os.clock() + Vote.Presse
		ecrire()
	end
end

-- L'étape se ferme.
local function clore()
	local liste = bulletins()
	if etat == "Mode" then
		local choisi = Vote.gagnant(liste, "Mode", Vote.Modes, hasard)
		if not choisi then
			ouvrir() -- personne ne veut jouer pour l'instant
			return
		end
		etat, mode = "Carte", choisi
		proposees = Vote.proposer(paquet, hasard)
		fin = os.clock() + Vote.Duree.Carte
		ecrire()
		return
	elseif #liste == 0 then
		ouvrir() -- ils sont tous partis
		return
	end
	carte = Vote.gagnant(liste, "Carte", proposees, hasard) or proposees[hasard(#proposees)]
	local niveau = Vote.gagnant(liste, "Robots", Vote.Robots, hasard) or 0
	effacer()
	if not PartieService.lancer(mode, carte, niveau) then
		ouvrir()
		return
	end
	etat = "Partie"
	scrutin:SetAttribute("Robots", niveau)
	ecrire()
end

function VoteService.voter(joueur: Player, quoi: any, choix: any)
	if etat == "Partie" or not Vote.permis(etat, quoi, choix, proposees) then
		return
	end
	if quoi == "Robots" then
		robots[joueur] = choix
		joueur:SetAttribute("VoteRobots", choix)
		if voix[joueur] then
			voix[joueur].Robots = choix
		end
	else
		local v: any = voix[joueur] or { Robots = robots[joueur] or 0 }
		v[quoi] = choix
		voix[joueur] = v
		joueur:SetAttribute(`Vote{quoi}`, choix)
	end
	ecrire()
end

local function avancer()
	if etat == "Partie" then
		local ici = PartieService.etat(carte)
		if ici == nil or ici == "Fin" then
			ouvrir()
		end
	elseif os.clock() >= fin then
		clore()
	else
		presser()
	end
end

function VoteService.demarrer()
	scrutin = Instance.new("Configuration")
	scrutin.Name = "Scrutin"
	ouvrir()
	scrutin.Parent = ReplicatedStorage

	-- Voter (« Mode », « Carte » ou « Robots », et le choix) ; Rejoindre la partie en cours ; Libre (arène) : y aller sans partie.
	local evenement = Instance.new("RemoteEvent")
	evenement.Name = "Vote"
	local derniers: { [Player]: number } = {}
	evenement.OnServerEvent:Connect(function(joueur: Player, action: any, a: any, b: any)
		local maintenant = os.clock()
		if maintenant - (derniers[joueur] or 0) < DELAI then
			return
		end
		derniers[joueur] = maintenant
		if action == "Voter" then
			VoteService.voter(joueur, a, b)
		elseif action == "Rejoindre" and etat == "Partie" and CarteService.carteDe(joueur).Nom ~= carte then
			CarteService.aller(joueur, carte)
		elseif action == "Libre" and table.find(Vote.Cartes, a) and CarteService.carteDe(joueur).Nom ~= a then
			CarteService.aller(joueur, a)
		end
	end)
	evenement.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur], robots[joueur] = nil, nil
		if voix[joueur] then
			voix[joueur] = nil
			ecrire()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(PAS)
			local ok, erreur = pcall(avancer)
			if not ok then
				warn(`[VoteService] {erreur}`)
				ouvrir()
			end
		end
	end)
end

return VoteService
