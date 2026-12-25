--!strict
-- La base lunaire : des dômes au fond d'un cratère, un ciel noir, et la Terre par-dessus le bord. Presque pas de pesanteur : on saute
-- quatre fois plus haut, on retombe longtemps, et un coup envoie loin.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local RAYON = 121
local PANS = 34
local SOL, POUDRE, CREUX = Color3.fromRGB(188, 187, 187), Color3.fromRGB(232, 230, 228), Color3.fromRGB(96, 95, 98)
local ROCHE = Color3.fromRGB(188, 186, 187)
local TOLE = Color3.fromRGB(232, 236, 242) -- la base est claire : le soleil tape
local CHAUD, CYAN = Color3.fromRGB(255, 214, 150), Color3.fromRGB(120, 214, 255)

local c = Plan.carte("Lune", "LA BASE LUNAIRE", "Presque sans gravité : saute, tu voleras", V(6000, 0, -3000), { Rayon = RAYON - 0.2 }, RAYON + 13, 104)
c.Lune = true
c.Ciel = "Etoiles"
c.Terre = { Vers = V(-0.62, 0.42, -0.66), Taille = 0.42 }

-- Des traces au sol, chacune un rien plus haut que la précédente : deux dessins superposés ne scintillent pas.
local poses = 0
local function marquer(image: string, cadre: CFrame, large: number, long: number, teinte: Color3?, voile: number?)
	poses += 1
	Plan.marque(c, image, cadre + V(0, 0.05 + poses * 0.0012, 0), large, long, teinte, voile)
end

-- Le fond du cratère : de la poussière criblée d'impacts, des nappes plus claires ou plus sombres.
Plan.bloc(c, V(640, 4, 640), C(0, -2, 0), "Regolithe", SOL)
for i, p in { { 40, 56, 84 }, { -62, 40, 100 }, { -40, -70, 90 }, { 74, -40, 84 }, { 8, 98, 60 }, { -98, -20, 70 }, { 96, 30, 60 }, { -20, 74, 56 }, { 30, -96, 64 }, { -84, 84, 70 } } do
	marquer("Tache", C(p[1], 0, p[2]) * A(0, i * 1.7, 0), p[3], p[3] * (0.8 + i % 3 * 0.15), if i % 2 == 0 then POUDRE else CREUX, if i % 2 == 0 then 0.45 else 0.55)
end

-- Le bord du cratère, puis des montagnes que rien n'a jamais usées.
for i = 0, PANS - 1 do
	local pan = A(0, rad(i * 360 / PANS), 0)
	local h = (i * 7) % 5
	Plan.piece(c, "Rempart", pan * C(0, 0, RAYON + 3), V(1.34, 1 + h * 0.03, 1.2), { Teinte = ROCHE })
	Plan.barriere(c, V(23, 70, 1), pan * C(0, 35, RAYON + 0.6))
	Plan.bloc(c, V(27, 13.2, 14), pan * C(0, 6.6 - i % 2 * 0.04, RAYON + 13), "Regolithe", SOL)
	if i % 2 == 0 then
		Plan.piece(c, "Rempart", pan * C(h - 2, 4 + h, RAYON + 30 + h), V(3, 1.6 + h * 0.22, 2.4), { Leger = true, Teinte = ROCHE })
		Plan.piece(c, "Rempart", pan * C(h * 4 - 6, -2, RAYON + 74 + h * 9) * A(0, h * 0.2, 0), V(5.2, 3 + h * 0.5, 4), { Leger = true, Teinte = ROCHE })
	end
end

