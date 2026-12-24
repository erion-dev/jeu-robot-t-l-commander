--!strict
--!native
-- Marche du robot arachnide, calculée à chaque image à partir du seul déplacement de sa racine :
-- chaque écran l'anime lui-même, rien ne passe par le réseau. Calcul pur, testé hors de Roblox.
--
-- Un pied posé ne bouge plus. Quand son tour vient dans le cycle, il se lève et vise l'endroit où
-- sera sa place au milieu de son prochain appui. À l'arrêt, les pieds mal placés se rangent.

local Cinematique = require(script.Parent.Cinematique)

export type Sol = (position: Vector3) -> number? -- hauteur du sol sous un point
type Pied = { Position: Vector3, Depart: Vector3, Arrivee: Vector3, Avance: number? }
export type Segments = {
	Corps: CFrame,
	Tete: CFrame,
	Pattes: { Cinematique.Pose },
	Poses: { Vector3 }, -- pieds qui viennent de toucher le sol
}

-- Patte qui quitte la marche pour frapper ou saisir : la pince va vers `Cible`, `Part` de 0 à 1.
-- `Nerf` (Blessures) : rapidité avec laquelle le corps penche, plus vive pendant un coup.
-- `Bascule` : angle de la pince (sinon tendue) ; `Roule` : mâchoires à l'horizontale.
export type Geste = { Cible: Vector3, Part: number, Bascule: number?, Roule: boolean? }
export type Blessures = { Absentes: { boolean }, Penche: Vector3, Baisse: number, Bras: { [number]: Geste }?, Vol: boolean?, Voisins: { Vector3 }?, Nerf: number? }

local Demarche = {}
Demarche.__index = Demarche

local TAU = 2 * math.pi
local ARRET = 0.35 -- vitesse des pieds sous laquelle le robot est considéré arrêté
local MARGE_VOISIN = 0.75 -- écart gardé avec le milieu entre deux robots
local TOLERANCE = 0.35 -- écart accepté à l'arrêt

local function vers(actuel: number, but: number, rapidite: number, dt: number): number
	return but + (actuel - but) * math.exp(-rapidite * dt)
end

local function plat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function lacetDe(cf: CFrame): number
	local avant = cf.LookVector
	return math.atan2(-avant.X, -avant.Z)
end

local function ecart(a: number, b: number): number
	return (a - b + math.pi) % TAU - math.pi
end

-- robot : module de réglages (Arachnide). mesures : fiche du modèle.
function Demarche.new(robot: any, mesures: any, racine: CFrame, sol: Sol)
	local self = setmetatable({
		robot = robot,
		mesures = {
			HancheVersGenou = mesures.HancheVersGenou,
			GenouVersCheville = mesures.GenouVersCheville,
			HauteurPince = mesures.HauteurPince * robot.EchellePince,
		},
		sol = sol,
		phase = 0,
		temps = 0,
		position = racine.Position,
		lacet = lacetDe(racine),
		vitesse = Vector3.zero,
		rotation = 0,
		elan = Vector3.zero, -- vitesse lissée lentement : l'écart avec la vraie donne l'inclinaison
		hauteur = 0,
		chute = 0,
		tangage = 0,
		roulis = 0,
		tete = 0,
		penche = Vector3.zero,
		baisse = 0,
		vol = false,
		voisins = {},
		pieds = {} :: any,
	}, Demarche)
	self:replacer(racine)
	return self
end

function Demarche.place(self: any, i: number, position: Vector3, lacet: number): Vector3
	local patte = self.robot.Pattes[i]
	local r = self.robot.RayonPied
	local locale = plat(patte.Hanche) + Vector3.new(math.sin(patte.Azimut) * r, 0, -math.cos(patte.Azimut) * r)
	local p = position + CFrame.Angles(0, lacet, 0) * locale
	-- Un autre robot tout près : chacun garde ses pieds de son côté, les pattes ne se traversent pas.
	for _, voisin in self.voisins do
		local vers3 = plat(voisin - position)
		local distance = vers3.Magnitude
		if distance > 1 then
			local n = vers3 / distance
			local trop = (p - position):Dot(n) - math.max(distance / 2 - MARGE_VOISIN, 2.2)
			if trop > 0 then
				p -= n * trop
			end
		end
	end
	local base = position.Y - self.robot.Racine.Hauteur
	local y = self.sol(Vector3.new(p.X, position.Y, p.Z))
	-- Un trou ou un mur : le pied reste près de la hauteur normale.
	return Vector3.new(p.X, math.clamp(y or base, base - 2.4, base + 2.6), p.Z)
