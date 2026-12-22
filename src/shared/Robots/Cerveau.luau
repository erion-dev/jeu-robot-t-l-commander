--!strict
-- Décisions de déplacement du robot IA : il tourne autour de sa cible à bonne distance, contourne le
-- plateau central, et charge souvent pour frapper et arracher des pattes. Calcul pur, testé hors de Roblox.

export type Cerveau = { Sens: number, Change: number, Charge: number, FinCharge: number, Reste: Vector3, Quand: number, Pause: number, Duree: number }

local Cerveau = {}

local PRES, LOIN = 13, 24
local PLATEAU = 24 -- rayon à éviter au centre
local BORD = 50

local function plat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- `alea` renvoie un nombre entre 0 et 1. `pause` et `duree` : secondes entre deux charges, et d'une charge.
function Cerveau.nouveau(temps: number, alea: () -> number, pause: number?, duree: number?): Cerveau
	return {
		Sens = if alea() < 0.5 then -1 else 1,
		Change = temps + 2 + alea() * 3,
		Charge = temps + 4 + alea() * 3,
		FinCharge = 0,
		Reste = Vector3.zero,
		Quand = temps,
		Pause = pause or 10,
		Duree = duree or 7,
	}
end

-- Direction voulue (longueur 0 à 1).
function Cerveau.decider(c: Cerveau, moi: Vector3, ennemi: Vector3?, temps: number, alea: () -> number): Vector3
	if not ennemi then
		return Vector3.zero
	end
	local vers = plat(ennemi - moi)
	local distance = math.max(vers.Magnitude, 0.1)
	local avant = vers / distance
	if temps >= c.Change then
		c.Change = temps + 2 + alea() * 3
		if alea() < 0.6 then
			c.Sens = -c.Sens
		end
	end
	if temps >= c.Charge then
		c.Charge = temps + c.Pause + alea() * 4
		c.FinCharge = temps + c.Duree
	end
	-- Coincé depuis une seconde : repartir de l'autre côté.
	if temps - c.Quand >= 1 then
		if plat(moi - c.Reste).Magnitude < 1.2 then
			c.Sens = -c.Sens
			c.FinCharge = 0
		end
		c.Reste, c.Quand = moi, temps
	end

	local voulu
	if temps < c.FinCharge then
		voulu = if distance > 8.5 then avant else Vector3.zero
	else
		local approche = if distance > LOIN then 1 elseif distance < PRES then -0.9 else 0
		voulu = avant * approche + Vector3.new(-avant.Z, 0, avant.X) * c.Sens * 0.8
	end

	-- Près du plateau : glisser autour au lieu de foncer dedans. Près du mur : revenir.
	local rayon = plat(moi).Magnitude
	local dehors = if rayon > 0.1 then plat(moi) / rayon else Vector3.new(1, 0, 0)
	if rayon < PLATEAU then
		local tour = Vector3.new(-dehors.Z, 0, dehors.X)
		local cote = if math.abs(voulu:Dot(tour)) > 0.15 then math.sign(voulu:Dot(tour)) else c.Sens
		voulu = tour * cote + dehors * math.clamp((PLATEAU - rayon) * 0.4, 0, 2)
	elseif rayon > BORD then
		voulu -= dehors * (voulu:Dot(dehors) + (rayon - BORD) * 0.3)
	end
	return if voulu.Magnitude > 1 then voulu.Unit else voulu
end

return Cerveau
