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

-- Point que la caméra regarde, au centre de l'écran : toujours au-dessus du robot, vu de la caméra. Il monte vers le haut de l'image,
-- et non vers le ciel : ainsi le viseur ne passe jamais derrière le robot, même quand on regarde vers le bas ou en l'air.
-- `sol` : sous le robot. `regard` : direction de la caméra. `recul` : sa distance. `taille` : celle du robot, et `loin` : combien de fois
-- plus loin la caméra se tient à cause d'elle (Robots/Taille).
Regard.Corps = 4.2 -- milieu du robot, au-dessus du sol
Regard.Crete = 2.2 -- en plus pour le géant : ses lames dépassent la vitre, surtout vues d'en dessous
Regard.Pres, Regard.Loin = 16, 34 -- reculs permis
function Regard.point(sol: Vector3, regard: Vector3, recul: number, taille: number?, loin: number?): Vector3
	local t = taille or 1
	local lacet, site = Regard.angles(regard)
	local haut = CFrame.fromOrientation(site, lacet, 0).UpVector
	local k = math.clamp((recul / (loin or 1) - Regard.Pres) / (Regard.Loin - Regard.Pres), 0, 1)
	return sol + Vector3.new(0, Regard.Corps * t, 0) + haut * (8.1 + 1.7 * k + if t > 1 then Regard.Crete * (1 + math.max(0, math.sin(2 * site))) else 0) * t
end

return Regard
