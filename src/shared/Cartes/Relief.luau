--!strict
--!native
-- Où un robot peut marcher sur une carte, et par où passer pour rejoindre un point : pour le robot IA et pour vérifier les cartes.
-- Quadrillage calculé d'après les blocs solides. Calcul pur, testé hors de Roblox.

local Pieges = require(script.Parent.Pieges)
local Plan = require(script.Parent.Plan)

local Relief = {}
Relief.__index = Relief

local PAS = 2 -- maille, en studs
Relief.Pas = PAS
Relief.Bas, Relief.Haut = 2.7, 5.7 -- boîte d'un robot, au-dessus de son sol
local LARGE = 4.2 -- place qu'il lui faut autour de lui pour passer sans frotter
local PRES = 5 -- cases
local COIN = 16 -- les solides sont rangés par carrés de ce côté : une case ne regarde que ceux qui sont près d'elle
local VOISINS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local AUTOUR = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }

export type Champ = { [number]: number } -- pas restants jusqu'à la cible, par case

-- Où la verticale (x, z) traverse le bloc : bas et haut, ou nil.
local function traverse(b: Plan.Bloc, x: number, z: number): (number?, number?)
	local p = b.Cadre:PointToObjectSpace(Vector3.new(x, 0, z))
	local d = b.Cadre:VectorToObjectSpace(Vector3.new(0, 1, 0))
	local t = b.Taille / 2
	if b.Forme == "Cylindre" and math.abs(d.Y) > 0.99 then
		if p.X * p.X + p.Z * p.Z > t.X * t.X then
			return nil, nil
		end
		local y = b.Cadre.Position.Y
		return y - t.Y, y + t.Y
	end
	local min: number, max: number = -math.huge, math.huge
	for _, axe in { { p.X, d.X, t.X }, { p.Y, d.Y, t.Y }, { p.Z, d.Z, t.Z } } do
		local a, v, demi = axe[1], axe[2], axe[3]
		if math.abs(v) < 1e-6 then
			if math.abs(a) > demi then
				return nil, nil
			end
		else
			local u, w = (-demi - a) / v, (demi - a) / v
			min = math.max(min, math.min(u, w))
			max = math.min(max, math.max(u, w))
		end
	end
	if min > max then
		return nil, nil
	end
	return min, max
end

Relief.traverse = traverse

local function cle(i: number, k: number): number
	return i * 1000 + k
end

local function case(x: number, z: number): (number, number)
	return math.round(x / PAS), math.round(z / PAS)
end

function Relief.nouveau(carte: Plan.Carte)
	local solides: { [number]: { { Bloc: Plan.Bloc, Rayon: number } } } = {}
	for _, b in carte.Blocs do
		if b.Solide and not b.Barriere then
			local p, t, rayon = b.Cadre.Position, b.Taille / 2, b.Taille.Magnitude / 2 + 0.1
			-- La place qu'il prend, vu de dessus.
			local x = math.abs(b.Cadre.RightVector.X) * t.X + math.abs(b.Cadre.UpVector.X) * t.Y + math.abs(b.Cadre.LookVector.X) * t.Z + 0.1
			local z = math.abs(b.Cadre.RightVector.Z) * t.X + math.abs(b.Cadre.UpVector.Z) * t.Y + math.abs(b.Cadre.LookVector.Z) * t.Z + 0.1
			for i = (p.X - x) // COIN, (p.X + x) // COIN do
				for k = (p.Z - z) // COIN, (p.Z + z) // COIN do
					local coin = solides[cle(i, k)]
					if not coin then
						coin = {}
						solides[cle(i, k)] = coin
					end
					table.insert(coin, { Bloc = b, Rayon = rayon })
				end
			end
		end
	end
	return setmetatable({ carte = carte, solides = solides, colonnes = {} :: any, marche = {} :: any }, Relief)
end