-- Au centre, l'aire d'alunissage et l'alunisseur : on passe entre ses jambes.
Plan.cylindre(c, 48, 0.4, C(0, -0.06, 0), "Piste", Color3.fromRGB(196, 197, 202), true)
Plan.cylindre(c, 44, 0.4, C(0, -0.05, 0), "SmoothPlastic", ORANGE, true)
Plan.cylindre(c, 42.6, 0.4, C(0, -0.04, 0), "Piste", Color3.fromRGB(196, 197, 202), true)
-- Son moteur a noirci les dalles, et balayé la poussière bien plus loin.
marquer("Suie", A(0, 0.4, 0), 96, 96, nil, 0.45)
Plan.marque(c, "Suie", C(0, 0.2, 0), 41, 41, nil, 0.05)
Plan.piece(c, "Alunisseur", A(0, rad(20), 0), 1.35, { Lueur = CHAUD, Teinte = TOLE })
Plan.lampe(c, V(0, 6, 0), CHAUD, 34, 2)
for i = 0, 11 do
	local p = Plan.autour(i * 30 + 15, 25.6)
	Plan.cylindre(c, 1.3, 0.8, p * C(0, 0.3, 0), "Blindage", SOMBRE, true)
	Plan.cylindre(c, 0.8, 0.5, p * C(0, 0.8, 0), "Neon", if i % 2 == 0 then CYAN else ORANGE, true)
end

-- La base : deux dômes, trois modules entre eux, et tout ce qui les fait vivre.
local base = A(0, rad(58), 0)
Plan.piece(c, "Dome", base * C(0, 0, -78) * A(0, rad(180), 0), 1.3, { Lueur = CHAUD, Teinte = TOLE })
Plan.piece(c, "Dome", base * C(46, 0, -58) * A(0, rad(214), 0), 0.95, { Lueur = CYAN, Teinte = TOLE })
Plan.piece(c, "Habitacle", base * C(-34, 0, -72) * A(0, rad(74), 0), 1.15, { Lueur = CHAUD, Teinte = TOLE })
Plan.piece(c, "Habitacle", base * C(-58, 0, -48) * A(0, rad(18), 0), 1.15, { Lueur = CHAUD, Teinte = TOLE })
Plan.lampe(c, (base * C(0, 8, -54)).Position, CHAUD, 40, 2.4)
Plan.lampe(c, (base * C(40, 7, -42)).Position, CYAN, 30, 2)
Plan.lampe(c, (base * C(-46, 8, -52)).Position, CHAUD, 34, 2)
-- En face, l'avant-poste : un module, la grande antenne, un astromobile.
local poste = A(0, rad(236), 0)
Plan.piece(c, "Habitacle", poste * C(8, 0, -74) * A(0, rad(82), 0), 1.15, { Lueur = CYAN, Teinte = TOLE })
Plan.piece(c, "Dome", poste * C(-42, 0, -70) * A(0, rad(150), 0), 0.9, { Lueur = ORANGE, Teinte = TOLE })
Plan.piece(c, "Antenne", poste * C(40, 0, -66) * A(0, rad(-30), 0), 1.4, { Lueur = CYAN, Teinte = TOLE })
Plan.lampe(c, (poste * C(8, 8, -60)).Position, CYAN, 34, 2.2)
Plan.piece(c, "Astromobile", poste * C(-8, 0, -46) * A(0, rad(120), 0), 1.2, { Lueur = CHAUD, Teinte = TOLE })
Plan.piece(c, "Astromobile", base * C(18, 0, -44) * A(0, rad(-66), 0), 1.2, { Lueur = CHAUD, Teinte = TOLE })

-- Leurs traces : l'astromobile fait toujours le même tour, les pilotes vont du sas à l'aire d'alunissage.
local function rouler(cadre: CFrame, virages: { number })
	for _, x in virages do
		marquer("Ornieres", cadre * C(0, 0, -21), 11.5, 42)
		cadre *= C(0, 0, -36.5) * A(0, rad(x), 0)
	end
end
local function marcher(cadre: CFrame, virages: { number })
	for _, x in virages do
		marquer("Empreintes", cadre * C(0, 0, -6.5), 2.5, 13)
		cadre *= C(0, 0, -13) * A(0, rad(x), 0)
	end
