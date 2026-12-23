--!strict
-- Décisions de déplacement du robot IA : il tourne autour de sa cible à bonne distance, contourne les obstacles
-- et charge souvent pour frapper et arracher des pattes. Calcul pur, testé hors de Roblox.

export type Cerveau = { Sens: number, Change: number, Charge: number, FinCharge: number, Reste: Vector3, Quand: number, Pause: number, Duree: number }

local Cerveau = {}

local PRES, LOIN = 13, 24
local BORD = 50
local ECARTS = { 0, 35, 70, 105, -35, -70, -105, 145, -145 } -- détours essayés, en degrés : tout un côté avant l'autre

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

-- Direction voulue (longueur 0 à 1). `moi` et `ennemi` : depuis le centre de la carte. `bord` : distance au centre à ne pas dépasser.
function Cerveau.decider(c: Cerveau, moi: Vector3, ennemi: Vector3?, temps: number, alea: () -> number, bord: number?): Vector3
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
		voulu = if distance > 9.7 then avant else Vector3.zero
	else
		local approche = if distance > LOIN then 1 elseif distance < PRES then -0.9 else 0
		voulu = avant * approche + Vector3.new(-avant.Z, 0, avant.X) * c.Sens * 0.8
	end

	-- Près du mur : revenir.
	local limite = bord or BORD
	local rayon = plat(moi).Magnitude
	if rayon > limite then
		local dehors = plat(moi) / rayon
		voulu -= dehors * (voulu:Dot(dehors) + (rayon - limite) * 0.3)
	end
	return if voulu.Magnitude > 1 then voulu.Unit else voulu
end

-- Même élan, tourné du plus petit angle qui évite les obstacles. `libre` : peut-on aller par là ? Il garde le côté choisi.
function Cerveau.contourner(c: Cerveau, voulu: Vector3, libre: (Vector3) -> boolean): Vector3
	if voulu.Magnitude < 0.05 then
		return voulu
	end
	for _, degres in ECARTS do
		local vers = CFrame.Angles(0, math.rad(degres * c.Sens), 0) * voulu
		if libre(vers.Unit) then
			if degres < 0 then
				c.Sens = -c.Sens
				c.Change += 1.5
			end
			return vers
		end
	end
	return -voulu
end

-- Direction pour rejoindre `cible` : tout droit si rien ne gêne, sinon en suivant `champ` (Cartes/Relief). nil : pas de chemin.
function Cerveau.rejoindre(relief: any, champ: any, moi: Vector3, cible: Vector3): Vector3?
	if relief:degage(moi, cible) then
		return plat(cible - moi).Unit
	end
	local point = relief:suivant(champ, moi)
	local vers = if point then plat(point - moi) else Vector3.zero
	return if vers.Magnitude > 0.2 then vers.Unit else nil
end

return Cerveau
