--!strict
-- Sensibilité de la vue. La caméra de Roblox tourne déjà avec la souris, le stick ou le doigt : on mesure de combien elle vient de
-- tourner, et on agrandit ou réduit ce mouvement.

local Regard = {}

local HAUT = math.rad(80) -- comme la caméra de Roblox

function Regard.angles(regard: Vector3): (number, number)
	return math.atan2(-regard.X, -regard.Z), math.asin(math.clamp(regard.Y, -1, 1))
end

-- `avant` : direction regardée à l'image d'avant, `ici` : maintenant. Rend la nouvelle orientation (lacet, site).
function Regard.ajuster(avant: Vector3, ici: Vector3, facteur: number, inverse: boolean): (number, number)
	local lacet, site = Regard.angles(ici)
	local lacetAvant, siteAvant = Regard.angles(avant)
	local tourne = (lacet - lacetAvant + math.pi) % (2 * math.pi) - math.pi
	return lacetAvant + tourne * facteur, math.clamp(siteAvant + (site - siteAvant) * facteur * (if inverse then -1 else 1), -HAUT, HAUT)
end

return Regard
