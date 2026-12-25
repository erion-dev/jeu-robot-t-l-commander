--!strict
-- La particularité de chaque carte : lave qui brûle, tremplins, barils qui explosent, pannes de courant, passages dans les murs, train,
-- tapis roulants, presses, foudre.
-- Où et quand ça agit : le même calcul pour le serveur (PiegeService, qui décide des dégâts), pour ceux qui conduisent un robot (Conduite) et
-- pour les écrans (PiegesController). Places vues du centre de la carte, au niveau des pieds. Calcul pur, testé hors de Roblox.

local Plan = require(script.Parent.Plan)

local Pieges = {
	-- Un pied dans la lave : tous les `Rythme` secondes, une patte et le corps brûlent. Trois secondes dedans, et on perd une première patte.
	Lave = { Rythme = 0.4, Corps = 4, Patte = 6, Tete = 5 }, -- `Tete` : seulement quand le corps n'est plus que du métal fondu
	-- Tremplin : on marche dessus, il lance en l'air, assez haut pour écraser quelqu'un en retombant.
	Tremplin = { Rayon = 5.4, Vitesse = 44 },
	-- Baril : le moindre choc allume la mèche. Il blesse tout le monde, même celui qui a tiré.
	Baril = { Meche = 0.28, Rayon = 18, Plein = 6, Corps = 30, Tete = 7, Patte = 15, Vitre = 26, Choc = 48, Poussee = 34, Haut = 24, Retour = 26 },
	Passage = { Large = 5.6, Pres = 5.4, Sortie = 9 },
	-- Le train : on l'entend `Alerte` secondes avant. Il ne freine pas.
	Train = { Corps = 46, Tete = 16, Patte = 34, Vitre = 60, Choc = 100, Poussee = 46, Haut = 40, Repit = 1.2 },
	-- Tapis roulant : il porte ce qui est posé dessus. À contresens, on avance encore, mais lentement.
	Tapis = { Vitesse = 7 },
	-- Presse : elle tremble `Alerte` secondes, tombe, reste posée, remonte. `Large` et `Long` : moitiés du bélier ; `Course` : sa montée.
	Presse = {
		Cycle = 7, Alerte = 1.2, Chute = 0.16, Pose = 0.5, Montee = 1.8, Large = 14, Long = 8.4, Haut = 26, Course = 19,
		Corps = 46, Tete = 16, Patte = 32, Vitre = 60, Choc = 100, Poussee = 34, Repit = 1.2,
	},
	-- Foudre : un cercle au sol, puis elle tombe. Une partie vise les robots : qui reste sur place la prend.
	Foudre = { Alerte = 1.7, Rayon = 12, Plein = 4, Coups = 3, Corps = 32, Tete = 10, Patte = 18, Vitre = 40, Choc = 90, Poussee = 26, Haut = 20 },
}

local PLAT = Vector3.new(1, 0, 1)

-- Dans la lave ? Seulement les pieds dedans : en l'air ou sur un pont, on ne risque rien.
function Pieges.lave(c: Plan.Carte, p: Vector3): boolean
	for _, l in c.Laves do
		local q = l.Cadre:PointToObjectSpace(p)
		if math.abs(q.X) < l.Large / 2 and math.abs(q.Z) < l.Long / 2 and q.Y < 1 and q.Y > -3 then
			return true
		end
	end
	return false
end

-- Par où en sortir au plus court (vers le bord où il allait, s'il allait franchement d'un côté) ; nil : il n'est pas dedans.
function Pieges.bord(c: Plan.Carte, p: Vector3, voulu: Vector3): Vector3?
	for _, l in c.Laves do
		if Pieges.lave(c, p) and math.abs(l.Cadre:PointToObjectSpace(p).Z) < l.Long / 2 then
			local q = l.Cadre:PointToObjectSpace(p)
			if math.abs(q.X) < l.Large / 2 then
				local cote = voulu:Dot(l.Cadre.RightVector)
				return l.Cadre.RightVector * (if math.abs(cote) > 0.5 then math.sign(cote) elseif q.X >= 0 then 1 else -1)
			end
		end
	end
	return nil
end

-- Le tremplin sur lequel on vient de poser le pied.
function Pieges.tremplin(c: Plan.Carte, p: Vector3): number?
	for i, t in c.Tremplins do
		local ecart = p - t
		if (ecart * PLAT).Magnitude < Pieges.Tremplin.Rayon and math.abs(ecart.Y) < 1.5 then
			return i
		end
	end
	return nil
