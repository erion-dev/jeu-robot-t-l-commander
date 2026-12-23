--!strict
-- Le dash du joueur à pied, dans le hangar : un éclair. On ne traverse pas la carte à toute vitesse : on calcule d'abord, pas à pas,
-- jusqu'où l'on peut aller (Murs, exact), puis on y est, d'un coup. Entre les deux on n'est nulle part : aucun choc possible, donc rien à
-- traverser, même si l'image saccade. Chaque pas est une place libre, entre les murs. Calcul pur, testé hors de Roblox.
-- Le robot, lui, s'élance vraiment (Turbo, Conduite). Toutes les places sont vues du centre de la carte, au niveau des pieds.

local Plan = require(script.Parent.Parent.Cartes.Plan)
local Murs = require(script.Parent.Parent.Cartes.Murs)

local Eclair = {
	Portee = 13,
	Minimum = 2, -- moins de place que ça : on ne part pas
}

local CORPS = Murs.Pied
local PAS = 0.4 -- studs entre deux places : bien moins que le corps
local GLISSE = 0.35 -- contre un mur en biais, on glisse tant qu'on avance encore au moins de cette part
local CREUX = 3 -- plus bas que ça, on ne suit plus le sol : on part dans le vide
local LARGE = 2.2 * CORPS.Rayon / Murs.Robot.Rayon
local COINS = { Vector2.zero, Vector2.new(LARGE, 0), Vector2.new(-LARGE, 0), Vector2.new(0, LARGE), Vector2.new(0, -LARGE) }

-- Sol sous les pieds : la moyenne de ce qu'il y a dessous.
local function sol(murs: Murs.Murs, p: Vector3): number?
	local hauteurs: { number } = {}
	local haute = -math.huge
	for _, d in COINS do
		local h = murs:sol(p.X + d.X, p.Z + d.Y, p.Y + Plan.Marche)
		if h then
			table.insert(hauteurs, h)
			haute = math.max(haute, h)
		end
	end
	local somme, n = 0, 0
	for _, h in hauteurs do
		if h >= haute - Plan.Marche then
			somme += h
			n += 1
		end
	end
	return if n > 0 then somme / n else nil
end

-- Toutes les places de `de` jusqu'à l'arrivée, un pas à la fois, vers `vers` (à plat, longueur 1).
function Eclair.tracer(murs: Murs.Murs, de: Vector3, vers: Vector3): { Vector3 }
	local places = { de }
	local depart, libre = murs:degager(de, CORPS)
	if not libre or (depart - de).Magnitude > 1 then
		return places -- coincé : on ne part pas
	end
	local p = depart
	local dessous = sol(murs, p)
	local pose = dessous ~= nil and p.Y - dessous < 1
	for _ = 1, math.floor(Eclair.Portee / PAS + 0.01) do
		local but = p + vers * PAS
		local h = sol(murs, but)
		if h and (h > but.Y or (pose and but.Y - h <= CREUX)) then
			but = Vector3.new(but.X, h, but.Z)
		end
		local q, ok = murs:degager(but, CORPS)
		local dx, dz = q.X - p.X, q.Z - p.Z
		if not ok or dx * dx + dz * dz > (PAS + 0.2) ^ 2 or dx * vers.X + dz * vers.Z < PAS * GLISSE then
			break -- un mur : on s'arrête devant
		end
		p = q
		table.insert(places, p)
	end
	return places
end

-- Y a-t-il assez de place pour partir ?
function Eclair.utile(places: { Vector3 }): boolean
	return ((places[#places] - places[1]) * Vector3.new(1, 0, 1)).Magnitude >= Eclair.Minimum
end

-- Quelques places du trajet, première et dernière comprises : de quoi le dessiner.
function Eclair.resume(places: { Vector3 }, centre: Vector3): { Vector3 }
	local n = math.max(1, math.ceil((#places - 1) / 6))
	local points = {}
	for i = 0, n do
		table.insert(points, places[1 + math.floor((#places - 1) * i / n + 0.5)] + centre)
	end
	return points
end

return Eclair
