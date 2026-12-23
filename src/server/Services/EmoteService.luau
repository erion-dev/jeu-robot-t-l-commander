--!strict
-- Émotes des robots. Le joueur en demande une ; le serveur la donne si son robot ne fait rien d'autre, et l'arrête dès qu'il bouge, agit ou
-- prend un coup. Attribut `Emote` du robot : « Danse#12 » (le numéro change à chaque fois) ; chaque écran joue la pose (shared/Robots/Emotes).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Emotes = require(ReplicatedStorage.Shared.Robots.Emotes)
local CombatService = require(script.Parent.CombatService)

local EmoteService = {}

local ECART = 2.5 -- studs : plus loin de sa place, il est parti
type EnCours = { Debut: number, Duree: number?, Place: Vector3 }
local enCours: { [Model]: EnCours } = {}
local derniers: { [Player]: number } = {}
local numero = 0

function EmoteService.arreter(modele: Model)
	if enCours[modele] then
		enCours[modele] = nil
		modele:SetAttribute("Emote", nil)
	end
end

-- Fait jouer cette émote à ce robot ; faux : il n'existe pas, ou il est occupé.
function EmoteService.jouer(modele: Model, cle: any): boolean
	local e = Emotes.robot(cle)
	local racine = modele.PrimaryPart
	if not (e and racine) or not CombatService.calme(modele, nil) or racine.AssemblyLinearVelocity.Magnitude > Emotes.Immobile then
		return false
	end
	numero += 1
	enCours[modele] = { Debut = os.clock(), Duree = e.Duree, Place = racine.Position }
	modele:SetAttribute("Emote", `{e.Cle}#{numero}`)
	return true
end

function EmoteService.demarrer(robotDe: (Player) -> Model?)
	local evenement = Instance.new("RemoteEvent")
	evenement.Name = "Emote"
	evenement.OnServerEvent:Connect(function(joueur: Player, cle: any)
		local maintenant = os.clock()
		if maintenant - (derniers[joueur] or 0) < Emotes.Repos then
			return
		end
		derniers[joueur] = maintenant
		local modele = robotDe(joueur)
		if modele then
			EmoteService.jouer(modele, cle)
		end
	end)
	evenement.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur] = nil
	end)
	RunService.Heartbeat:Connect(function()
		local maintenant = os.clock()
		for modele, x in table.clone(enCours) do
			local racine = modele.PrimaryPart
			if not racine or not modele:IsDescendantOf(workspace) then
				enCours[modele] = nil
			elseif
				(x.Duree and maintenant - x.Debut >= x.Duree)
				or not CombatService.calme(modele, x.Debut)
				or racine.AssemblyLinearVelocity.Magnitude > 2 * Emotes.Immobile
				or not ((racine.Position - x.Place).Magnitude <= ECART)
			then
				EmoteService.arreter(modele)
			end
		end
	end)
end

return EmoteService
