--!strict
--!native
-- Ce qu'un robot géant (combat de boss) peut casser sur une carte : le décor rangé en éléments, chacun d'un seul tenant (une pièce et ses
-- lampes, une patte de la carcasse géante, un pan de mur avec sa plinthe...). Le sol, ses marches, l'enceinte, ses gradins et les plafonds
-- tiennent toujours : sans eux, on sortirait de la carte. Un élément qui ne repose plus sur rien tombe aussi.
-- Le serveur décide (DemolitionService) ; chaque écran fait tomber les morceaux (EboulementController). Les deux font le même calcul :
-- un élément a le même numéro partout. Calcul pur, testé hors de Roblox. Toutes les places sont vues du centre de la carte.

local Plan = require(script.Parent.Plan)
local Murs = require(script.Parent.Murs)
local AbysseFiche = require(script.Parent.AbysseFiche)
local BanquiseFiche = require(script.Parent.BanquiseFiche)
local DecorFiche = require(script.Parent.DecorFiche)
local ForgeFiche = require(script.Parent.ForgeFiche)
local GareFiche = require(script.Parent.GareFiche)
local LuneFiche = require(script.Parent.LuneFiche)
local TempeteFiche = require(script.Parent.TempeteFiche)
local UsineFiche = require(script.Parent.UsineFiche)

local V, C = Vector3.new, CFrame.new

export type Boite = { Cadre: CFrame, Taille: Vector3, Loin: number, X: number, Z: number }
export type Element = {
	Blocs: { number }, -- rangs dans la carte ; de même pour la suite
	Pieces: { number },
	Robot: number?,
	Segments: { number }, -- ceux de ce robot
	Lampes: { number },
	Coulees: { number },
	Gerbes: { number },
	Corps: { Murs.Solide }, -- ce que le géant touche
	Vue: { Boite }, -- ce qu'on en voit
	Centre: Vector3,
	Loin: number, -- rayon autour du centre, vu de dessus
	Bas: number,
	Haut: number,
	Tient: boolean, -- posé au sol, contre l'enceinte ou au plafond
	Voisins: { number }, -- éléments qu'il touche
}

local Demolition = {}

local SOL = Plan.Marche + 0.05 -- plus bas, c'est du sol : on marche dessus
local TERRASSE = 4.85 -- une marche large est encore du sol
local LARGE = 40 -- studs : à partir de là, une marche est large
local ETENDU = 150 -- plus long que ça, il fait partie du bâtiment
local ENTRE = 14 -- une pièce posée sur l'enceinte ne se casse que si elle avance d'autant dans l'arène
local JOINT = 0.6 -- deux choses à cette distance se tiennent
local PEINTURE = 0.35 -- plus bas, un bloc léger est peint au sol
local AUTOUR = 3 -- une lampe à cette distance d'un élément s'éteint avec lui

-- Boîte qui entoure chaque pièce du décor, dans son repère.
local BOITES: { [string]: { Centre: Vector3, Taille: Vector3 } } = {}
for _, fiche in { DecorFiche, ForgeFiche, AbysseFiche, BanquiseFiche, GareFiche, UsineFiche, TempeteFiche, LuneFiche } :: { any } do
	for _, p in fiche.Pieces do
		local a, b = p.Centre - p.Taille / 2, p.Centre + p.Taille / 2
		local avant = BOITES[p.Segment]
		if avant then
			a, b = a:Min(avant.Centre - avant.Taille / 2), b:Max(avant.Centre + avant.Taille / 2)
		end
		BOITES[p.Segment] = { Centre = (a + b) / 2, Taille = b - a }
	end
end

local function boite(cadre: CFrame, taille: Vector3): Boite
	return { Cadre = cadre, Taille = taille, Loin = taille.Magnitude / 2, X = cadre.X, Z = cadre.Z }
end

local function vueDe(p: Plan.Piece): Boite
	local b = BOITES[p.Nom]
	return boite(p.Cadre * C(b.Centre * p.Taille), b.Taille * p.Taille)