end
rouler(poste * C(-8, 0, -46) * A(0, rad(-60), 0), { 9, 11, 13, 12, 10, 8 })
rouler(base * C(18, 0, -44) * A(0, rad(114), 0), { -10, -12, -13, -9, -12 })
rouler(C(-70, 0, 92) * A(0, rad(-62), 0), { 7, 10, 12, 9 })
rouler(C(92, 0, 74) * A(0, rad(20), 0), { 8, 6, -4, -9 })
marcher(base * C(-3, 0, -56) * A(0, rad(176), 0), { 7, -9, 6 })
marcher(base * C(4, 0, -55) * A(0, rad(196), 0), { -12, 8, -6 })
marcher(base * C(-28, 0, -60) * A(0, rad(-128), 0), { 9, 12, 14, 8 })
marcher(poste * C(6, 0, -58) * A(0, rad(168), 0), { 10, -8, 9 })
marcher(C(52, 0, -52) * A(0, rad(-128), 0), { 8, -7, 10, 6 })
marcher(C(-46, 0, 74) * A(0, rad(-46), 0), { -8, 10, 7, -9 })
marcher(C(24, 0, 34) * A(0, rad(-160), 0), { 12, 9, -8 })

-- Les panneaux solaires, en rang, tournés vers le soleil.
for i, p in { { 46, -64 }, { 62, -50 }, { 78, -36 }, { 60, -82 }, { 76, -68 }, { -54, 62 }, { -38, 76 }, { -68, 78 }, { -52, 92 } } do
	Plan.piece(c, "Panneau", C(p[1], 0, p[2]) * A(0, rad(-42), 0), 1.05, { Lueur = CYAN, Teinte = TOLE })
end

-- Des rochers où se cacher, des cratères où l'on marche, des caisses que personne n'a rangées.
for i, p in {
	{ 40, 6, 1 }, { -44, -14, 1.1 }, { 14, 40, 0.95 }, { -16, -42, 1 }, { 42, -34, 1.15 }, { -38, 36, 1.1 }, { 98, -20, 1.3 }, { -104, 8, 1.25 }, { 30, 92, 1.2 }, { -26, -98, 1.25 },
	{ 66, 86, 1.2 }, { -84, -78, 1.2 }, { 4, 66, 0.9 }, { 68, -6, 1 },
} do
	Plan.piece(c, "Rocher", C(p[1], -0.4, p[2]) * A(0, i * 2.3, 0), V(p[3], 0.95 + i % 3 * 0.14, p[3]), { Teinte = ROCHE })
end
for i, p in { { 30, 24, 0.8 }, { -28, 12, 0.7 }, { 30, -56, 1 }, { -64, 8, 1.1 }, { 24, -94, 1.1 }, { 82, 66, 1 }, { -8, 98, 1.1 }, { -58, -96, 1 }, { 100, 46, 1 }, { -4, -58, 0.9 } } do
	Plan.piece(c, "Cratere", C(p[1], -0.05, p[2]) * A(0, i * 1.4, 0), V(p[3], 1, p[3]), { Teinte = SOL })
	if i % 2 == 0 then -- les plus jeunes ont encore leurs rayons
		marquer("Rais", C(p[1], 0, p[2]) * A(0, i * 2.1, 0), 86 * p[3], 86 * p[3], POUDRE, 0.3)
	end
end
-- Des cailloux partout, semés toujours aux mêmes places.
for i = 1, 44 do
	local a, loin = i * 2.4, 30 + 86 * (i / 44) ^ 0.7 -- angle d'or : jamais en rang, jamais en tas
	local k = 0.5 + 0.6 * (i * 0.618 % 1)
	Plan.piece(c, "Cailloux", C(math.cos(a) * loin, 0, math.sin(a) * loin) * A(0, i * 1.9, 0), k, { Leger = true, Teinte = ROCHE })