end

-- Il marche contre un passage : la place d'où il ressort, dans le même sens. `vers` : où il va, longueur 1 au plus.
function Pieges.passage(c: Plan.Carte, p: Vector3, vers: Vector3): Vector3?
	local x = Pieges.Passage
	for _, entree in c.Passages do
		local q = entree.Cadre:PointToObjectSpace(p)
		if math.abs(q.X) < x.Large and q.Z > -x.Pres and q.Z < 1 and math.abs(q.Y) < 6 and vers:Dot(entree.Cadre.LookVector) < -0.4 then
			local sortie = c.Passages[entree.Vers].Cadre
			return (sortie * CFrame.new(-q.X * 0.6, 0, -x.Sortie)).Position
		end
	end
	return nil
end

-- Est-il passé d'un bout à l'autre d'un passage ? Pour le serveur, qui surveille les déplacements.
function Pieges.relie(c: Plan.Carte, avant: Vector3, ici: Vector3): boolean
	for _, entree in c.Passages do
		if (avant - entree.Cadre.Position).Magnitude < 26 and (ici - c.Passages[entree.Vers].Cadre.Position).Magnitude < 26 then
			return true
		end
	end
	return false
end

-- Panne de courant : 0 tout est allumé, 1 il fait noir. `t` : heure du serveur.
function Pieges.noir(c: Plan.Carte, t: number): number
	local x = c.Panne
	if not x then
		return 0
	end
	local u = t % x.Toutes - (x.Toutes - x.Duree)
	if u < 0 then
		return 0
	elseif u < 0.9 then
		-- Les tubes hésitent, puis lâchent.
		return if u % 0.3 < 0.13 then 0.75 else 0.1
	elseif u > x.Duree - 0.7 then
		return if u % 0.24 < 0.1 then 0.15 else 0.8
	end
	return 1
end

-- Le train : où est son nez le long de sa voie (nil : il n'est pas là), dans quel sens il roule, et secondes avant qu'il entre (nil : passé).
function Pieges.train(c: Plan.Carte, t: number): (number?, number, number?)
	local x = c.Train
	if not x then
		return nil, 1, nil
	end
	local tour = t // x.Toutes
	local u = t % x.Toutes
	local sens = if tour % 2 == 0 then 1 else -1
	local parcours = x.Course * 2 + x.Long
	if u < x.Alerte then
		return nil, sens, x.Alerte - u
	end
	local nez = -x.Course + (u - x.Alerte) * x.Vitesse
	return if nez < -x.Course + parcours then nez * sens else nil, sens, nil
end

-- Le train passe-t-il sur quelqu'un d'à peu près cette largeur, à cet instant ?
function Pieges.fauche(c: Plan.Carte, p: Vector3, t: number, large: number): boolean
	local x = c.Train
	local nez, sens = Pieges.train(c, t)
	if not x or not nez then
		return false
	end
	local q = x.Cadre:PointToObjectSpace(p)
	local devant = (nez - q.X) * sens -- studs entre son nez et lui, comptés vers la queue
	return math.abs(q.Z) < x.Large / 2 + large and q.Y < x.Haut and q.Y > -4 and devant > -large and devant < x.Long + large
end

-- Vitesse du tapis roulant sous ces pieds ; zéro ailleurs, ou en l'air.
function Pieges.tapis(c: Plan.Carte, p: Vector3): Vector3
	for _, l in c.Tapis do
		local q = l.Cadre:PointToObjectSpace(p)
		if math.abs(q.X) < l.Large / 2 and math.abs(q.Z) < l.Long / 2 and q.Y < 1 and q.Y > -2 then
			return l.Cadre.LookVector * Pieges.Tapis.Vitesse
		end
	end
	return Vector3.zero
end

-- Où en est cette presse : hauteur du bélier (0 posé, 1 en haut), et secondes avant qu'il touche le sol (nil : rien d'annoncé).
function Pieges.presse(x: { Phase: number, Bloc: Plan.Bloc? }, t: number): (number, number?)
	if x.Bloc and x.Bloc.Casse then
		return 1, nil
	end
	local r = Pieges.Presse
	local u = (t + x.Phase) % r.Cycle
	if u < r.Alerte then
		return 1, r.Alerte + r.Chute - u
	end
	u -= r.Alerte
	if u < r.Chute then
		return 1 - (u / r.Chute) ^ 2, r.Chute - u
	end
	u -= r.Chute
	if u < r.Pose then
		return 0, nil
	end
	u = math.min((u - r.Pose) / r.Montee, 1)
	return u * u * (3 - 2 * u), nil
