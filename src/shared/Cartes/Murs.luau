--!strict
--!native
-- Les murs d'une carte, calculés d'après ses blocs : où un corps rond peut aller, sans jamais compter sur les chocs de Roblox (à
-- grande vitesse, ils laissent entrer un corps dans un mur, puis le recrachent de l'autre côté). Le trajet est découpé en petits pas ;
-- à chaque pas, ce qui dépasse dans un mur en ressort du côté d'où l'on vient. Impossible de traverser, même si l'image saccade.
-- Sert au joueur (robot et à pied, sur son écran), au robot IA et au contrôle du serveur. Calcul pur, testé hors de Roblox.
-- Toutes les places sont vues du centre de la carte, au niveau des pieds.

local Plan = require(script.Parent.Plan)
local Relief = require(script.Parent.Relief)

-- `Bas`, `Haut` : la partie du corps que les murs arrêtent, au-dessus des pieds ; plus bas, il enjambe. `Bord` : place gardée avec
-- l'enceinte de la carte, pour que rien ne dépasse dehors.
export type Corps = { Rayon: number, Bas: number, Haut: number, Bord: number }
export type Solide = {
	Bas: number,
	Haut: number,
	Rond: number, -- rayon d'un cylindre debout, sinon 0
	X: number,
	Z: number,
	Loin: number, -- son plus grand rayon, vu de dessus
	Contour: { Vector2 }?, -- vu de dessus, sens constant
	Coins: { Vector3 }?, -- bloc penché : on le coupe à la hauteur du corps
	Bloc: Plan.Bloc,
}

local Murs = {}
Murs.__index = Murs

Murs.Robot = { Rayon = 3.6, Bas = Plan.Marche + 0.1, Haut = 7, Bord = 4.6 } :: Corps
Murs.Pied = { Rayon = 1.1, Bas = 2.4, Haut = 4.6, Bord = 1.3 } :: Corps

local MAILLE = 8
local LARGE = 5 -- plus grand rayon permis
local PAS = 0.4 -- studs entre deux regards : bien moins que le plus petit rayon
local SORTIE = 0.1 -- de combien, à chaque pas, un corps déjà coincé dans un mur en est sorti
local ARETES = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 1, 3 }, { 2, 4 }, { 5, 7 }, { 6, 8 }, { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 } }

local function cle(i: number, k: number): number
	return i * 1000 + k
end