end
for i, p in { { 28, -28, 40 }, { -24, 26, 10 }, { 66, 24, 80 }, { -100, -36, -30 }, { 6, -78, 20 }, { 16, 78, 64 }, { 104, -36, 10 }, { -92, 30, 50 }, { -46, 58, 95 } } do
	Plan.piece(c, "Fret", C(p[1], 0, p[2]) * A(0, rad(p[3]), 0), 1.25, { Lueur = if i % 2 == 0 then CYAN else ORANGE, Teinte = TOLE })
end
for _, p in { { 34, 48, 24 }, { -48, 16, 84 }, { 10, -92, -14 } } do
	Plan.piece(c, "Barriere", C(p[1], 0, p[2]) * A(0, rad(p[3]), 0), 1.2, { Lueur = ORANGE, Teinte = TOLE })
end

-- Derrière le bord, la fusée du retour, éclairée d'en bas.
local fusee = A(0, rad(8), 0) * C(0, 6, -(RAYON + 44))
Plan.cylindre(c, 40, 14, fusee * C(0, -7, 0), "Beton", Color3.fromRGB(120, 122, 130), true)
Plan.piece(c, "Fusee", fusee, 1.5, { Lueur = CHAUD, Leger = true, Teinte = TOLE })
for _, x in { -18, 18 } do
	Plan.lampe(c, (fusee * C(x, 2, 16)).Position, CHAUD, 60, 3, { Vers = (fusee * C(0, 44, 0)).Position, Angle = 50 })
end
Plan.piece(c, "Antenne", A(0, rad(120), 0) * C(0, 12, -(RAYON + 20)), 1.8, { Lueur = CYAN, Leger = true, Teinte = TOLE })
-- Un géant assis sur le bord, qui regarde la Terre.
Plan.robot(c, A(0, rad(172), 0) * C(0, 13.6, -(RAYON + 13)), 3, { Baisse = 1.5, Penche = A(rad(-6), 0, rad(4)), Tete = A(rad(16), rad(10), 0), Rayon = 3.1, Site = 0.3 })

for i, d in { 40, 130, 220, 310 } do
	local mat = Plan.autour(d, RAYON + 11, 13.1)
	Plan.piece(c, "Projecteur", mat, 1.05, { Teinte = TOLE })
	Plan.lampe(c, (mat * C(0, 23, -1)).Position, Plan.Froid, 60, 1.8, { Vers = (mat * C(0, -12, -45)).Position, Angle = 95 })
end

for i, d in { 0, 90, 118, 180, 200, 270, 300, 330 } do
	table.insert(c.Departs, Plan.autour(d, 98))
	if i <= 6 then
		table.insert(c.Pilotes, Plan.autour(i * 60 + 12, RAYON + 12, 13.2))
	end
end
for _, p in { { 30, 0 }, { -30, -4 }, { 2, 30 }, { -2, -30 }, { 54, 10 }, { -54, 0 }, { 60, -24 }, { -34, 66 }, { 28, -76 }, { 88, 70 }, { -100, -2 }, { -14, 54 }, { 88, 28 } } do
	table.insert(c.Largages, V(p[1], 0, p[2]))
end
c.Zone = V(52, 0, -12)

c.Sol = "Poudre"
c.Ambiance = {
	Echo = "NoReverb",
	Heure = 9.2,
	Latitude = 30,
	Force = 3,
	Ambiant = Color3.fromRGB(44, 48, 60),
	Dehors = Color3.fromRGB(70, 76, 92),
	Soleil = Color3.fromRGB(12, 10, 4),
	Exposition = -0.05,
	Air = { Densite = 0, Decalage = 0, Couleur = Color3.fromRGB(10, 12, 18), Fond = Color3.fromRGB(4, 5, 8), Eclat = 0, Brume = 0 },
	Teinte = { Contraste = 0.14, Saturation = -0.04, Couleur = Color3.fromRGB(248, 250, 255) },
	Eclat = 0.55,
	Son = "FondLune",
}
return Plan.agrandir(c, 2)
