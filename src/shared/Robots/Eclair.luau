--!strict
-- Le dash : un éclair. Le corps ne traverse pas la carte à toute vitesse : on calcule d'abord, pas à pas, jusqu'où il peut aller (Murs,
-- exact), puis il y est, d'un coup. Entre les deux il n'est nulle part : aucun choc possible, donc rien à traverser et aucun moyen de
-- sortir de la carte, même si l'image saccade. Chaque pas est une place libre, entre les murs de la carte.
-- Même calcul pour le robot, le joueur à pied, le robot IA et le serveur, qui le refait pour vérifier. Calcul pur, testé hors de Roblox.
-- Toutes les places sont vues du centre de la carte, au niveau des pieds.

local Plan = require(script.Parent.Parent.Cartes.Plan)
local Murs = require(script.Parent.Parent.Cartes.Murs)

export type Regle = { Portee: number, Corps: Murs.Corps }

local Eclair = {
	Robot = { Portee = 15, Corps = Murs.Robot } :: Regle,
	Recul = { Portee = 9, Corps = Murs.Robot } :: Regle, -- en arrachant une patte
	Pied = { Portee = 13, Corps = Murs.Pied } :: Regle,
	Minimum = 2, -- moins de place que ça : il ne part pas
	Contact = 7.6, -- il s'arrête à cette distance d'un robot, et le percute
}

local PAS = 0.4 -- studs entre deux places : bien moins que le plus petit corps
local GLISSE = 0.35 -- contre un mur en biais, il glisse tant qu'il avance encore au moins de cette part
local CREUX = 3 -- plus bas que ça, il ne suit plus le sol : il part dans le vide
local COINS = { Vector2.zero, Vector2.new(2.2, 0), Vector2.new(-2.2, 0), Vector2.new(0, 2.2), Vector2.new(0, -2.2) }

-- Sol sous ce corps, comme pour un robot qui marche : la moyenne de ce qu'il a sous lui.
local function sol(murs: Murs.Murs, p: Vector3, corps: Murs.Corps): number?
	local large = corps.Rayon / Murs.Robot.Rayon
	local hauteurs: { number } = {}
	local haute = -math.huge
	for _, d in COINS do
		local h = murs:sol(p.X + d.X * large, p.Z + d.Y * large, p.Y + Plan.Marche)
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

-- Toutes les places de `de` jusqu'à l'arrivée, un pas à la fois, vers `vers` (à plat, longueur 1). `ennemis` : robots qui l'arrêtent.
-- Rend aussi le rang de celui qu'il vient percuter.
function Eclair.tracer(murs: Murs.Murs, de: Vector3, vers: Vector3, regle: Regle, ennemis: { Vector3 }?): ({ Vector3 }, number?)
	local corps = regle.Corps
	local places = { de }
	local depart, libre = murs:degager(de, corps)
	if not libre or (depart - de).Magnitude > 1 then
		return places, nil -- coincé : il ne part pas
	end
	local p = depart
	local dessous = sol(murs, p, corps)
	local pose = dessous ~= nil and p.Y - dessous < 1
	for _ = 1, math.floor(regle.Portee / PAS + 0.01) do
		for i, e in ennemis or {} do
			local ecart = e - p
			local plat = Vector3.new(ecart.X, 0, ecart.Z)
			if math.abs(ecart.Y) < 4 and plat.Magnitude < Eclair.Contact and plat:Dot(vers) > 0.5 * plat.Magnitude then
				return places, i
			end
		end
		local but = p + vers * PAS
		local h = sol(murs, but, corps)
		if h and (h > but.Y or (pose and but.Y - h <= CREUX)) then
			but = Vector3.new(but.X, h, but.Z)
		end
		local q, ok = murs:degager(but, corps)
		local dx, dz = q.X - p.X, q.Z - p.Z
		if not ok or dx * dx + dz * dz > (PAS + 0.2) ^ 2 or dx * vers.X + dz * vers.Z < PAS * GLISSE then
			break -- un mur : il s'arrête devant
		end
		p = q
		table.insert(places, p)
	end
	return places, nil
end

-- Y a-t-il assez de place pour partir ?
function Eclair.utile(places: { Vector3 }, percute: number?): boolean
	return percute ~= nil or ((places[#places] - places[1]) * Vector3.new(1, 0, 1)).Magnitude >= Eclair.Minimum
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
