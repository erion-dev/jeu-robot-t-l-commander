--!strict
-- La casse : un cimetière de robots au soleil couchant, autour d'une carcasse géante.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local RAYON = 118
local PANS = 34
local K, G = 1.18, 1.25 -- écart entre les choses, et taille des abris
local ROUILLE, SABLE, BLEU, CLAIR = Color3.fromRGB(255, 165, 120), Color3.fromRGB(255, 226, 180), Color3.fromRGB(170, 190, 215), Color3.fromRGB(255, 255, 255)

local c = Plan.carte("Casse", "LA CASSE", "Un tir dans un baril, et tout saute", V(0, 0, 3000), { Rayon = RAYON - 0.2 }, RAYON + 13, 104)

Plan.bloc(c, V(400, 4, 400), C(0, -2, 0), "Terre", Color3.fromRGB(150, 138, 124))
-- Vieilles plaques jetées au sol pour rouler dessus.
for i, p in { { -48, 42, 30, 18, 20 }, { 54, 20, 18, 34, -12 }, { 4, 66, 40, 16, 6 }, { -66, -32, 20, 30, 34 }, { 46, -58, 30, 16, -40 }, { -10, -78, 34, 14, 12 }, { 76, -6, 14, 30, 4 }, { -34, 80, 26, 14, -24 } } do
	Plan.bloc(c, V(p[3] * K, 0.5, p[4] * K), C(p[1] * K, -0.18 + i * 0.01, p[2] * K) * A(0, rad(p[5]), 0), "Pont", Color3.fromRGB(104, 100, 100), true)
end

-- Enceinte : conteneurs bout à bout, un second rang par endroits, tôle derrière.
local TEINTES = { CLAIR, ROUILLE, BLEU, CLAIR, SABLE, ROUILLE, CLAIR, BLEU, SABLE }
for i = 0, PANS - 1 do
	local pan = A(0, rad(i * 360 / PANS), 0)
	local e = i % 2 * 0.04 -- deux pans voisins se recouvrent sans scintiller
	Plan.piece(c, "Conteneur", pan * C(0, 0, RAYON + 4.2) * A(0, math.pi / 2, 0), V(1, 1.42, 1.14), { Teinte = TEINTES[i % 9 + 1] })
	Plan.barriere(c, V(23, 40, 1), pan * C(0, 32, RAYON + 0.6))
	-- Passerelle des pilotes, derrière et sur les conteneurs.
	Plan.bloc(c, V(27, 1, 12), pan * C(0, 11.6 - e, RAYON + 12), "Tole", Color3.fromRGB(150, 142, 136))
	Plan.piece(c, "Rambarde", pan * C(0, 12.1, RAYON + 1.2), V(2.86, 1, 1))
	Plan.bloc(c, V(30, 13, 2), pan * C(0, 6 - e, RAYON + 18 + e), "Tole", Color3.fromRGB(120, 108, 100))
	if i % 3 ~= 1 then
		Plan.piece(c, "Conteneur", pan * C(if i % 2 == 0 then 3 else -2, 12.1, RAYON + 22.5) * A(0, math.pi / 2 + (if i % 2 == 0 then 0.08 else -0.06), 0), nil, { Teinte = TEINTES[(i * 5) % 9 + 1] })
		Plan.bloc(c, V(26, 12, 10), pan * C(0, 6, RAYON + 23), "Tole", SOMBRE, true)
	end
	if i % 6 == 3 then
		Plan.piece(c, "Conteneur", pan * C(1, 20.6, RAYON + 23) * A(0, math.pi / 2 - 0.12, 0), nil, { Teinte = TEINTES[i % 9 + 1] })
	end
end

-- La carcasse géante : affaissée, penchée, deux pattes arrachées. On passe sous ses pattes.
local epave = C(-6, -2.1, -15) * A(0, rad(158), 0)
Plan.robot(c, epave, 5.4, {
	Pattes = "99909990",
	Baisse = 1.75,
	Penche = A(rad(-9), 0, rad(11)),
	Tete = A(rad(-10), rad(16), rad(6)),
	Rayon = 5.6,
	Lacet = 0.7,
	Site = -0.32,
}, true)
Plan.lampe(c, V(-3, 21, -3), ORANGE, 34, 1.5)
-- Ses pattes arrachées, contre l'enceinte.
Plan.patte(c, V(109, 18, -35), V(92, 1.6, -61), 5.4, false, 0.3)
Plan.patte(c, V(-104, 18, 57), V(-113, 2, 28), 5.4, false, 0)

-- À couvert : quatre coins de casse, chacun avec ses conteneurs, ses murets et ses caisses.
for _, p in {
	{ 43, 45, 62, 1 }, { -38, 42, -38, 2 }, { 32, -64, -24, 3 }, { -54, -25, 40, 2 }, { 70, 8, 8, 3 }, { -74, 6, 84, 1 },
	{ -17, 85, 82, 3 }, { -27, -78, 62, 1 },
} do
	Plan.piece(c, "Conteneur", C(p[1] * K, 0, p[2] * K) * A(0, rad(p[3]), 0), G, { Teinte = ({ ROUILLE, BLEU, CLAIR })[p[4]] })
