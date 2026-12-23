--!strict
-- La casse : un cimetière de robots au soleil couchant, autour d'une carcasse géante.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local RAYON = 62
local ROUILLE, SABLE, BLEU, CLAIR = Color3.fromRGB(255, 165, 120), Color3.fromRGB(255, 226, 180), Color3.fromRGB(170, 190, 215), Color3.fromRGB(255, 255, 255)

local c = Plan.carte("Casse", "LA CASSE", "Ici, rien n'est jamais perdu", V(0, 0, 3000), RAYON + 13, 50)

Plan.bloc(c, V(280, 4, 280), C(0, -2, 0), "Terre", Color3.fromRGB(150, 138, 124))
-- Vieilles plaques jetées au sol pour rouler dessus.
for i, p in { { -30, 26, 24, 14, 20 }, { 34, 12, 14, 26, -12 }, { 2, 42, 30, 12, 6 }, { -40, -20, 16, 22, 34 }, { 30, -36, 22, 12, -40 } } do
	Plan.bloc(c, V(p[3], 0.5, p[4]), C(p[1], -0.18 + i * 0.01, p[2]) * A(0, rad(p[5]), 0), "Pont", Color3.fromRGB(104, 100, 100), true)
end

-- Enceinte : conteneurs bout à bout, un second rang par endroits, tôle derrière.
local TEINTES = { CLAIR, ROUILLE, BLEU, CLAIR, SABLE, ROUILLE, CLAIR, BLEU, SABLE }
for i = 0, 17 do
	local pan = A(0, rad(i * 20), 0)
	local e = i % 2 * 0.04 -- deux pans voisins se recouvrent sans scintiller
	Plan.piece(c, "Conteneur", pan * C(0, 0, RAYON + 4.2) * A(0, math.pi / 2, 0), V(1, 1.42, 1.1), { Teinte = TEINTES[i % 9 + 1] })
	Plan.barriere(c, V(22.4, 40, 1), pan * C(0, 32, RAYON + 0.6))
	-- Passerelle des pilotes, derrière et sur les conteneurs.
	Plan.bloc(c, V(26, 1, 12), pan * C(0, 11.6 - e, RAYON + 12), "Tole", Color3.fromRGB(150, 142, 136))
	Plan.piece(c, "Rambarde", pan * C(0, 12.1, RAYON + 1.2), V(2.7, 1, 1))
	Plan.bloc(c, V(30, 13, 2), pan * C(0, 6 - e, RAYON + 18 + e), "Tole", Color3.fromRGB(120, 108, 100))
	if i % 3 ~= 1 then
		Plan.piece(c, "Conteneur", pan * C(if i % 2 == 0 then 3 else -2, 12.1, RAYON + 22.5) * A(0, math.pi / 2 + (if i % 2 == 0 then 0.08 else -0.06), 0), nil, { Teinte = TEINTES[(i * 5) % 9 + 1] })
		Plan.bloc(c, V(26, 12, 10), pan * C(0, 6, RAYON + 23), "Tole", SOMBRE, true)
	end
	if i % 6 == 4 then
		Plan.piece(c, "Conteneur", pan * C(1, 20.6, RAYON + 23) * A(0, math.pi / 2 - 0.12, 0), nil, { Teinte = TEINTES[i % 9 + 1] })
	end
end

-- La carcasse géante : affaissée, penchée, deux pattes arrachées. On passe sous ses pattes.
local epave = C(-4, -1.4, -10) * A(0, rad(158), 0)
Plan.robot(c, epave, 3.4, {
	Pattes = "99909990",
	Baisse = 1.75,
	Penche = A(rad(-9), 0, rad(11)),
	Tete = A(rad(-10), rad(16), rad(6)),
	Rayon = 5.6,
	Lacet = 0.7,
	Site = -0.32,
}, true)
Plan.lampe(c, V(-2, 14, -2), ORANGE, 22, 1.3)
-- Ses pattes arrachées : l'une en travers du chemin, l'autre contre l'enceinte.
Plan.patte(c, V(57, 13, -19), V(48, 1.2, -34), 3.4, false, 0.3)
Plan.patte(c, V(-54, 13, 30), V(-60, 2, 14), 3.4, false, 0)

-- À couvert : conteneurs, murets, caisses.
Plan.piece(c, "Conteneur", C(27, 0, 28) * A(0, rad(62), 0), nil, { Teinte = ROUILLE })
Plan.piece(c, "Conteneur", C(-24, 0, 26) * A(0, rad(-38), 0), nil, { Teinte = BLEU })
Plan.piece(c, "Conteneur", C(20, 0, -40) * A(0, rad(-24), 0), nil, { Teinte = CLAIR })
Plan.piece(c, "Caisse", C(38, 0, 3) * A(0, 0.4, 0))
Plan.piece(c, "Caisse", C(-17, 0, 40) * A(0, 0.9, 0))
Plan.piece(c, "Caisse", C(-11.5, 0, 36.5) * A(0, 0.3, 0), 0.98)
Plan.piece(c, "Barriere", C(4, 0, 30) * A(0, rad(8), 0))
Plan.piece(c, "Barriere", C(-46, 0, -12) * A(0, rad(78), 0))
Plan.piece(c, "Citerne", C(50, 0, -4) * A(0, 1.2, 0), 0.95, { Teinte = ROUILLE })

-- Tas de ferraille, contre l'enceinte et dans les coins morts.
for _, p in { { 18, 54, 1 }, { -51, 6, 1.1 }, { 31, -50, 1.1 }, { -23, -51, 1 }, { 43, 40, 0.9 } } do
	Plan.piece(c, "Ferraille", C(p[1], 0, p[2]) * A(0, p[1], 0), p[3])
end
for i, p in { { -72, -70, 3.4 }, { 80, 62, 3 }, { 30, -92, 3.6 }, { -88, 40, 3.8 }, { 92, -34, 3 }, { -20, 96, 3.2 } } do
	Plan.piece(c, "Ferraille", C(p[1], 8, p[2]) * A(0, i, 0), p[3], { Leger = true })
end

-- La grue qui trie : deux bras géants au-dessus de l'enceinte, trois projecteurs.
Plan.piece(c, "Bras", Plan.autour(205, RAYON + 26, 10), V(3.4, 3.4, 3.4), { Leger = true, Anime = "Balance" })
Plan.piece(c, "Bras", Plan.autour(75, RAYON + 28, 10), V(3, 3, 3), { Leger = true, Anime = "Balance" })
for i, d in { 20, 140, 260 } do
	local mat = Plan.autour(d, RAYON + 14, 12.1)
	Plan.piece(c, "Projecteur", mat, 1.05)
	Plan.lampe(c, (mat * C(0, 23, -1)).Position, Plan.Chaud, 60, 1, { Vers = V(0, 0, 0), Angle = 75 })
	if i == 1 then
		Plan.lampe(c, V(30, 10, 34), ORANGE, 20, 1)
	end
end

for i, d in { 5, 75, 130, 180, 235, 300 } do
	table.insert(c.Departs, Plan.autour(d, if i == 1 then 46 else 50))
	table.insert(c.Pilotes, Plan.autour(i * 60, RAYON + 12, 12.1))
end
for _, p in { { 16, 40 }, { -12, 46 }, { 48, 20 }, { 44, -18 }, { 12, -46 }, { -20, -34 }, { -44, -32 }, { -46, 22 }, { 16, 10 }, { -20, 14 } } do
	table.insert(c.Largages, V(p[1], 0, p[2]))
end

c.Ambiance = {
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
}
return c