end

-- Deux boîtes à moins de `marge` l'une de l'autre (axes séparateurs).
local function proches(a: Boite, b: Boite, marge: number): boolean
	local assez = a.Loin + b.Loin + marge
	if math.abs(a.X - b.X) > assez or math.abs(a.Z - b.Z) > assez then
		return false -- presque toujours : de simples nombres suffisent
	end
	local ecart = b.Cadre.Position - a.Cadre.Position
	if ecart.Magnitude > assez then
		return false
	end
	local A, B = { a.Cadre.XVector, a.Cadre.YVector, a.Cadre.ZVector }, { b.Cadre.XVector, b.Cadre.YVector, b.Cadre.ZVector }
	local ta, tb = a.Taille / 2, b.Taille / 2
	local function separe(axe: Vector3): boolean
		local ra = math.abs(axe:Dot(A[1])) * ta.X + math.abs(axe:Dot(A[2])) * ta.Y + math.abs(axe:Dot(A[3])) * ta.Z
		local rb = math.abs(axe:Dot(B[1])) * tb.X + math.abs(axe:Dot(B[2])) * tb.Y + math.abs(axe:Dot(B[3])) * tb.Z
		return math.abs(ecart:Dot(axe)) > ra + rb + marge
	end
	for i = 1, 3 do
		if separe(A[i]) or separe(B[i]) then
			return false
		end
	end
	for i = 1, 3 do
		for k = 1, 3 do
			local axe = A[i]:Cross(B[k])
			if axe.Magnitude > 1e-3 and separe(axe.Unit) then
				return false
			end
		end
	end
	return true
end

-- Distance d'un point à une boîte ; 0 dedans.
local function distance(b: Boite, p: Vector3): number
	local q, t = b.Cadre:PointToObjectSpace(p), b.Taille / 2
	return V(math.max(math.abs(q.X) - t.X, 0), math.max(math.abs(q.Y) - t.Y, 0), math.max(math.abs(q.Z) - t.Z, 0)).Magnitude
end

-- De combien ce point est à l'intérieur de l'enceinte ; négatif dehors.
local function dedans(c: Plan.Carte, p: Vector3): number
	local e: any = c.Enclos
	if e.Rayon then
		return e.Rayon - math.sqrt(p.X * p.X + p.Z * p.Z)
	end
	return math.min(p.X - e.Min.X, e.Max.X - p.X, p.Z - e.Min.Y, e.Max.Y - p.Z)
end

-- Jusqu'où une boîte avance dans l'arène.
local function avance(c: Plan.Carte, b: Boite): number
	local record = dedans(c, b.Cadre.Position)
	for _, x in { -1, 0, 1 } do
		for _, z in { -1, 0, 1 } do
			record = math.max(record, dedans(c, b.Cadre * V(x * b.Taille.X / 2, 0, z * b.Taille.Z / 2)))
		end
	end
	return record
end

local function dansArene(c: Plan.Carte, b: Boite): boolean
	return dedans(c, b.Cadre.Position) > 0 or avance(c, b) >= ENTRE
end

local function volume(b: Boite): number
	return b.Taille.X * b.Taille.Y * b.Taille.Z
end

local faites: { [Plan.Carte]: { Element } } = {}