end

-- Remet tous les pieds à leur place (apparition, téléportation).
function Demarche.replacer(self: any, racine: CFrame)
	self.position = racine.Position
	self.lacet = lacetDe(racine)
	self.vitesse, self.elan, self.rotation = Vector3.zero, Vector3.zero, 0
	local somme = 0
	for i in self.robot.Pattes do
		local p = self:place(i, self.position, self.lacet)
		self.pieds[i] = { Position = p, Depart = p, Arrivee = p, Avance = nil }
		somme += p.Y
	end
	self.hauteur = somme / #self.robot.Pattes + self.robot.HauteurCorps
	self.chute = 0
end

-- Il saute d'un coup (réseau qui saccade, place corrigée par le serveur) : tout le robot est emmené sans perdre son pas, ses pieds
-- retrouvent le sol.
function Demarche.emmener(self: any, delta: Vector3)
	self.position += delta
	self.hauteur += delta.Y
	local base = self.position.Y - self.robot.Racine.Hauteur
	for _, pied in self.pieds do
		local p: Vector3 = pied.Position + delta
		local leve = if pied.Avance then math.max(pied.Position.Y - pied.Depart.Y, 0) else 0
		local y = self.sol(Vector3.new(p.X, self.position.Y, p.Z))
		local pose = if self.vol then p.Y else math.clamp(y or base, base - 2.4, base + 2.6)
		pied.Depart += Vector3.new(delta.X, pose - pied.Depart.Y, delta.Z)
		pied.Arrivee += Vector3.new(delta.X, pose - pied.Arrivee.Y, delta.Z)
		pied.Position = Vector3.new(p.X, if self.vol then pose else pose + leve, p.Z)
	end
end

-- Il est sur un plateau qui tourne : le robot tourne d'un bloc avec lui, sans lever une patte.
function Demarche.tourner(self: any, racine: CFrame)
	local lacet = lacetDe(racine)
	local t = CFrame.new(self.position) * CFrame.Angles(0, lacet - self.lacet, 0) * CFrame.new(-self.position)
	for _, pied in self.pieds do
		pied.Position, pied.Depart, pied.Arrivee = t * pied.Position, t * pied.Depart, t * pied.Arrivee
	end
	self.lacet = lacet
end

