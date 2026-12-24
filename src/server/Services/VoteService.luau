--!strict
-- Compte les votes de tout le serveur et lance la partie choisie (règles dans Shared/Vote, parties dans PartieService). Personne n'est
-- déplacé : on rejoint la partie si on veut, quand on veut.
-- Les écrans lisent la fiche ReplicatedStorage.Scrutin : Etat (Vote, Partie), Fin (heure du serveur où le vote se ferme ; absente tant que
-- personne n'a voté et qu'aucune partie ne vient de finir), Votants, une voix par choix (Mode_Duel, Carte_Arene, Robots_0...), et pendant une partie Mode, Carte, Robots.
-- Chaque joueur a son vote en attribut : Vote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Vote = require(ReplicatedStorage.Shared.Vote)
local CarteService = require(script.Parent.CarteService)
local PartieService = require(script.Parent.PartieService)

local VoteService = {}

local PAS = 0.2
local DELAI = 0.2 -- entre deux demandes d'un joueur

local scrutin: Configuration
local voix: { [Player]: Vote.Voix } = {}
local etat: "Vote" | "Partie" = "Vote"
local fin = math.huge
local carte = "" -- celle de la partie en cours

local function bulletins(): { Vote.Voix }
	local liste = {}
	for _, v in voix do
		table.insert(liste, v)
	end
	return liste
end

local function ecrire()
	local liste = bulletins()
	local n = Vote.compter(liste)
	for quoi, choix in { Mode = Vote.Modes, Carte = Vote.Cartes, Robots = Vote.Robots } :: { [string]: { any } } do
		for _, x in choix do
			scrutin:SetAttribute(`{quoi}_{x}`, n[`{quoi}_{x}`])
		end
	end
	scrutin:SetAttribute("Votants", #liste)
	scrutin:SetAttribute("Fin", if fin < math.huge then workspace:GetServerTimeNow() + fin - os.clock() else nil)
	scrutin:SetAttribute("Etat", etat)
end

local function annoncer(v: Vote.Voix?)
	scrutin:SetAttribute("Mode", if v then v.Mode else nil)
	scrutin:SetAttribute("Carte", if v then v.Carte else nil)
	scrutin:SetAttribute("Robots", if v then v.Robots else nil)
end

local function effacer()
	for joueur in voix do
		joueur:SetAttribute("Vote", nil)
	end
	table.clear(voix)
	fin = math.huge
end

-- `suite` : une partie vient de finir, le compte à rebours part tout de suite.
local function ouvrir(suite: boolean)
	etat, carte = "Vote", ""
	effacer()
	if suite then
		fin = os.clock() + Vote.Suite
	end
	annoncer(nil)
	ecrire()
end

local function presser()
	if next(voix) and #bulletins() >= #Players:GetPlayers() then
		fin = math.min(fin, os.clock() + Vote.Presse)
	end
end

local function clore()
	if not next(voix) then
		ouvrir(false) -- personne ne veut jouer : on attend le prochain vote
		return
	end
	local v = Vote.depouiller(bulletins(), function(n)
		return math.random(n)
	end)
	effacer()
	if not PartieService.lancer(v.Mode, v.Carte, v.Robots) then
		ouvrir(false)
		return
	end
	etat, carte = "Partie", v.Carte
	annoncer(v)
	ecrire()
end

function VoteService.voter(joueur: Player, mode: any, nomCarte: any, robots: any)
	local v = Vote.valider(mode, nomCarte, robots)
	if not v or etat ~= "Vote" then
		return
	end
	voix[joueur] = v
	joueur:SetAttribute("Vote", Vote.ecrire(v))
	if fin == math.huge then
		fin = os.clock() + Vote.Duree
	end
	presser()
	ecrire()
end

local function avancer()
	if etat == "Partie" then
		local ici = PartieService.etat(carte)
		if ici == nil or ici == "Fin" then
			ouvrir(ici ~= nil)
		end
	elseif os.clock() >= fin then
		clore()
	end
end

function VoteService.demarrer()
	scrutin = Instance.new("Configuration")
	scrutin.Name = "Scrutin"
	ecrire()
	scrutin.Parent = ReplicatedStorage

	-- Voter (mode, arène, robots) ; Rejoindre la partie en cours ; Libre (arène) : y aller sans partie.
	local evenement = Instance.new("RemoteEvent")
	evenement.Name = "Vote"
	local derniers: { [Player]: number } = {}
	evenement.OnServerEvent:Connect(function(joueur: Player, action: any, a: any, b: any, c: any)
		local maintenant = os.clock()
		if maintenant - (derniers[joueur] or 0) < DELAI then
			return
		end
		derniers[joueur] = maintenant
		if action == "Voter" then
			VoteService.voter(joueur, a, b, c)
		elseif action == "Rejoindre" and etat == "Partie" and CarteService.carteDe(joueur).Nom ~= carte then
			CarteService.aller(joueur, carte)
		elseif action == "Libre" and table.find(Vote.Cartes, a) and CarteService.carteDe(joueur).Nom ~= a then
			CarteService.aller(joueur, a)
		end
	end)
	evenement.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur] = nil
		if voix[joueur] then
			voix[joueur] = nil
			presser()
			ecrire()
		end
	end)
	task.spawn(function()
		while true do
			task.wait(PAS)
			local ok, erreur = pcall(avancer)
			if not ok then
				warn(`[VoteService] {erreur}`)
				ouvrir(false)
			end
		end
	end)
end

return VoteService
