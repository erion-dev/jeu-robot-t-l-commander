--!strict
-- La gare fantôme : une grande station oubliée sous la ville, voûtée et carrelée. Plus personne n'y descend, mais le métro, lui, passe
-- toujours : il klaxonne, les feux clignotent, et il ne s'arrête pas.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local LARGE, LONG = 124, 92 -- demi-côtés : le pied des murs
local MUR = 24 -- la galerie du public est juste au-dessus
local VOIE = 8 -- demi-largeur de la tranchée où roulent les rails
local QUAI = 2.4
local ECRU, VERT, JAUNE = Color3.fromRGB(196, 194, 182), Color3.fromRGB(74, 116, 108), Color3.fromRGB(236, 190, 70)
local BETON = Color3.fromRGB(120, 120, 116)
local LUEUR = Color3.fromRGB(255, 222, 166) -- les vieux globes de la station
local HAUT = 26 * 1.72 -- de la galerie à la clé de voûte

local c = Plan.carte("Gare", "LA GARE FANTÔME", "Le métro passe toujours : quitte la voie quand il klaxonne", V(-3000, 0, 3000), { Min = Vector2.new(-LARGE + 0.4, -LONG + 0.4), Max = Vector2.new(LARGE - 0.4, LONG - 0.4) }, 170, 112)

-- La voie : une tranchée d'une marche, ballast sombre, traverses et rails. De chaque côté, le quai et sa bande jaune.
Plan.bloc(c, V(420, 4, 260), C(0, -2, 0), "Terre", Color3.fromRGB(84, 82, 80))
for i = -31, 31 do
	Plan.bloc(c, V(1.5, 0.5, 9.4), C(i * 4, -0.1, 0), "Beton", Color3.fromRGB(104, 92, 80), true)
end
for _, z in { -1, 1 } do
	Plan.bloc(c, V(252, 0.5, 0.42), C(0, 0.1, z * 2.55), "Blindage", Plan.Acier, true)
	Plan.bloc(c, V(LARGE * 2 + 8, QUAI, LONG - VOIE + 6), C(0, QUAI / 2, z * (VOIE + (LONG - VOIE + 6) / 2)), "Carreau", ECRU)
	Plan.bloc(c, V(LARGE * 2, QUAI - 0.1, 0.3), C(0, QUAI / 2 - 0.1, z * (VOIE - 0.05)), "Beton", BETON, true)
	Plan.bloc(c, V(LARGE * 2, 0.4, 1.1), C(0, QUAI - 0.17, z * (VOIE + 1)), "SmoothPlastic", JAUNE, true)
	Plan.bloc(c, V(LARGE * 2, 0.4, 0.35), C(0, QUAI - 0.175, z * (VOIE + 2.4)), "SmoothPlastic", SOMBRE, true)
	-- Une frise au sol, plus loin.
	Plan.bloc(c, V(LARGE * 2 - 10, 0.4, 0.9), C(0, QUAI - 0.18, z * 45), "Carreau", VERT, true)
end

