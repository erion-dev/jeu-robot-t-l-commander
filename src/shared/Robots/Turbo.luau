--!strict
-- Turbos : saut, double saut, vol de quelques secondes tant qu'on maintient, chute, et élan brusque (dash).
-- Même calcul pour les joueurs et l'IA. Calcul pur, testé hors de Roblox.

export type Etat = {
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
	Eau: boolean?, -- sous l'eau : il saute plus doucement et retombe lentement
}

local Turbo = {
	Saut = 24, -- studs par seconde au décollage
	Pesanteur = 55,
	Montee = 9, -- vitesse de montée, turbos allumés
	ChuteMax = 50,
	Vol = 3, -- secondes de turbos avec le plein
	Plein = 4, -- secondes au sol pour refaire le plein
	Plafond = 12, -- hauteur maximum au-dessus du sol
	VitesseDash = 34,
	DureeDash = 0.28,
	ReposDash = 2.5,
	Eau = { Saut = 0.74, Pesanteur = 0.42, Chute = 0.5 }, -- part de chaque valeur sous l'eau
}

function Turbo.nouveau(): Etat
	return { Air = false, Double = false, VY = 0, Carburant = 1, Depuis = 0, Pousse = false, Coince = 0, Dash = 0, Repos = 0, Vers = Vector3.zero }
end

-- Au sol : saut. En l'air : un second, une seule fois avant de retoucher le sol.
function Turbo.sauter(t: Etat): boolean
	if t.Air and t.Double then
		return false
	end
	t.Double = t.Air
	t.Air, t.VY, t.Depuis, t.Coince = true, Turbo.Saut * (if t.Eau then Turbo.Eau.Saut else 1), 0, 0
	return true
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
	t.Dash, t.Repos, t.Vers = Turbo.DureeDash, Turbo.ReposDash, vers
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
		t.Carburant = math.min(1, t.Carburant + dt / Turbo.Plein)
		return nil, false
	end
	t.Depuis += dt
	t.Pousse = tenu and t.Carburant > 0 and t.Depuis > 0.15 and t.VY <= Turbo.Montee + 1
	if t.Pousse then
		t.Carburant = math.max(0, t.Carburant - dt / Turbo.Vol)
		local but = math.clamp((Turbo.Plafond - hauteur) * 3, -4, Turbo.Montee)
		t.VY += (but - t.VY) * (1 - math.exp(-7 * dt))
	else
		local pesanteur, chute = Turbo.Pesanteur, Turbo.ChuteMax
		if t.Eau then
			pesanteur, chute = pesanteur * Turbo.Eau.Pesanteur, chute * Turbo.Eau.Chute
		end
		t.VY = math.max(t.VY - pesanteur * dt, -chute)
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