-- `blessures` (facultatif) : pattes arrachées, côté où le robot penche (radians, repère du robot) et
-- hauteur perdue quand il est à terre.
function Demarche.avancer(self: any, racine: CFrame, dt: number, blessures: Blessures?): Segments
	local robot = self.robot
	local absentes: { boolean } = if blessures then blessures.Absentes else {}
	dt = math.clamp(dt, 1e-4, 0.1)
	local saut = racine.Position - self.position
	if saut.Magnitude > 30 then
		self:replacer(racine)
	elseif saut.Magnitude > math.max(2.5, 70 * dt) then
		self:emmener(saut)
	end

	-- Vitesse mesurée sur la racine (marche aussi pour les robots des autres joueurs).
	local lacet = lacetDe(racine)
	local lisse = 1 - math.exp(-18 * dt)
	self.vitesse = self.vitesse:Lerp(plat(racine.Position - self.position) / dt, lisse)
	self.rotation += (ecart(lacet, self.lacet) / dt - self.rotation) * lisse
	self.elan = self.elan:Lerp(self.vitesse, 1 - math.exp(-5 * dt))
	self.position, self.lacet = racine.Position, lacet
	self.temps += dt

	local allure = self.vitesse.Magnitude + math.abs(self.rotation) * 6.3
	local part = math.clamp(allure / robot.Vitesse, 0, 1)
	local court = math.clamp((self.vitesse.Magnitude / robot.Vitesse - 1) / (robot.Course - 1), 0, 1) -- 0 : il marche ; 1 : il court
	local vol = blessures ~= nil and blessures.Vol == true
	if self.vol and not vol then
		-- Il touche le sol : chaque pied rejoint sa place, le corps encaisse.
		for _, pied in self.pieds do
			pied.Depart, pied.Avance = pied.Position, 0
		end
		self.chute -= 9
	end
	self.vol = vol
	self.voisins = if blessures and blessures.Voisins then blessures.Voisins else {}
	local bouge = allure > ARRET and not vol
	local foulee = robot.Foulee.Min + (robot.Foulee.Max - robot.Foulee.Min) * part + (robot.Foulee.Course - robot.Foulee.Max) * court
	local cadence = math.clamp(allure * robot.PartPosee / foulee, 0.8, 3.8 + 0.6 * court)
	local dureePas = (1 - robot.PartPosee) / cadence
	local dureeAppui = robot.PartPosee / cadence
	local levee = robot.Levee.Min + (robot.Levee.Max - robot.Levee.Min) * part
	local avantPhase = self.phase
	if bouge then
		self.phase = (self.phase + cadence * dt) % 1
	end

	-- Pieds en l'air dans chacun des deux groupes : à l'arrêt, un seul groupe se range à la fois.
	local enLair = { [0] = 0, [1] = 0 }
	for i, pied in self.pieds do
		if absentes[i] then
			pied.Avance = nil
		elseif pied.Avance then
			enLair[if robot.Pattes[i].Decalage >= 0.45 then 1 else 0] += 1
		end
	end

	local poses: { Vector3 } = {}
	for i, pied in self.pieds do
		if absentes[i] then
			continue
		end
		if vol then
			-- En l'air : pattes repliées sous le corps, un peu en retard sur lui.
			local p = robot.Pattes[i]
			local repos = plat(p.Hanche) + Vector3.new(math.sin(p.Azimut), 0, -math.cos(p.Azimut)) * robot.RayonPied * 0.72
			local pend = 0.5 + math.sin(self.temps * 5 + i * 1.7) * 0.18
			local place = self.position
				+ CFrame.Angles(0, self.lacet, 0) * repos
				+ Vector3.new(0, pend - robot.Racine.Hauteur, 0)
			local ecartPied = place - pied.Position
			local retard = math.min(ecartPied.Magnitude, 1.6) * math.exp(-10 * dt)
			pied.Position = if ecartPied.Magnitude > 1e-3 then place - ecartPied.Unit * retard else place
			pied.Depart, pied.Arrivee, pied.Avance = pied.Position, pied.Position, nil
			continue
		end
		local patte = robot.Pattes[i]
		if pied.Avance == nil then
			local leve = false
			if bouge then
				local avant = (avantPhase + patte.Decalage) % 1
				local apres = (self.phase + patte.Decalage) % 1
				leve = avant < robot.PartPosee and apres >= robot.PartPosee
				if not leve then
					-- Secours : pied trop loin (changement brusque de direction).
					local ici = self:place(i, self.position, self.lacet)
					leve = enLair[0] + enLair[1] < 5
						and plat(pied.Position - ici).Magnitude > robot.Foulee.Max * 0.85
				end
			else
				local groupe = if patte.Decalage >= 0.45 then 1 else 0
				local ici = self:place(i, self.position, self.lacet)
				leve = (pied.Position - ici).Magnitude > TOLERANCE and enLair[1 - groupe] == 0
			end
			if leve then
				enLair[if patte.Decalage >= 0.45 then 1 else 0] += 1
				pied.Depart = pied.Position
				pied.Avance = 0
			end
		end

		local avance = pied.Avance
		if avance then
			avance = math.min(avance + dt / (if bouge then dureePas else 0.22), 1)
			local futur = if bouge then (1 - avance) * dureePas + dureeAppui / 2 else 0
			pied.Arrivee =
				self:place(i, self.position + self.vitesse * futur, self.lacet + self.rotation * futur)
			local doux = avance * avance * (3 - 2 * avance)
			local arc = math.sin(math.pi * avance ^ 0.85)
			local marche = math.max(0, pied.Arrivee.Y - pied.Depart.Y) * 0.5
			pied.Position = pied.Depart:Lerp(pied.Arrivee, doux)
				+ Vector3.new(0, arc * ((if bouge then levee else 0.45) + marche), 0)
			if avance >= 1 then
				pied.Position = pied.Arrivee
				pied.Avance = nil
				table.insert(poses, pied.Position)
				self.chute -= 0.35 * part -- le corps encaisse le pas
			else
				pied.Avance = avance
			end
		end
	end

	-- Corps : hauteur sur ressort et pente d'après les pieds, inclinaison d'après l'élan.
	local repere = CFrame.new(self.position) * CFrame.Angles(0, self.lacet, 0)
	local somme, avantY, droiteY, poidsZ, poidsX = 0, 0, 0, 0, 0
	for i, pied in self.pieds do
		-- Une patte absente compte comme posée au sol : seule `Penche` décide du déséquilibre.
		local y = if absentes[i]
			then self:place(i, self.position, self.lacet).Y
			elseif pied.Avance then pied.Depart.Y + (pied.Arrivee.Y - pied.Depart.Y) * pied.Avance else pied.Position.Y
		local repos = plat(robot.Pattes[i].Hanche)
			+ Vector3.new(math.sin(robot.Pattes[i].Azimut), 0, -math.cos(robot.Pattes[i].Azimut)) * robot.RayonPied
		somme += y
		avantY += y * -repos.Z
		poidsZ += repos.Z * repos.Z
		droiteY += y * repos.X
		poidsX += repos.X * repos.X
	end
	local souffle = math.sin(self.temps * 1.7) * 0.05 * (1 - part)
	self.baisse = vers(self.baisse, if blessures then blessures.Baisse else 0, 7, dt)
	self.penche = self.penche:Lerp(if blessures then blessures.Penche else Vector3.zero, 1 - math.exp(-(if blessures and blessures.Nerf then blessures.Nerf else 5) * dt))
	-- Le robot boite : il retombe à chaque pas du côté où il manque une patte.
	local boite = self.penche * (1 + 0.5 * part * math.sin(self.phase * TAU))
	local but = somme / #self.pieds - self.baisse + robot.HauteurCorps + souffle + math.sin(self.phase * 2 * TAU) * 0.07 * part
	local pas = dt / 2
	for _ = 1, 2 do
		self.chute += ((but - self.hauteur) * 190 - self.chute * 21) * pas
		self.hauteur += self.chute * pas
	end
	if vol then
		self.hauteur, self.chute = self.position.Y - robot.Racine.Hauteur + robot.HauteurCorps, 0
	end
	local acceleration = repere:VectorToObjectSpace(self.vitesse - self.elan)
	local sens = repere:VectorToObjectSpace(self.vitesse) * (0.07 * court / math.max(self.vitesse.Magnitude, 1)) -- en courant, il se penche là où il va
	self.tangage = vers(self.tangage, math.atan(avantY / poidsZ) + math.clamp(acceleration.Z * 0.022, -0.12, 0.12) + sens.Z, 9, dt)
	self.roulis = vers(
		self.roulis,
		math.atan(droiteY / poidsX) - math.clamp(acceleration.X * 0.018, -0.1, 0.1) - sens.X + math.sin(self.phase * TAU) * 0.022 * part,
		9,
		dt
	)
	local corps = CFrame.new(self.position.X, self.hauteur, self.position.Z)
		* CFrame.Angles(0, self.lacet, 0)
		* CFrame.Angles(self.tangage + boite.Z, 0, self.roulis - boite.X)

	-- Tête : regarde dans le virage, balaie doucement à l'arrêt et compense une partie de la pente.
	local regard = math.clamp(self.rotation * 0.22, -0.5, 0.5) + math.sin(self.temps * 0.6) * 0.16 * (1 - part)
	self.tete = vers(self.tete, regard, 6, dt)
	local tete = corps
		* CFrame.new(robot.PivotTete)
		* CFrame.Angles(-self.tangage * 0.6, self.tete, -self.roulis * 0.6)
		* CFrame.new(-robot.PivotTete)

	local pattes = {}
	for i, pied in self.pieds do
		local a = pied.Avance
		local bascule = if a then math.sin(math.pi * a) * -0.45 else 0
		local position = pied.Position
		local geste = if blessures and blessures.Bras then blessures.Bras[i] else nil
		if geste then
			local cheville = geste.Cible - Vector3.new(0, self.mesures.HauteurPince, 0)
			position = position:Lerp(cheville, geste.Part)
			bascule += ((geste.Bascule or 1.35) - bascule) * geste.Part -- pince tendue vers l'avant
		end
		local pose = Cinematique.patte(corps, robot.Pattes[i].Hanche, self.mesures, position, bascule)
		if geste and geste.Roule then
			pose.Pince *= CFrame.Angles(0, geste.Part * math.pi / 2, 0)
		end
		pattes[i] = pose
	end
	return { Corps = corps, Tete = tete, Pattes = pattes, Poses = poses }
end

return Demarche
