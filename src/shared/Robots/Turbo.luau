--!strict
-- Turbos : saut, double saut, vol de quelques secondes tant qu'on maintient, chute, et élan brusque (dash).
-- Même calcul pour les joueurs et l'IA. Ce qui dépend des turbos montés sur le robot est dans Modifs.Turbos. Calcul pur, testé hors de Roblox.

local Modifs = require(script.Parent.Modifs)

export type Etat = {
	Reglage: Modifs.Turbos, -- les turbos de ce robot
	Air: boolean,
	Double: boolean, -- double saut déjà utilisé pendant ce vol
	VY: number, -- vitesse verticale en l'air
	Carburant: number, -- 0 vide, 1 plein
	Depuis: number, -- secondes depuis le décollage
	Pousse: boolean, -- turbos allumés
	Coince: number, -- secondes posé sur un autre robot
	Dash: number, -- secondes d'élan restantes
	Repos: number, -- secondes avant le prochain élan
	Vers: Vector3, -- sens de l'élan
	Eau: boolean?, -- sous l'eau : il saute bien plus haut et retombe lentement
	Lune: boolean?, -- presque sans pesanteur : encore plus haut
}

local Turbo = {
	Pesanteur = 55,
	ChuteMax = 50,
	VitesseDash = 34,
	DureeDash = 0.28,
	-- Part de chaque valeur sous l'eau : trois fois plus haut d'un seul saut, et il flotte en redescendant.
	Eau = { Saut = 1.02, Pesanteur = 0.34, Chute = 0.4, Plafond = 1.5 },
	-- Sur la Lune : quatre fois plus haut, et rien ne freine la chute.
	Lune = { Saut = 1.04, Pesanteur = 0.26, Chute = 0.8, Plafond = 1.9 },
}

type Milieu = { Saut: number, Pesanteur: number, Chute: number, Plafond: number }
local TERRE: Milieu = { Saut = 1, Pesanteur = 1, Chute = 1, Plafond = 1 }

local function milieu(t: Etat): Milieu
	return if t.Eau then Turbo.Eau elseif t.Lune then Turbo.Lune else TERRE
end

function Turbo.nouveau(reglage: Modifs.Turbos?): Etat
	return { Reglage = reglage or Modifs.Turbos.Standard, Air = false, Double = false, VY = 0, Carburant = 1, Depuis = 0, Pousse = false, Coince = 0, Dash = 0, Repos = 0, Vers = Vector3.zero }
end

-- Au sol : saut. En l'air : un second, une seule fois avant de retoucher le sol.
function Turbo.sauter(t: Etat): boolean
	if t.Air and t.Double then
		return false
	end
	t.Double = t.Air
	t.Air, t.VY, t.Depuis, t.Coince = true, t.Reglage.Saut * milieu(t).Saut, 0, 0
	return true
end

-- Lancé en l'air par un tremplin : il a encore son double saut, et ses turbos.
function Turbo.lancer(t: Etat, vitesse: number)
	t.Air, t.Double, t.VY, t.Depuis, t.Coince = true, false, vitesse, 0, 0
end

-- Rebond après avoir écrasé un robot.
function Turbo.rebondir(t: Etat, vitesse: number)
	t.Air, t.VY, t.Coince = true, vitesse, 0
end

-- `vers` : direction à plat, longueur 1.
function Turbo.dash(t: Etat, vers: Vector3): boolean
	if t.Repos > 0 then
		return false
	end
	t.Dash, t.Repos, t.Vers = Turbo.DureeDash, t.Reglage.Repos, vers
	return true
end

-- `hauteur` : au-dessus de la hauteur de marche ; `libre` : studs libres au-dessus de lui ; `dos` : studs au-dessus du robot sur lequel
-- il retombe. Renvoie la vitesse verticale voulue (nil au sol) et vrai s'il est resté posé sur un robot.
function Turbo.avancer(t: Etat, dt: number, tenu: boolean, hauteur: number, libre: number, dos: number?): (number?, boolean)
	t.Dash = math.max(0, t.Dash - dt)
	t.Repos = math.max(0, t.Repos - dt)
	if not t.Air and hauteur > 3 then
		t.Air, t.VY, t.Depuis = true, 0, 1 -- le sol s'arrête : il tombe
	end
	if not t.Air then
		t.Pousse = false
		t.Carburant = math.min(1, t.Carburant + dt / t.Reglage.Plein)
		return nil, false
	end
	t.Depuis += dt
	t.Pousse = tenu and t.Carburant > 0 and t.Depuis > 0.15 and t.VY <= t.Reglage.Montee + 1
	if t.Pousse then
		t.Carburant = math.max(0, t.Carburant - dt / t.Reglage.Vol)
		local but = math.clamp((t.Reglage.Plafond * milieu(t).Plafond - hauteur) * 3, -4, t.Reglage.Montee)
		t.VY += (but - t.VY) * (1 - math.exp(-7 * dt))
	else
		local m = milieu(t)
		t.VY = math.max(t.VY - Turbo.Pesanteur * m.Pesanteur * dt, -Turbo.ChuteMax * m.Chute)
	end
	if t.VY > 0 and t.VY * dt > libre then
		t.VY = math.max(libre, 0) -- la tête touche un plafond ou une passerelle
	end
	if t.VY <= 0 and hauteur <= 0.4 - t.VY * dt then
		t.Air, t.Double, t.VY, t.Pousse, t.Coince = false, false, 0, false, 0
		return nil, false
	end
	if dos and t.VY < 0 and dos <= 0.3 - t.VY * dt then
		-- Sur le dos d'un robot : il s'y pose un instant, puis rebondit.
		t.Coince += dt
		if t.Coince > 0.25 then
			Turbo.rebondir(t, 14)
			return t.VY, true
		end
		t.VY = math.max(t.VY, -10)
		return math.clamp(-dos * 12, t.VY, 14), false
	end
	return t.VY, false
end

return Turbo