-- Murs : la faïence, une plinthe et une frise vertes, des pilastres, des vitrines éclairées. Au-dessus, la galerie.
local VITRINES = { Color3.fromRGB(255, 206, 140), Color3.fromRGB(150, 220, 214), Color3.fromRGB(255, 176, 108) }
local function mur(cadre: CFrame, long: number, n: number, e: number, perce: boolean)
	-- `perce` : la bouche du tunnel au milieu.
	for _, x in if perce then { -1, 1 } else { 0 } do
		local l = if perce then long / 2 - 8 else long
		local m = cadre * C(x * (8 + l / 2), 0, 0)
		Plan.bloc(c, V(l, MUR, 3), m * C(0, MUR / 2 - e, 1.5), "Faience", ECRU)
		Plan.bloc(c, V(l, 2, 0.5), m * C(0, QUAI + 1, -0.1), "Faience", VERT, true)
		Plan.bloc(c, V(l, 1.4, 0.4), m * C(0, 17.4, -0.1), "Faience", VERT, true)
	end
	Plan.bloc(c, V(long + 6, 1.4, 4.4), cadre * C(0, MUR - 0.6 - e, 1), "Beton", BETON)
	Plan.barriere(c, V(long + 4, 60, 1), cadre * C(0, MUR + 30, 0.6))
	Plan.bloc(c, V(long + 34, 1, 15), cadre * C(0, MUR - 0.3 - e, 9.4), "Carreau", ECRU)
	Plan.bloc(c, V(long + 38, 70, 3), cadre * C(0, 35 - e, 18), "Faience", BETON)
	for i = 1, n do
		local x = (i - (n + 1) / 2) * long / n
		if not (perce and math.abs(x) < 12) then
			Plan.bloc(c, V(2.4, MUR, 1.4), cadre * C(x, MUR / 2, -0.3), "Beton", BETON, true)
			Plan.bloc(c, V(1, 1.8, 0.5), cadre * C(x, 14.6, -1.2), "Neon", LUEUR, true)
		end
		Plan.piece(c, "Rambarde", cadre * C(x - long / n / 4, MUR + 0.2, 2), V(long / n / 16, 1, 1))
		Plan.piece(c, "Rambarde", cadre * C(x + long / n / 4, MUR + 0.2, 2), V(long / n / 16, 1, 1))
		local entre = x + long / n / 2
		if i < n and not (perce and math.abs(entre) < 14) then
			local large = long / n * 0.5
			Plan.bloc(c, V(large + 1.2, 8, 0.6), cadre * C(entre, 10.6, -0.2), "Blindage", SOMBRE, true)
			Plan.bloc(c, V(large, 6.8, 0.6), cadre * C(entre, 10.6, -0.28), "Neon", VITRINES[(i * 2 + n) % 3 + 1]:Lerp(SOMBRE, 0.45), true)
			Plan.bloc(c, V(large * 0.62, 1, 0.6), cadre * C(entre - large * 0.1, 12.4, -0.32), "SmoothPlastic", SOMBRE, true)
			Plan.bloc(c, V(large * 0.4, 2.6, 0.6), cadre * C(entre + large * 0.2, 9.4, -0.32), "SmoothPlastic", if i % 2 == 0 then ORANGE else SOMBRE, true)
		end
	end
end
local NORD, SUD = C(0, 0, -LONG) * A(0, math.pi, 0), C(0, 0, LONG)
local EST, OUEST = C(LARGE, 0, 0) * A(0, math.pi / 2, 0), C(-LARGE, 0, 0) * A(0, -math.pi / 2, 0)
mur(NORD, LARGE * 2, 8, 0, false)
mur(SUD, LARGE * 2, 8, 0, false)
mur(EST, LONG * 2, 6, 0.04, true)
mur(OUEST, LONG * 2, 6, 0.04, true)

-- Les deux bouches du tunnel, et le noir derrière.
for _, cote in { EST, OUEST } do
	Plan.piece(c, "Tunnel", cote * C(0, 0, 0.6), 1.12, { Lueur = ORANGE })
	Plan.bloc(c, V(18, 6, 3), cote * C(0, 21, 1.5), "Faience", ECRU)
	Plan.bloc(c, V(17, 19, 2), cote * C(0, 9.4, 1.1), "SmoothPlastic", Color3.new()) -- le train sort de ce noir ; personne d'autre n'y entre
	for _, x in { -1, 1 } do
		Plan.piece(c, "Feu", cote * C(x * 11, QUAI, -4.5), 1, { Lueur = Color3.fromRGB(70, 20, 16), Anime = "Feu" })
	end
end
for _, x in { -74, -26, 26, 74 } do
	for _, z in { -1, 1 } do
		Plan.piece(c, "Feu", C(x, QUAI, z * (VOIE + 5.4)) * A(0, if z > 0 then math.pi else 0, 0), 1, { Lueur = Color3.fromRGB(70, 20, 16), Anime = "Feu" })
	end
end

-- La voûte : cinq arcs, et entre eux les voussoirs, crevés de verrières par où tombe un peu de jour.
for i = -2, 2 do
	Plan.piece(c, "Arche", C(i * 52, MUR, 0) * A(0, math.pi / 2, 0), V((LONG + 8) / 30, 1.72, 2.2), { Leger = true, Lueur = LUEUR })