-- Enveloppe convexe.
local function enveloppe(points: { Vector2 }): { Vector2 }?
	table.sort(points, function(a: Vector2, b: Vector2)
		return a.X < b.X or (a.X == b.X and a.Y < b.Y)
	end)
	local function chaine(debut: number, fin: number, sens: number): { Vector2 }
		local pile: { Vector2 } = {}
		for i = debut, fin, sens do
			local p = points[i]
			while #pile >= 2 do
				local a, b = pile[#pile - 1], pile[#pile]
				if (b.X - a.X) * (p.Y - a.Y) - (b.Y - a.Y) * (p.X - a.X) > 1e-9 then
					break
				end
				table.remove(pile)
			end
			table.insert(pile, p)
		end
		table.remove(pile)
		return pile
	end
	local bas, haut = chaine(1, #points, 1), chaine(#points, 1, -1)
	for _, p in haut do
		table.insert(bas, p)
	end
	return if #bas >= 3 then bas else nil
end

-- Coupe un bloc penché entre deux hauteurs, vue de dessus.
local function trancher(coins: { Vector3 }, bas: number, haut: number): { Vector2 }?
	local points: { Vector2 } = {}
	for _, p in coins do
		if p.Y >= bas and p.Y <= haut then
			table.insert(points, Vector2.new(p.X, p.Z))
		end
	end
	for _, arete in ARETES do
		local a, b = coins[arete[1]], coins[arete[2]]
		for _, y in { bas, haut } do
			if (a.Y - y) * (b.Y - y) < 0 then
				local p = a:Lerp(b, (y - a.Y) / (b.Y - a.Y))
				table.insert(points, Vector2.new(p.X, p.Z))
			end
		end
	end
	return if #points >= 3 then enveloppe(points) else nil
end

-- Un bloc, prêt à être comparé à un corps.
function Murs.solide(b: Plan.Bloc): Solide
	local t = b.Taille / 2
	local centre = b.Cadre.Position
	local debout = b.Cadre.UpVector.Y > 0.9999
	local s: Solide = { Bas = centre.Y - t.Y, Haut = centre.Y + t.Y, Rond = 0, X = centre.X, Z = centre.Z, Loin = 0, Contour = nil, Coins = nil, Bloc = b }
	if debout and b.Forme == "Cylindre" then
		s.Rond = t.X
		s.Loin = t.X
		return s
	end
	local coins: { Vector3 }, vus: { Vector2 } = {}, {}
	local bas: number = 1e9
	local haut: number = -1e9
	for i = 0, 7 do
		local p = b.Cadre * Vector3.new(if i % 2 == 0 then -t.X else t.X, if i // 2 % 2 == 0 then -t.Y else t.Y, if i // 4 == 0 then -t.Z else t.Z)
		table.insert(coins, p)
		table.insert(vus, Vector2.new(p.X, p.Z))
		local y: number = p.Y
		if y < bas then
			bas = y
		end
		if y > haut then
			haut = y
		end
	end
	s.Bas, s.Haut = bas, haut
	for _, p in vus do
		s.Loin = math.max(s.Loin, (p - Vector2.new(centre.X, centre.Z)).Magnitude)
	end
	if debout then
		s.Contour = enveloppe(vus)
	else
		s.Coins = coins
	end
	return s
end

-- `corps` : le plus gros qui s'en servira, s'il est plus large qu'un robot. `traverse` : blocs qui ne l'arrêtent pas.
function Murs.nouveau(carte: Plan.Carte, corps: Corps?, traverse: { [Plan.Bloc]: any }?)
	local large = math.max(LARGE, if corps then corps.Rayon + 1.4 else 0)
	local cases: { [number]: { Solide } } = {}
	for _, b in carte.Blocs do
		if not b.Solide or (traverse and traverse[b]) then
			continue
		end
		local s = Murs.solide(b)
		local loin = s.Loin + large
		for i = (s.X - loin) // MAILLE, (s.X + loin) // MAILLE do
			for k = (s.Z - loin) // MAILLE, (s.Z + loin) // MAILLE do
				local liste = cases[cle(i, k)]
				if not liste then
					liste = {}
					cases[cle(i, k)] = liste
				end
				table.insert(liste, s)
			end
		end
	end
	local e: any = carte.Enclos
	local enclos = if e.Rayon then { e.Rayon } else { 0, e.Min.X, e.Max.X, e.Min.Y, e.Max.Y }
	return setmetatable({ Carte = carte, cases = cases, enclos = enclos }, Murs)
end

export type Murs = typeof(Murs.nouveau(nil :: any))

-- De combien sortir de ce solide, vu de dessus, ou nil si on ne le touche pas.
local function sortir(s: Solide, x: number, z: number, bas: number, haut: number, rayon: number): (number?, number)
	if s.Haut <= bas or s.Bas >= haut or s.Bloc.Casse then
		return nil, 0
	end
	local dx, dz = x - s.X, z - s.Z
	if dx * dx + dz * dz >= (s.Loin + rayon) ^ 2 then
		return nil, 0
	end
	if s.Rond > 0 then
		local d = math.sqrt(dx * dx + dz * dz)
		local manque = s.Rond + rayon - d
		if manque <= 0 then
			return nil, 0
		elseif d < 1e-6 then
			return manque, 0
		end
		return dx / d * manque, dz / d * manque
	end
	local contour = s.Contour or (s.Coins and trancher(s.Coins, bas, haut))
	if not contour then
		return nil, 0
	end
	-- Point du contour le plus proche ; dedans si l'on est du même côté de tous les bords.
	local dedans = true
	local record, px, pz, nx, nz = math.huge, 0, 0, 0, 0
	local n = #contour
	for i = 1, n do
		local a, b = contour[i], contour[i % n + 1]
		local ex, ez = b.X - a.X, b.Y - a.Y
		local l = ex * ex + ez * ez
		if l < 1e-9 then
			continue
		end
		if ex * (z - a.Y) - ez * (x - a.X) < 0 then
			dedans = false
		end
		local t = math.clamp(((x - a.X) * ex + (z - a.Y) * ez) / l, 0, 1)
		local qx, qz = a.X + ex * t, a.Y + ez * t
		local d = (x - qx) ^ 2 + (z - qz) ^ 2
		if d < record then
			local r = math.sqrt(l)
			record, px, pz, nx, nz = d, qx, qz, ez / r, -ex / r
		end
	end
	local d = math.sqrt(record)
	if dedans then
		return nx * (rayon + d), nz * (rayon + d)
	elseif d >= rayon then
		return nil, 0
	elseif d < 1e-6 then
		return nx * rayon, nz * rayon
	end
	return (x - px) / d * (rayon - d), (z - pz) / d * (rayon - d)
end

-- Ce solide touche-t-il un corps rond, entre ces deux hauteurs ?
function Murs.touche(s: Solide, x: number, z: number, bas: number, haut: number, rayon: number): boolean
	return sortir(s, x, z, bas, haut, rayon) ~= nil
end

-- Place la plus proche où ce corps ne touche rien. Rend faux si on n'en trouve pas (coincé entre deux murs).
function Murs.degager(self: Murs, p: Vector3, corps: Corps): (Vector3, boolean)
	local x, z = p.X, p.Z
	local bas, haut = p.Y + corps.Bas, p.Y + corps.Haut
	for _ = 1, 8 do
		local touche = false
		local liste = self.cases[cle(x // MAILLE, z // MAILLE)]
		if liste then
			for _, s in liste do
				local dx, dz = sortir(s, x, z, bas, haut, corps.Rayon)
				if dx and dx * dx + dz * dz > 1e-8 then
					x += dx
					z += dz
					touche = true
				end
			end
		end
		-- L'enceinte de la carte (comme Plan.ramener, sans rien allouer).
		local e, bx, bz = self.enclos, x, z
		if e[1] > 0 then
			local loin, permis = math.sqrt(x * x + z * z), e[1] - corps.Bord
			if loin > permis then
				bx, bz = x / loin * permis, z / loin * permis
			end
		else
			bx = math.clamp(x, e[2] + corps.Bord, e[3] - corps.Bord)
			bz = math.clamp(z, e[4] + corps.Bord, e[5] - corps.Bord)
		end
		if math.abs(bx - x) + math.abs(bz - z) > 1e-4 then
			x, z = bx, bz
			touche = true
		end
		if not touche then
			return Vector3.new(x, p.Y, z), true
		end
	end
	return Vector3.new(x, p.Y, z), false
end

-- Ce solide est-il au-dessus ou au-dessous de ce point, vu de dessus ? Rend son bas et son haut à cet endroit.
local function traverse(s: Solide, x: number, z: number): (number?, number?)
	local dx, dz = x - s.X, z - s.Z
	if s.Bloc.Casse or dx * dx + dz * dz > s.Loin * s.Loin then
		return nil, nil
	elseif s.Rond > 0 then
		return s.Bas, s.Haut
	elseif s.Contour then
		local contour = s.Contour
		local n = #contour
		for i = 1, n do
			local a, b = contour[i], contour[i % n + 1]
			if (b.X - a.X) * (z - a.Y) - (b.Y - a.Y) * (x - a.X) < 0 then
				return nil, nil
			end
		end
		return s.Bas, s.Haut
	end
	return Relief.traverse(s.Bloc, x, z)
end

-- Hauteur du sol sous ce point, sans dépasser `haut` ; nil s'il n'y a rien.
function Murs.sol(self: Murs, x: number, z: number, haut: number): number?
	local record: number? = nil
	for _, s in self.cases[cle(x // MAILLE, z // MAILLE)] or {} do
		if not s.Bloc.Barriere then
			local _, h = traverse(s, x, z)
			if h and h <= haut and h > (record or -1e9) then
				record = h
			end
		end
	end
	return record
end

-- Bas du premier obstacle au-dessus de ce corps (plafond, passerelle) ; math.huge s'il n'y en a pas.
function Murs.dessus(self: Murs, p: Vector3, corps: Corps): number
	local record = math.huge
	local tete = p.Y + corps.Haut - 0.6
	for _, s in self.cases[cle(p.X // MAILLE, p.Z // MAILLE)] or {} do
		if s.Bas >= tete and s.Bas < record and sortir(s, p.X, p.Z, tete, 1e6, corps.Rayon - 0.3) then
			record = s.Bas
		end
	end
	return record
end

function Murs.libre(self: Murs, p: Vector3, corps: Corps): boolean
	local q, ok = self:degager(p, corps)
	return ok and (q - p).Magnitude < 0.02 -- entre deux murs trop proches, il est poussé de l'un à l'autre et revient au même point
end

-- Va de `de` à `vers` en ligne droite, glisse le long des murs. Rend où il arrive, et vrai si quelque chose l'a gêné.
function Murs.aller(self: Murs, de: Vector3, vers: Vector3, corps: Corps): (Vector3, boolean)
	local trajet = vers - de
	local plat = math.sqrt(trajet.X * trajet.X + trajet.Z * trajet.Z)
	local n = math.max(1, math.ceil(plat / PAS))
	local pas = trajet / n
	local permis = plat / n + SORTIE
	local x, z = de.X, de.Z
	local gene = false
	for i = 1, n do
		local y = de.Y + pas.Y * i
		local but = Vector3.new(x + pas.X, y, z + pas.Z)
		local q, ok = self:degager(but, corps)
		if (q - but).Magnitude > 1e-3 then
			gene = true
			local dx, dz = q.X - x, q.Z - z
			local d = math.sqrt(dx * dx + dz * dz)
			if not ok then
				-- Coincé : il ne bouge pas, sauf s'il l'était déjà.
				local _, avant = self:degager(Vector3.new(x, y, z), corps)
				if avant then
					continue
				end
			end
			if d > permis then
				-- La sortie est plus loin qu'un pas. S'il était bien placé, elle est de l'autre côté d'un mur : il reste là. S'il était déjà
				-- coincé (il vient de tomber sur un bloc), il en sort doucement.
				if self:libre(Vector3.new(x, y, z), corps) then
					continue
				end
				dx, dz = dx / d * permis, dz / d * permis
			end
			x += dx
			z += dz
		else
			x, z = but.X, but.Z
		end
	end
	return Vector3.new(x, vers.Y, z), gene
end

-- Un corps qui bouge. `bon` : sa dernière place sûre ; `ici` : où il est maintenant, même si c'est dans un mur ; `vitesse` : celle qu'il
-- voudrait. Rend sa vraie place, la vitesse à plat permise, et vrai si un mur le gêne.
function Murs.conduire(self: Murs, bon: Vector3?, ici: Vector3, vitesse: Vector3, dt: number, corps: Corps): (Vector3, Vector3, boolean)
	-- Sans place sûre, ou emmené ailleurs par le serveur : on repart d'ici.
	local depuis = if bon and ((ici - bon) * Vector3.new(1, 0, 1)).Magnitude < 30 then bon else ici
	local place = self:aller(depuis, ici, corps)
	local plat = vitesse * Vector3.new(1, 0, 1)
	local temps = math.clamp(dt, 1 / 60, 0.1) * 1.5
	local arrive, gene = self:aller(place, place + plat * temps, corps)
	if gene then
		plat = (arrive - place) * Vector3.new(1, 0, 1) / temps
	end
	return place, plat, gene
end

return Murs