-- Matière au-dessus de cette case : { bas, haut } de chaque bloc.
function Relief.colonne(self: any, i: number, k: number): { { number } }
	local liste = self.colonnes[cle(i, k)]
	if not liste then
		liste = {}
		local x, z = i * PAS, k * PAS
		for _, s in self.solides[cle(x // COIN, z // COIN)] or {} do
			local place = s.Bloc.Cadre.Position
			if not s.Bloc.Casse and (place.X - x) ^ 2 + (place.Z - z) ^ 2 <= s.Rayon * s.Rayon then
				local bas, haut = traverse(s.Bloc, x, z)
				if bas and haut then
					table.insert(liste, { bas, haut })
				end
			end
		end
		self.colonnes[cle(i, k)] = liste
	end
	return liste
end

-- Sol sous un robot venu de la hauteur `y`, ou nil s'il n'y en a pas.
function Relief.sol(self: any, i: number, k: number, y: number): number?
	local h: number? = nil
	for _, s in self:colonne(i, k) do
		if s[2] <= y + Plan.Marche and s[2] > (h or -5) then
			h = s[2]
		end
	end
	return h
end

-- Rien de solide dans un rayon `large` entre ces deux hauteurs au-dessus du sol `h`.
function Relief.libre(self: any, i: number, k: number, h: number, large: number, bas: number, haut: number): boolean
	local n = large // PAS
	for di = -n, n do
		for dk = -n, n do
			if (di * di + dk * dk) * PAS * PAS <= large * large then
				for _, s in self:colonne(i + di, k + dk) do
					if s[1] < h + haut and s[2] > h + bas then
						return false
					end
				end
			end
		end
	end
	return true
end

-- Parcourt tout ce qu'on atteint depuis `depuis` ; garde la hauteur du sol de chaque case dans `marche`.
-- `souffler` : appelé de temps en temps, pour ne pas bloquer le jeu.
function Relief.explorer(self: any, depuis: Vector3, large: number?, bas: number?, haut: number?, souffler: (() -> ())?)
	local i0, k0 = case(depuis.X, depuis.Z)
	self:etendre({ { i0, k0, depuis.Y } }, large, bas, haut, souffler)
end

-- `file` : cases à regarder, et la hauteur d'où l'on y vient.
function Relief.etendre(self: any, file: { { number } }, large: number?, bas: number?, haut: number?, souffler: (() -> ())?)
	local tete = 1
	local portee = (self.carte.Limite + 4) / PAS
	while tete <= #file do
		local i, k, y = file[tete][1], file[tete][2], file[tete][3]
		tete += 1
		if not self.marche[cle(i, k)] and i * i + k * k < portee * portee then
			local h = self:sol(i, k, y)
			if h and not Pieges.evite(self.carte, Vector3.new(i * PAS, h, k * PAS)) and self:libre(i, k, h, large or LARGE, bas or Relief.Bas, haut or Relief.Haut) then
				self.marche[cle(i, k)] = h
				for _, d in VOISINS do
					table.insert(file, { i + d[1], k + d[2], h })
				end
			end
		end
		if souffler and tete % 60 == 0 then
			souffler()
		end
	end
end

-- Des blocs viennent d'être cassés, à moins de `loin` de ce point : on regarde de nouveau où l'on y marche.
function Relief.rouvrir(self: any, p: Vector3, loin: number)
	local ci, ck = case(p.X, p.Z)
	local n = math.ceil(loin / PAS) + 1
	local m = n + math.ceil(LARGE / PAS)
	for di = -n, n do
		for dk = -n, n do
			self.colonnes[cle(ci + di, ck + dk)] = nil
		end
	end
	local file = {}
	for di = -m - 1, m + 1 do
		for dk = -m - 1, m + 1 do
			local bord = math.max(math.abs(di), math.abs(dk)) > m
			if not bord then
				self.marche[cle(ci + di, ck + dk)] = nil
			end
		end
	end
	for di = -m - 1, m + 1 do
		for dk = -m - 1, m + 1 do
			local h = self.marche[cle(ci + di, ck + dk)]
			if h then
				for _, d in VOISINS do
					table.insert(file, { ci + di + d[1], ck + dk + d[2], h })
				end
			end
		end
	end
	self:etendre(file)
end

-- Où l'on marche en ce moment, pour y revenir (`reprendre`) quand tout sera réparé.
function Relief.garder(self: any)
	self.origine = table.clone(self.marche)
end

function Relief.reprendre(self: any)
	if self.origine then
		self.marche, self.colonnes = table.clone(self.origine), {}
	end
end

-- Case où l'on marche la plus proche de ce point, à quelques cases près : du milieu de la lave, il trouve encore le bord.
function Relief.proche(self: any, p: Vector3): (number?, number?)
	local i, k = case(p.X, p.Z)
	local ci, ck, record = nil, nil, math.huge
	for di = -PRES, PRES do
		for dk = -PRES, PRES do
			local d = di * di + dk * dk
			if d < record and self.marche[cle(i + di, k + dk)] then
				ci, ck, record = i + di, k + dk, d
			end
		end
	end
	return ci, ck
end

-- Distance de chaque case à `cible`, en marchant ; nil si elle n'est pas à portée. `moi` : celui qui veut y aller ; on s'arrête un peu
-- après l'avoir rejoint, sans parcourir toute la carte.
function Relief.champ(self: any, cible: Vector3, moi: Vector3?): Champ?
	local i, k = self:proche(cible)
	if not i then
		return nil
	end
	local marche = self.marche
	local champ: Champ = { [cle(i, k)] = 0 }
	local file, tete = { i, k }, 1
	local depart: number? = nil
	if moi then
		local mi, mk = self:proche(moi)
		depart = if mi and mk then cle(mi, mk) else nil
	end
	local assez = math.huge
	while tete < #file do
		local a, b = file[tete], file[tete + 1]
		tete += 2
		local ici = cle(a, b)
		if ici == depart then
			assez = champ[ici] + 12
		elseif champ[ici] > assez then
			break
		end
		for _, d in VOISINS do
			local autre = cle(a + d[1], b + d[2])
			local h = marche[autre]
			-- D'elle, on monte ou on descend jusqu'ici.
			if h and not champ[autre] and marche[ici] <= h + Plan.Marche then
				champ[autre] = champ[ici] + 1
				table.insert(file, a + d[1])
				table.insert(file, b + d[2])
			end
		end
	end
	return champ
end

-- Prochain point à rejoindre depuis `moi`, trois pas plus loin sur le chemin.
function Relief.suivant(self: any, champ: Champ, moi: Vector3): Vector3?
	local i, k = self:proche(moi)
	if not i or not k or not champ[cle(i, k)] then
		return nil
	end
	for _ = 1, 3 do
		local record, ni, nk = champ[cle(i, k)], i, k
		for _, d in AUTOUR do
			local reste = champ[cle(i + d[1], k + d[2])]
			-- En biais, les deux cases de côté doivent être libres aussi.
			if reste and reste < record and champ[cle(i + d[1], k)] and champ[cle(i, k + d[2])] then
				record, ni, nk = reste, i + d[1], k + d[2]
			end
		end
		i, k = ni, nk
	end
	return Vector3.new(i * PAS, self.marche[cle(i, k)], k * PAS)
end

-- Rien n'arrête un robot en ligne droite entre ces deux points.
function Relief.degage(self: any, a: Vector3, b: Vector3): boolean
	local n = math.ceil((b - a).Magnitude / PAS)
	for j = 0, n do
		local p = a:Lerp(b, j / math.max(n, 1))
		local i, k = case(p.X, p.Z)
		if not self.marche[cle(i, k)] then
			return false
		end
	end
	return true
end

return Relief