end
for i = 0, 11 do
	local a, b = math.pi * i / 12, math.pi * (i + 1) / 12
	local p, q = V(0, math.sin(a) * HAUT, math.cos(a) * (LONG + 12)), V(0, math.sin(b) * HAUT, math.cos(b) * (LONG + 12))
	local milieu, d = (p + q) / 2, q - p
	local verre = i == 4 or i == 7
	Plan.bloc(c, V(300, 1.6, d.Magnitude + 1), C(0, MUR + 2.2 + milieu.Y, milieu.Z) * A(math.atan2(d.Y, -d.Z), 0, 0), if verre then "Neon" else "Faience", if verre then Color3.fromRGB(120, 140, 146) else Color3.fromRGB(142, 144, 136), true)
end
for _, x in { -78, 0, 78 } do
	Plan.lampe(c, V(x, 58, 0), Plan.Froid, 60, 3, { Vers = V(x, 0, 0), Angle = 110, Ombre = x == 0 })
end

-- Au-dessus de la voie, la grande horloge, et les panneaux des départs que plus personne ne lit.
Plan.piece(c, "Horloge", C(0, 25, 0), 1.35, { Lueur = LUEUR, Leger = true })
Plan.cylindre(c, 0.8, 24, C(0, 55, 0), "Blindage", SOMBRE, true)
Plan.lampe(c, V(0, 22, 0), LUEUR, 48, 2.2)
for _, x in { -62, 62 } do
	Plan.piece(c, "Tableau", C(x, 21, 0) * A(0, math.pi / 2, 0), V(1.3, 1.3, 1.3), { Lueur = ORANGE, Leger = true })
	Plan.bloc(c, V(1.4, 1.4, 52), C(x, 36.6, 0), "Blindage", SOMBRE, true)
end

for _, s in { 1, -1 } do -- la même chose des deux côtés, retournée
	local tour = if s > 0 then 0 else math.pi
	-- Colonnes le long du quai, et une seconde rangée décalée au fond ; des poutres d'acier les relient.
	for i = -3, 3 do
		if i ~= 0 then
			Plan.piece(c, "Colonne", C(i * 33, QUAI, s * 25), V(1, 0.94, 1), { Lueur = LUEUR })
			if i % 2 ~= 0 then
				Plan.lampe(c, V(i * 33, 15, s * 25), LUEUR, 34, 2)
			end
		end
	end
	for _, x in { -96, -52, 52, 96 } do
		Plan.piece(c, "Colonne", C(x, QUAI, s * 64), V(1, 0.94, 1), { Lueur = LUEUR })
	end
	for _, x in { -66, 66 } do
		Plan.bloc(c, V(72, 1.8, 2), C(x, 25.8, s * 25), "Blindage", SOMBRE, true)
	end
	-- Une rame oubliée, sortie de ses rails : elle coupe le quai en deux.
	Plan.piece(c, "Voiture", C(s * -40, QUAI - 0.5, s * 46) * A(0, tour + rad(76), rad(3)), 1.12, { Lueur = Color3.fromRGB(120, 110, 80) })
	Plan.piece(c, "Voiture", C(s * -77, QUAI - 0.5, s * 55) * A(0, tour + rad(108), rad(-2)), 1.12, { Lueur = Color3.fromRGB(80, 76, 60) })
	-- Le kiosque du chef de gare, les portillons, les distributeurs.
	Plan.piece(c, "Kiosque", C(s * 34, QUAI, s * 48) * A(0, 0.4, 0), 1.2, { Lueur = LUEUR })
	Plan.lampe(c, V(s * 34, 12, s * 38), LUEUR, 34, 2)
	for i = 0, 2 do
		Plan.piece(c, "Portillons", C(s * (76 + i * 12.2), QUAI, s * 46), V(1, 1, 1.1), { Lueur = VITRINES[2] })
	end
	Plan.piece(c, "Portillons", C(s * 60, QUAI, s * 72) * A(0, rad(90), 0), V(1.1, 1, 1.1), { Lueur = VITRINES[2] })
	for i, x in { 14, 20, 26 } do
		Plan.piece(c, "Distributeur", C(s * x, QUAI, s * (LONG - 3.4)) * A(0, tour, 0), V(1.1, 1.05, 1.1), { Lueur = VITRINES[i] })
	end
	-- De quoi se mettre à couvert : barrières de chantier, caisses, bagages de robots.
	Plan.piece(c, "Barriere", C(s * -12, QUAI, s * 32) * A(0, rad(10), 0), 1.2, { Lueur = ORANGE })
	Plan.piece(c, "Barriere", C(s * 84, QUAI, s * 24) * A(0, rad(86), 0), 1.2, { Lueur = ORANGE })
	Plan.piece(c, "Barriere", C(s * -8, QUAI, s * 70) * A(0, rad(62), 0), 1.2, { Lueur = ORANGE })
	Plan.piece(c, "Barriere", C(s * -104, QUAI, s * 34) * A(0, rad(-52), 0), 1.2, { Lueur = ORANGE })
	Plan.piece(c, "Conteneur", C(s * 100, QUAI, s * 70) * A(0, rad(24), 0), 1.1, { Teinte = Color3.fromRGB(170, 206, 196) })
	for _, p in { { 12, 48, 0.4 }, { 16.4, 53, 1.1 }, { -60, 26, 0.7 }, { 48, 30, 0.2 }, { -108, 76, 0.5 } } do
		Plan.piece(c, "Caisse", C(s * p[1], QUAI, s * p[2]) * A(0, p[3], 0), 1.15)
	end
	for _, x in { -84, -20, 50 } do
		Plan.piece(c, "Banc", C(x, QUAI, s * (LONG - 3)) * A(0, tour, 0), V(1.2, 0.5, 1.2))
	end
	table.insert(c.Departs, Plan.versCentre(V(s * 108, QUAI, s * 32)))
	table.insert(c.Departs, Plan.versCentre(V(s * 78, QUAI, s * 80)))
	table.insert(c.Departs, Plan.versCentre(V(s * -20, QUAI, s * 80)))
	table.insert(c.Departs, Plan.versCentre(V(s * -108, QUAI, s * 58)))
	for _, p in { { 34, 32 }, { -28, 32 }, { 66, 34 }, { 4, 60 }, { 78, 60 }, { -60, 74 }, { -92, 40 } } do
		table.insert(c.Largages, V(s * p[1], QUAI, s * p[2]))
	end
	for _, x in { -70, 0, 70 } do
		table.insert(c.Pilotes, C(x, MUR + 0.2, s * (LONG + 6)) * A(0, tour, 0))
	end
