--!strict
-- Équilibre du robot d'après les pattes qui lui restent. Les pieds forment un polygone au sol : plus le
-- centre du robot est près du bord, plus il penche, ralentit et risque de tomber ; s'il en sort, il ne
-- tient plus debout et rampe ; sans aucune patte, il ne bouge plus. Calcul pur, testé hors de Roblox.

local Arachnide = require(script.Parent.Arachnide)
local Combat = require(script.Parent.Combat)

export type Etat = {
	Absentes: { boolean },
	Restantes: number,
	Stabilite: number, -- 0 : ne tient plus, 1 : toutes ses pattes
	Debout: boolean,
	Penche: Vector3, -- côté où le robot penche (repère du robot) ; longueur en radians
	Allure: number, -- part de la vitesse normale
	Tourne: number, -- part de la rotation normale
}

local Equilibre = {}

local pieds: { Vector3 } = {}
for i, p in Arachnide.Pattes do
	pieds[i] = Vector3.new(p.Hanche.X, 0, p.Hanche.Z)
		+ Vector3.new(math.sin(p.Azimut), 0, -math.cos(p.Azimut)) * Arachnide.RayonPied
end

-- Distance du centre au bord du polygone des appuis ; 0 si le centre est dehors.
local function marge(points: { Vector3 }): number
	if #points < 3 then
		return 0
	end
	local mini = math.huge
	for i, a in points do
		for j, b in points do
			if i ~= j then
				local bord = (b - a).Unit
				local normale = Vector3.new(-bord.Z, 0, bord.X)
				local dehors = false
				for k, c in points do
					if k ~= i and k ~= j and (c - a):Dot(normale) < -1e-6 then
						dehors = true
						break
					end
				end
				if not dehors then
					mini = math.min(mini, -a:Dot(normale))
				end
			end
		end
	end
	return math.max(mini, 0)
end

local MARGE_ENTIERE = marge(pieds)
local connus: { [string]: Etat } = {}

Equilibre.Pieds = pieds

function Equilibre.pied(i: number): Vector3
	return pieds[i]
end

-- Patte restante la plus proche d'un point, et la place de son pied. `taille` : celle du robot (voir Taille).
function Equilibre.plusProche(racine: CFrame, absentes: { boolean }, point: Vector3, taille: number?): (number?, Vector3)
	local choix: number?, place, record = nil, racine.Position, math.huge
	for i, p in pieds do
		local pied = racine * (p * (taille or 1))
		if not absentes[i] and (pied - point).Magnitude < record then
			choix, place, record = i, pied, (pied - point).Magnitude
		end
	end
	return choix, place
end

-- Patte que touche la pince tendue de `moi` vers `lacet`, et son écart ; nil : aucune assez près. `taille` : celle de la pince.
function Equilibre.saisissable(racine: CFrame, absentes: { boolean }, moi: Vector3, lacet: number, taille: number?): (number?, number)
	local choix: number?, record = nil, Combat.RayonPince
	for i, p in pieds do
		local e = if absentes[i] then math.huge else Combat.ecartPince(moi, lacet, moi + (racine * p - moi) / (taille or 1))
		if e < record then
			choix, record = i, e
		end
	end
	return choix, record
end

-- `pattes` : texte de Combat.texte (nil : robot intact).
function Equilibre.etat(pattes: string?): Etat
	local texte = pattes or string.rep("9", #pieds)
	local cle = texte:gsub("[1-9]", "9")
	if connus[cle] then
		return connus[cle]
	end
	local absentes, points, somme = {}, {}, Vector3.zero
	for i, p in pieds do
		absentes[i] = cle:sub(i, i) == "0"
		if not absentes[i] then
			table.insert(points, p)
			somme += p
		end
	end
	local n = #points
	local part = n / #pieds
	local appui = math.clamp(marge(points) / MARGE_ENTIERE, 0, 1)
	local debout = appui > 0.05
	local stabilite = appui * part
	local centre = if n > 0 then somme / n else Vector3.zero
	local penche = Vector3.zero
	if centre.Magnitude > 0.05 then
		penche = -centre.Unit * math.min(centre.Magnitude * 0.11, 0.34)
	end
	local etat: Etat = {
		Absentes = absentes,
		Restantes = n,
		Stabilite = stabilite,
		Debout = debout,
		Penche = penche,
		-- Chaque patte perdue ralentit ; il rampe tant qu'il lui en reste une.
		Allure = if n == 0 then 0 elseif debout then 0.3 + 0.7 * part else 0.12 + 0.35 * part,
		Tourne = if n == 0 then 0 elseif debout then 0.4 + 0.6 * part else 0.3,
	}
	connus[cle] = etat
	return etat
end

-- Place vide où une patte remise aide le plus à tenir debout ; nil : il n'en manque aucune.
function Equilibre.placeVide(absentes: { boolean }): number?
	local choix: number?, record = nil, -1
	for i in pieds do
		if absentes[i] then
			local texte = ""
			for j in pieds do
				texte ..= if absentes[j] and j ~= i then "0" else "9"
			end
			local e = Equilibre.etat(texte)
			local score = e.Stabilite + e.Allure * 0.1 - e.Penche.Magnitude * 0.1
			if score > record then
				choix, record = i, score
			end
		end
	end
	return choix
end

-- Jauge d'équilibre (0 à 100) : l'effort (0 arrêté, 1 à fond) la vide d'autant plus que le robot est instable.
function Equilibre.jauge(jauge: number, stabilite: number, effort: number, dt: number): number
	return math.clamp(jauge + (20 - 55 * (1 - stabilite) * math.min(effort, 1.5)) * dt, 0, 100)
end

-- Perte d'équilibre d'un choc de force donnée.
function Equilibre.choc(force: number, stabilite: number): number
	return force * (1 + 2 * (1 - stabilite))
end

return Equilibre