end
-- Un conteneur posé sur un autre : un vrai mur.
Plan.piece(c, "Conteneur", C(43.4 * K, 8.5 * G, 45.4 * K) * A(0, rad(70), 0), G, { Teinte = SABLE })
Plan.piece(c, "Conteneur", C(-54.4 * K, 8.5 * G, -24.6 * K) * A(0, rad(34), 0), G, { Teinte = ROUILLE })
for _, p in { { 60, -14, 0.4 }, { -27, 64, 0.9 }, { -21, 60, 0.3 }, { 24, 30, 0.7 }, { 60, 62, 0.2 }, { -48, 14, 1.1 }, { 10, -58, 0.5 }, { -80, -26, 0.1 }, { 52, -40, 1.2 } } do
	Plan.piece(c, "Caisse", C(p[1] * K, 0, p[2] * K) * A(0, p[3], 0), G)
end
for _, p in { { 8, 48, 8 }, { -60, -66, 40 }, { 28, 72, -30 }, { 60, 30, 70 }, { -36, -58, -20 }, { 44, 8, 95 }, { -12, 28, 24 }, { 60, -76, 40 } } do
	Plan.piece(c, "Barriere", C(p[1] * K, 0, p[2] * K) * A(0, rad(p[3]), 0), G)
end
Plan.piece(c, "Citerne", C(80 * K, 0, -18 * K) * A(0, 1.2, 0), G, { Teinte = ROUILLE })
Plan.piece(c, "Citerne", C(-54 * K, 0, 70 * K) * A(0, 0.4, 0), G, { Teinte = CLAIR })

-- Des barils oubliés là, par petits groupes, près des abris.
for i, p in {
	{ 38, 34 }, { 40.6, 35.8 }, { -30, 46 }, { 22, -56 }, { 19.6, -57.4 }, { -46, -34 }, { 64, 18 }, { -66, 8 }, { -68.4, 5.6 }, { -8, 78 }, { -36, -70 }, { 52, -28 },
	{ 54.4, -26.8 }, { 2, 34 }, { -26, 12 }, { 70, -52 },
} do
	Plan.baril(c, V(p[1] * K, 0, p[2] * K), i * 1.3)
end

-- Tas de ferraille, contre l'enceinte et dans les coins morts.
for _, p in { { 30, 88, 1 }, { -90, 8, 1.1 }, { 50, -82, 1.1 }, { -46, -86, 1 }, { 74, 60, 0.9 }, { -72, 58, 1.1 }, { 90, -2, 1 }, { 26, -94, 0.9 } } do
	Plan.piece(c, "Ferraille", C(p[1] * K, 0, p[2] * K) * A(0, p[1], 0), p[3])
end
for i, p in { { -96, -94, 3.4 }, { 112, 84, 3 }, { 44, -128, 3.6 }, { -128, 56, 3.8 }, { 130, -44, 3 }, { -28, 134, 3.2 } } do
	Plan.piece(c, "Ferraille", C(p[1] * K, 8, p[2] * K) * A(0, i, 0), p[3] * 1.1, { Leger = true })
end

-- La grue qui trie : deux bras géants au-dessus de l'enceinte, trois projecteurs.
Plan.piece(c, "Bras", Plan.autour(205, RAYON + 26, 10), V(3.4, 3.4, 3.4), { Leger = true, Anime = "Balance" })
Plan.piece(c, "Bras", Plan.autour(75, RAYON + 28, 10), V(3, 3, 3), { Leger = true, Anime = "Balance" })
for i, d in { 20, 140, 260 } do
	local mat = Plan.autour(d, RAYON + 14, 12.1)
	Plan.piece(c, "Projecteur", mat, 1.05)
	Plan.lampe(c, (mat * C(0, 23, -1)).Position, Plan.Chaud, 60, 1, { Vers = (mat * C(0, -12, -45)).Position, Angle = 90 })
	if i == 1 then
		Plan.lampe(c, V(54, 11, 66), ORANGE, 24, 1)
	end
end

for i, d in { 5, 75, 130, 180, 235, 300 } do
	table.insert(c.Departs, Plan.autour(d, 100))
	table.insert(c.Pilotes, Plan.autour(i * 60, RAYON + 12, 12.1))
end
for _, p in {
	{ 26, 60 }, { -10, 72 }, { 76, 44 }, { 66, -30 }, { 20, -76 }, { -42, -40 }, { -76, -46 }, { -62, 34 }, { 40, 24 }, { -28, 26 },
	{ 34, -30 }, { -8, 46 },
} do
	table.insert(c.Largages, V(p[1] * K, 0, p[2] * K))
end
c.Zone = V(22, 0, 2)

c.Sol = "Terre"
c.Ambiance = {
	Rayons = 0.11, -- du soleil, devant les bords
	Echo = "Plain",
	Heure = 17.45,
	Latitude = 12,
	Force = 2.5,
	Ambiant = Color3.fromRGB(78, 64, 68),
	Dehors = Color3.fromRGB(116, 94, 92),
	Soleil = Color3.fromRGB(60, 28, 6),
	Exposition = 0,
	Air = { Densite = 0.36, Decalage = 0.15, Couleur = Color3.fromRGB(224, 172, 128), Fond = Color3.fromRGB(150, 80, 50), Eclat = 0.4, Brume = 1.9 },
	Teinte = { Contraste = 0.12, Saturation = 0.1, Couleur = Color3.fromRGB(255, 244, 230) },
	Eclat = 0.4,
	Poussiere = "Poussiere",
	Son = "FondCasse",
}
return Plan.agrandir(c, 2)