end
-- Un géant assis sur la galerie, qui attend toujours son train.
Plan.robot(c, C(0, MUR + 2, LONG + 10), 3, { Baisse = 1.6, Penche = A(rad(4), 0, rad(5)), Tete = A(rad(-18), rad(20), 0), Rayon = 3.2, Site = -0.3 })
c.Zone = V(0, QUAI, 48)

-- Sa taille et sa vitesse sont celles de la carte une fois agrandie.
for i = 0, 2 do
	Plan.piece(c, if i == 0 then "Motrice" else "Voiture", C(if i == 0 then 0 else -(32.6 * i + 15.8), 0, 0) * A(0, -math.pi / 2, 0), 1, { Anime = "Train", Leger = true, Lueur = LUEUR })
end
c.Train = { Cadre = C(0, 0, 0), Course = LARGE + 28, Long = 196, Large = 15.6, Haut = 19, Vitesse = 150, Toutes = 26, Alerte = 4.5 }

c.Ambiance = {
	Echo = "StoneCorridor",
	Heure = 12,
	Latitude = 10,
	Force = 0.9,
	Ambiant = Color3.fromRGB(112, 110, 100),
	Dehors = Color3.fromRGB(116, 118, 110),
	Soleil = Color3.fromRGB(0, 0, 0),
	Exposition = 0.2,
	Air = { Densite = 0.28, Decalage = 0, Couleur = Color3.fromRGB(120, 122, 108), Fond = Color3.fromRGB(56, 60, 52), Eclat = 0, Brume = 1.4 },
	Teinte = { Contraste = 0.12, Saturation = 0.04, Couleur = Color3.fromRGB(255, 250, 238) },
	Eclat = 0.55,
	Poussiere = "Poussiere",
	Son = "FondGare",
}
return Plan.agrandir(c, 2)