end

-- La presse posée sur quelqu'un d'à peu près cette largeur, à cet instant.
function Pieges.ecrase(c: Plan.Carte, p: Vector3, t: number, large: number): number?
	local r = Pieges.Presse
	for i, x in c.Presses do
		local q = x.Cadre:PointToObjectSpace(p)
		if math.abs(q.X) < r.Large + large and math.abs(q.Z) < r.Long + large and q.Y < r.Haut and q.Y > -4 and Pieges.presse(x, t) == 0 then
			return i
		end
	end
	return nil
end

-- Part de la foudre que prend quelqu'un à cette distance (à plat) ; nil : elle le manque.
function Pieges.foudroie(loin: number): number?
	local x = Pieges.Foudre
	return if loin < x.Rayon then math.clamp(1 - (loin - x.Plein) / (x.Rayon - x.Plein) * 0.6, 0.4, 1) else nil
end

-- Une presse va tomber, ou la foudre : par où s'écarter, ou comment ne pas y entrer.
local function esquive(c: Plan.Carte, p: Vector3, voulu: Vector3, t: number): Vector3?
	local r = Pieges.Presse
	for _, x in c.Presses do
		local q = x.Cadre:PointToObjectSpace(p)
		if math.abs(q.X) < r.Large + 4 and math.abs(q.Z) < r.Long + 14 then
			local haut, attente = Pieges.presse(x, t)
			if attente or haut < 0.8 then
				local dehors = -x.Cadre.LookVector * (if q.Z < 0 then -1 else 1)
				if math.abs(q.Z) < r.Long + 4 or voulu:Dot(dehors) < 0 then
					return dehors
				end
			end
		end
	end
	for _, e in c.Eclairs do
		local ecart = (p - e.Place) * PLAT
		local loin = ecart.Magnitude
		if e.Quand > t - 0.2 and loin < Pieges.Foudre.Rayon + 9 then
			local n = if loin > 0.5 then ecart / loin elseif voulu.Magnitude > 0.1 then voulu.Unit else Vector3.new(1, 0, 0)
			if loin < Pieges.Foudre.Rayon + 3 then
				return n
			elseif voulu:Dot(n) < 0 then
				return voulu - n * voulu:Dot(n)
			end
		end
	end
	return nil
end

-- Le train est annoncé, ou arrive : par où quitter la voie, ou longer le quai pour qui allait y descendre. nil : rien à craindre.
function Pieges.ecart(c: Plan.Carte, p: Vector3, voulu: Vector3, t: number): Vector3?
	local x = c.Train
	local nez, sens, attente = Pieges.train(c, t)
	if not x then
		return esquive(c, p, voulu, t)
	elseif not (nez or attente) then
		return nil
	end
	local q, bord = x.Cadre:PointToObjectSpace(p), x.Large / 2 + 5
	if nez and (nez - q.X) * sens > x.Long + 8 then
		return nil -- il est passé
	elseif math.abs(q.Z) < bord then
		return -x.Cadre.LookVector * (if q.Z < 0 then -1 else 1)
	end
	local v = x.Cadre:VectorToObjectSpace(voulu)
	return if math.abs(q.Z) < bord + 7 and v.Z * q.Z < 0 then x.Cadre.RightVector * v.X else nil
end

-- Vaut-il mieux ne pas marcher là ? Pour les robots IA.
function Pieges.evite(c: Plan.Carte, p: Vector3): boolean
	return Pieges.lave(c, p)
end

-- Barils encore debout, écrits en texte : un chiffre chacun.
function Pieges.lireBarils(c: Plan.Carte, texte: string?): { [number]: boolean }
	local la = {}
	for i = 1, #c.Barils do
		la[i] = texte == nil or texte:sub(i, i) ~= "0"
	end
	return la
end

-- Montre ou retire un baril de cette copie de la carte : ses blocs n'arrêtent plus personne.
function Pieges.marquer(c: Plan.Carte, baril: number, debout: boolean)
	for _, b in c.Blocs do
		if b.Baril == baril then
			b.Casse = if debout then nil else true
		end
	end
end

return Pieges
