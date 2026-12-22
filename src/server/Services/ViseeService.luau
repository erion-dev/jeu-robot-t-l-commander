--!strict
-- Reçoit la visée de chaque pilote et la montre aux autres par deux attributs du robot
-- (ViseeLacet, ViseeSite, en radians). Le débattement réel du canon est limité par Visee.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local ViseeService = {}

local INTERVALLE = 0.06 -- secondes, un peu plus court que l'envoi des clients

local derniers: { [Player]: number } = {}

local function nombre(x: any): boolean
	return typeof(x) == "number" and x == x and math.abs(x) <= 10
end

function ViseeService.demarrer(robotDe: (Player) -> Model?)
	local evenement = Instance.new("UnreliableRemoteEvent")
	evenement.Name = "Visee"
	evenement.OnServerEvent:Connect(function(joueur: Player, lacet: any, site: any)
		local maintenant = os.clock()
		if maintenant - (derniers[joueur] or 0) < INTERVALLE or not (nombre(lacet) and nombre(site)) then
			return
		end
		derniers[joueur] = maintenant
		local robot = robotDe(joueur)
		if robot then
			robot:SetAttribute("ViseeLacet", lacet % (2 * math.pi))
			robot:SetAttribute("ViseeSite", math.clamp(site, -1.5, 1.5))
		end
	end)
	evenement.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(joueur)
		derniers[joueur] = nil
	end)
end

return ViseeService