local function ranger(c: Plan.Carte): { Element }
	local liste: { Element } = {}
	local fixes: { { Boite: Boite, Sol: boolean } } = {} -- ce qui tient toujours ; `Sol` : sol ou plafond
	local haut = if c.Toits then c.Toits.Haut else c.Plafond
	local rangPiece: { [Plan.Piece]: number }, rangRobot: { [Plan.Robot]: number } = {}, {}
	for i, p in c.Pieces do
		rangPiece[p] = i
	end
	for i, r in c.Robots do
		rangRobot[r] = i
	end
	local function nouveau(): Element
		local e: Element = {
			Blocs = {}, Pieces = {}, Robot = nil, Segments = {}, Lampes = {}, Coulees = {}, Gerbes = {}, Corps = {}, Vue = {},
			Centre = V(0, 0, 0), Loin = 0, Bas = 0, Haut = 0, Tient = false, Voisins = {},
		}
		table.insert(liste, e)
		return e
	end

	-- 1. Ce qu'on peut toucher : pièces, pattes et corps des robots, blocs solides.
	local parPiece: { [Plan.Piece]: Element } = {}
	local parRobot: { [Plan.Robot]: { [number]: Element } } = {}
	local contours: { Element } = {} -- contours posés à la main, autour d'un robot assis
	local dePiece: { [Plan.Piece]: { number } } = {}
	for i, b in c.Blocs do
		local source = Plan.source(b)
		if source and source.Piece then
			dePiece[source.Piece] = dePiece[source.Piece] or {}
			table.insert(dePiece[source.Piece], i)
		end
	end
	for _, p in c.Pieces do
		local rangs = dePiece[p]
		local vue = vueDe(p)
		if not rangs then
			continue
		end
		local haut = -1e9
		for _, i in rangs do
			haut = math.max(haut, Murs.solide(c.Blocs[i]).Haut)
		end
		if haut <= SOL or not dansArene(c, vue) then
			for _, i in rangs do
				table.insert(fixes, { Boite = boite(c.Blocs[i].Cadre, c.Blocs[i].Taille), Sol = haut <= SOL })
			end
			continue
		end
		local e = nouveau()
		e.Pieces, e.Blocs, e.Vue = { rangPiece[p] }, rangs, { vue }
		parPiece[p] = e
	end
	for i, b in c.Blocs do
		local source = Plan.source(b)
		if not b.Solide or b.Barriere or b.Toit == "Bas" or b.Baril or (source and source.Piece) then
			continue -- le plafond ordinaire n'est pas là pendant un combat de boss
		end
		local ici = boite(b.Cadre, b.Taille)
		local s = Murs.solide(b)
		local robot = if source then source.Robot else nil
		if robot then
			if not dansArene(c, boite(robot.Cadre, V(1, 1, 1))) then
				continue
			end
			local rang = (source :: Plan.Source).Patte :: number
			local parties = parRobot[robot] or {}
			parRobot[robot] = parties
			local e = parties[rang]
			if not e then
				e = nouveau()
				e.Robot = rangRobot[robot]
				parties[rang] = e
				-- Segments : le corps, la tête, la tourelle et le canon, puis trois par patte. Une patte seule n'a que les siens.
				local debut = if robot.Genre == "Patte" then 0 elseif rang == 0 then 0 else 4 + (rang - 1) * 3
				for k = 1, if rang == 0 then 4 else 3 do
					table.insert(e.Segments, debut + k)
				end
			end
			table.insert(e.Blocs, i)
			table.insert(e.Vue, ici)
			continue
		end
		local plafond = haut ~= nil and s.Bas >= haut - 0.5
		local sol = s.Haut <= SOL or (s.Haut <= TERRASSE and s.Bas <= 0.05 and math.min(b.Taille.X, b.Taille.Z) >= LARGE)
		if sol or plafond or math.max(b.Taille.X, b.Taille.Z) > ETENDU or not dansArene(c, ici) then
			table.insert(fixes, { Boite = ici, Sol = sol or plafond })
			continue
		end
		local e = nouveau()
		e.Blocs, e.Vue = { i }, { ici }
		if b.Contour then
			table.insert(contours, e)
		end
	end

	-- 2. Robots posés dans un contour à part, pièces sans contour : ce qui pousse au sol se piétine, le reste tient à ses voisins.
	for _, r in c.Robots do
		if not parRobot[r] then
			for _, e in contours do
				if (e.Vue[1].Cadre.Position - r.Cadre.Position).Magnitude < e.Vue[1].Taille.Y then
					e.Robot = rangRobot[r]
					for k in r.Segments do
						table.insert(e.Segments, k)
					end
				end
			end
		end
	end
	local suspendues: { [Element]: boolean } = {}
	local animees: { Plan.Piece } = {}
	for _, p in c.Pieces do
		if parPiece[p] or dePiece[p] then
			continue
		end
		local vue = vueDe(p)
		if p.Anime == "Train" or p.Anime == "Tapis" or p.Anime == "Convoi" or vue.Cadre.Position.Y + vue.Taille.Y / 2 <= SOL then
			continue -- le train et ce qui voyage sur un tapis ne sont pas du décor ; une congère, c'est du sol
		end
		if p.Anime and p.Anime ~= "Onde" then
			table.insert(animees, p)
		elseif dedans(c, p.Cadre.Position) > 0 and math.max(vue.Taille.X, vue.Taille.Z) < ETENDU then
			local e = nouveau()
			e.Pieces, e.Vue = { rangPiece[p] }, { vue }
			if p.Cadre.Position.Y < 1 then
				-- Corail, algue : un petit cylindre à écraser.
				local large = math.min(vue.Taille.X, vue.Taille.Z)
				table.insert(e.Corps, Murs.solide({ Forme = "Cylindre", Cadre = C(vue.Cadre.Position), Taille = V(large, vue.Taille.Y, large), Matiere = "Sand", Teinte = Plan.Acier, Solide = true }))
			else
				suspendues[e] = true
			end
		end
	end
	for _, e in liste do
		for _, i in e.Blocs do
			table.insert(e.Corps, Murs.solide(c.Blocs[i]))
		end
	end

	-- 3. Ce qui va avec : plinthes, bagues, enseignes, lampes, métal qui coule. Chacun suit ce qui le touche de plus près.
	local function hotes(ici: Boite, marge: number, tous: boolean?): { Element }
		local trouves: { Element } = {}
		local choix: Element? = nil
		local record, petit = math.huge, math.huge
		local p = ici.Cadre.Position
		local function noter(b: Boite, e: Element?)
			if proches(b, ici, marge) then
				if tous and e then
					table.insert(trouves, e)
				end
				local d, v = distance(b, p), volume(b)
				if d < record - 0.05 or (d < record + 0.05 and v < petit) then
					record, petit, choix = math.min(d, record), v, e
				end
			end
		end
		for _, x in fixes do
			if not x.Sol then
				noter(x.Boite, nil)
			end
		end
		for _, e in liste do
			if not suspendues[e] then
				for _, b in e.Vue do
					noter(b, e)
				end
			end
		end
		return if tous then trouves elseif choix then { choix } else {}
	end
	for i, b in c.Blocs do
		local ici = boite(b.Cadre, b.Taille)
		if b.Solide or b.Toit == "Bas" or b.Baril or math.max(b.Taille.X, b.Taille.Y, b.Taille.Z) > ETENDU or not dansArene(c, ici) or b.Cadre.Position.Y + b.Taille.Y / 2 <= PEINTURE then
			continue
		end
		for _, e in hotes(ici, JOINT, b.Forme == "Cylindre" and b.Matiere == "Neon") do
			table.insert(e.Blocs, i)
		end
	end
	for _, p in animees do
		for _, e in hotes(vueDe(p), 0) do
			table.insert(e.Pieces, rangPiece[p])
		end
	end
	for i, l in c.Lampes do
		if dedans(c, l.Place) > 0 and not (l.Tube or (haut and l.Place.Y > haut - 8)) then -- celles du plafond restent
			for _, e in hotes(boite(C(l.Place), V(0.2, 0.2, 0.2)), AUTOUR) do
				table.insert(e.Lampes, i)
			end
		end
	end
	for i, k in c.Coulees do
		if k.Chute then
			for _, e in hotes(boite(k.Cadre, k.Taille), JOINT, true) do
				table.insert(e.Coulees, i)
			end
		end
	end
	for i, g in c.Gerbes do
		for _, e in hotes(boite(C(g.Place), V(1, 1, 1)), AUTOUR, not g.Coup) do
			table.insert(e.Gerbes, i)
		end
	end

	-- 4. Qui tient à quoi. Ce qui flottait dès le début (retenu par un câble qu'on ne voit pas) ne tombe pas.
	for _, e in liste do
		local a: Vector3, b: Vector3 = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
		for _, x in e.Vue do
			local t, cf = x.Taille / 2, x.Cadre
			local demi = V(
				math.abs(cf.XVector.X) * t.X + math.abs(cf.YVector.X) * t.Y + math.abs(cf.ZVector.X) * t.Z,
				math.abs(cf.XVector.Y) * t.X + math.abs(cf.YVector.Y) * t.Y + math.abs(cf.ZVector.Y) * t.Z,
				math.abs(cf.XVector.Z) * t.X + math.abs(cf.YVector.Z) * t.Y + math.abs(cf.ZVector.Z) * t.Z
			)
			a, b = a:Min(cf.Position - demi) :: Vector3, b:Max(cf.Position + demi) :: Vector3
		end
		e.Centre, e.Bas, e.Haut = (a + b) / 2, a.Y, b.Y
		e.Loin = V((b.X - a.X) / 2, 0, (b.Z - a.Z) / 2).Magnitude
		for _, x in e.Vue do
			for _, f in fixes do
				if proches(x, f.Boite, JOINT) then
					e.Tient = true
					break
				end
			end
		end
	end
	-- D'abord de loin, avec de simples nombres : presque toutes les paires s'arrêtent là.
	local xs: { number }, zs: { number }, larges: { number } = {}, {}, {}
	for i, e in liste do
		xs[i], zs[i], larges[i] = e.Centre.X, e.Centre.Z, e.Loin + JOINT
	end
	for i, e in liste do
		local x0, z0, large = xs[i], zs[i], larges[i]
		for k = i + 1, #liste do
			local assez = large + larges[k]
			if math.abs(xs[k] - x0) > assez or math.abs(zs[k] - z0) > assez then
				continue
			end
			local autre = liste[k]
			local touche = false
			for _, x in e.Vue do
				for _, y in autre.Vue do
					touche = touche or proches(x, y, JOINT)
				end
			end
			if touche then
				table.insert(e.Voisins, k)
				table.insert(autre.Voisins, i)
			end
		end
	end
	for _, i in Demolition.perdus(liste, {}) do
		liste[i].Tient = true
	end
	return liste
end

-- Éléments debout qui ne tiennent plus à rien. `casses` : ceux qui le sont déjà, par numéro.
function Demolition.perdus(liste: { Element }, casses: { [number]: any }): { number }
	local tenus: { [number]: boolean }, file: { number } = {}, {}
	for i, e in liste do
		if e.Tient and not casses[i] then
			tenus[i] = true
			table.insert(file, i)
		end
	end
	local tete = 1
	while tete <= #file do
		for _, k in liste[file[tete]].Voisins do
			if not tenus[k] and not casses[k] then
				tenus[k] = true
				table.insert(file, k)
			end
		end
		tete += 1
	end
	local perdus = {}
	for i in liste do
		if not tenus[i] and not casses[i] then
			table.insert(perdus, i)
		end
	end
	return perdus
end

-- Les éléments d'une carte, toujours dans le même ordre.
function Demolition.elements(c: Plan.Carte): { Element }
	local liste = faites[c]
	if not liste then
		liste = ranger(c)
		faites[c] = liste
	end
	return liste
end

-- Blocs qu'un géant traverse, puisqu'il les casse.
function Demolition.fragiles(c: Plan.Carte): { [Plan.Bloc]: any }
	local fragiles: { [Plan.Bloc]: any } = {}
	for i, e in Demolition.elements(c) do
		for _, b in e.Blocs do
			if c.Blocs[b].Solide then
				fragiles[c.Blocs[b]] = i
			end
		end
	end
	for _, b in c.Blocs do
		if b.Baril and b.Solide then
			fragiles[b] = 0 -- il marche dessus, et il explose (PiegeService)
		end
	end
	return fragiles
end

-- Éléments debout que touche un cylindre debout, posé en `p` : de `bas` à `haut` au-dessus de lui.
function Demolition.touches(liste: { Element }, casses: { [number]: any }, p: Vector3, rayon: number, bas: number, haut: number): { number }
	local touches = {}
	for i, e in liste do
		if casses[i] or e.Haut <= p.Y + bas or e.Bas >= p.Y + haut then
			continue
		end
		local dx, dz = p.X - e.Centre.X, p.Z - e.Centre.Z
		if dx * dx + dz * dz >= (e.Loin + rayon) ^ 2 then
			continue
		end
		for _, s in e.Corps do
			if Murs.touche(s, p.X, p.Z, p.Y + bas, p.Y + haut, rayon) then
				table.insert(touches, i)
				break
			end
		end
	end
	return touches
end

-- Le trait qui part de `de` et va jusqu'à `de + vers` traverse-t-il cette boîte, centrée à l'origine ? `demi` : la moitié de ses côtés.
local function traverse(de: Vector3, vers: Vector3, demi: Vector3): boolean
	-- La part du trait qui est entre les deux faces, sur chaque axe.
	local debut: number = 0
	local fin: number = 1
	local places, pas, moities = { de.X, de.Y, de.Z }, { vers.X, vers.Y, vers.Z }, { demi.X, demi.Y, demi.Z }
	for n = 1, 3 do
		if math.abs(pas[n]) < 1e-6 then
			if math.abs(places[n]) > moities[n] then
				return false
			end
		else
			local un, deux = (-moities[n] - places[n]) / pas[n], (moities[n] - places[n]) / pas[n]
			local entree, sortie = math.min(un, deux), math.max(un, deux)
			if entree > debut then
				debut = entree
			end
			if sortie < fin then
				fin = sortie
			end
			if debut > fin then
				return false
			end
		end
	end
	return true
end

-- Éléments debout que traverse le trait de `a` à `b`, à `rayon` près : ils cachent l'un à l'autre.
function Demolition.entre(liste: { Element }, casses: { [number]: any }, a: Vector3, b: Vector3, rayon: number): { number }
	local entre = {}
	for i, e in liste do
		for _, x in if casses[i] then {} else e.Vue do
			local de = x.Cadre:PointToObjectSpace(a)
			if traverse(de, x.Cadre:PointToObjectSpace(b) - de, x.Taille / 2 + Vector3.one * rayon) then
				table.insert(entre, i)
				break
			end
		end
	end
	return entre
end

-- Marque les blocs de cet élément : ils n'arrêtent plus personne (Murs), ou de nouveau.
function Demolition.marquer(c: Plan.Carte, i: number, oui: boolean)
	local e = Demolition.elements(c)[i]
	for _, b in if e then e.Blocs else {} do
		c.Blocs[b].Casse = if oui or not Plan.present(c, c.Blocs[b].Toit) then true else nil
	end
end

-- Ce qui est cassé, en un texte court : quatre éléments par caractère.
function Demolition.ecrire(casses: { [number]: any }, nombre: number): string
	local texte = {}
	for i = 1, nombre, 4 do
		local n = 0
		for k = 0, 3 do
			if casses[i + k] then
				n += 2 ^ k
			end
		end
		table.insert(texte, string.format("%x", n))
	end
	return table.concat(texte)
end

function Demolition.lire(texte: any): { [number]: boolean }
	local casses: { [number]: boolean } = {}
	if typeof(texte) == "string" then
		local chiffres = texte :: string
		for c = 1, #chiffres do
			local n = tonumber(chiffres:sub(c, c), 16) or 0
			for k = 0, 3 do
				if n // 2 ^ k % 2 == 1 then
					casses[(c - 1) * 4 + k + 1] = true
				end
			end
		end
	end
	return casses
end

return Demolition
