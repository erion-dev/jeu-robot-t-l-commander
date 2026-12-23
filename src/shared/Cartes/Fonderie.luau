--!strict
-- La fonderie : là où les robots sont coulés. De nuit, éclairée par le métal en fusion ; deux terrasses de chaque côté.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE, BRAISE = Plan.Sombre, Plan.Orange, Plan.Braise
local LARGE, LONG = 64, 48 -- demi-côtés : faces intérieures des murs
local METAL = Color3.fromRGB(255, 120, 34)

local c = Plan.carte("Fonderie", "LA FONDERIE", "Attention, c'est chaud", V(-3000, 0, 0), 86, 46)

Plan.bloc(c, V(170, 4, 140), C(0, -2, 0), "Grille", Color3.fromRGB(112, 114, 124))
Plan.bloc(c, V(66, 0.5, 60), C(0, -0.2, 0), "Pont", Color3.fromRGB(98, 100, 110), true)

-- Le métal en fusion coule du fond vers l'avant, au ras du sol, sous des barres.
local function canal(cadre: CFrame, large: number, long: number)
	Plan.bloc(c, V(large + 1.4, 0.5, long), cadre * C(0, -0.13, 0), "Blindage", SOMBRE, true)
	Plan.bloc(c, V(large, 0.5, long - 0.6), cadre * C(0, -0.1, 0), "Neon", METAL, true)
	local n = math.floor(long / 3)
	for i = 1, n do
		Plan.bloc(c, V(large + 1, 0.3, 0.7), cadre * C(0, 0.12, (i - (n + 1) / 2) * long / n), "Blindage", SOMBRE, true)
	end
end
for _, x in { -1, 1 } do
	canal(C(x * 19, 0, 0), 4, 92)
end
canal(C(0, 0, 21), 3, 34)
canal(C(0, 0, -30) * A(0, math.pi / 2, 0), 3, 32)

-- Terrasses : une marche, puis une autre.
for _, x in { -1, 1 } do
	Plan.bloc(c, V(12, 2.4, 70), C(x * 38, 1.2, 0), "Pont", Color3.fromRGB(112, 116, 126))
	Plan.bloc(c, V(20, 4.8, 96), C(x * 54, 2.4, 0), "Pont", Color3.fromRGB(120, 124, 134))
	Plan.bloc(c, V(0.5, 0.5, 70), C(x * 31.95, 2, 0), "Neon", ORANGE, true)
	Plan.bloc(c, V(0.5, 0.5, 96), C(x * 43.95, 4.4, 0), "Neon", ORANGE, true)
end

-- Murs : 8 pans de long, 6 de large.
local function mur(cadre: CFrame, n: number, e: number) -- e : décalage, les coins se recouvrent sans scintiller
	for i = 1, n do
		Plan.piece(c, "Mur", cadre * C((i - (n + 1) / 2) * 16, 0, 0), V(1, 1.35, 1), { Lueur = BRAISE })
	end
	Plan.barriere(c, V(n * 16 + 4, 40, 1), cadre * C(0, 36, 0))
	Plan.bloc(c, V(n * 16 + 30, 1, 14), cadre * C(0, 15.7 - e, 8), "Pont", Color3.fromRGB(100, 104, 114))
	for i = 1, n do
		Plan.piece(c, "Rambarde", cadre * C((i - (n + 1) / 2) * 16, 16.2, 1.8), V(2, 1, 1))
	end
	Plan.bloc(c, V(n * 16 + 30, 46, 3), cadre * C(0, 23 - e, 16.5), "Blindage", Color3.fromRGB(98, 98, 112))
end
mur(C(0, 0, -LONG) * A(0, math.pi, 0), 8, 0)
mur(C(0, 0, LONG), 8, 0)
mur(C(LARGE, 0, 0) * A(0, math.pi / 2, 0), 6, 0.04)
mur(C(-LARGE, 0, 0) * A(0, -math.pi / 2, 0), 6, 0.04)

-- Le grand creuset, au-dessus du mur du fond, verse son métal dans le canal.
local grand = C(0, 26, -LONG - 7)
Plan.piece(c, "Creuset", grand, 2.4, { Leger = true, Lueur = METAL })
Plan.bloc(c, V(3.4, 40, 1.2), C(0, 20, -LONG + 1.6), "Neon", METAL, true)
Plan.bloc(c, V(6, 1.4, 9), C(0, 40.4, -LONG - 2) * A(rad(-8), 0, 0), "Blindage", SOMBRE, true)
Plan.lampe(c, V(0, 14, -LONG + 7), BRAISE, 50, 3.2)
for _, x in { -1, 1 } do
	Plan.lampe(c, V(x * 19, 5, 24), BRAISE, 34, 1.8)
	Plan.lampe(c, V(x * 19, 5, -14), BRAISE, 34, 1.8)
	Plan.lampe(c, V(x * 50, 26, 0), Plan.Froid, 60, 2.2, { Vers = V(x * 20, 0, 0), Angle = 100, Ombre = x > 0 })
end

-- À couvert. Tout est symétrique : personne n'a le meilleur côté.
for _, x in { -1, 1 } do
	Plan.piece(c, "Creuset", C(x * 28.5, 0, -16) * A(0, math.pi / 2, 0), 0.8, { Lueur = METAL })
	Plan.piece(c, "Citerne", C(x * 28, 0, 22) * A(0, x, 0), 0.95, { Lueur = BRAISE })
	Plan.piece(c, "Barriere", C(x * 9.5, 0, 9) * A(0, rad(x * 70), 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Pilier", C(x * 10, 0, -14), 0.85, { Lueur = BRAISE })
	Plan.piece(c, "Barriere", C(x * 53, 4.8, 14) * A(0, math.pi / 2, 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Caisse", C(x * 55, 4.8, -14) * A(0, x * 0.3, 0))
	Plan.piece(c, "Caisse", C(x * 57.6, 4.8, -19.4) * A(0, x * 0.1, 0))
	Plan.piece(c, "Pilier", C(x * 34, 0, 41), 0.95, { Lueur = BRAISE })
	Plan.piece(c, "Pilier", C(x * 34, 0, -41), 0.95, { Lueur = BRAISE })
	Plan.piece(c, "Tuyaux", C(x * (LARGE - 2.6), 11.4, 24) * A(0, x * math.pi / 2, 0))
	Plan.piece(c, "Tuyaux", C(x * (LARGE - 2.6), 11.4, -24) * A(0, x * math.pi / 2, 0))
	for _, z in { -24, 24 } do
		local cadre = C(x * (LARGE + 14.5), 20, z) * A(0, x * math.pi / 2, 0)
		Plan.piece(c, "Turbine", cadre, 1.2, { Lueur = BRAISE })
		Plan.piece(c, "Helice", cadre * C(0, 9, 0), 1.2, { Anime = "Tourne", Lueur = BRAISE })
	end
	for _, z in { -1, 1 } do
		Plan.piece(c, "Citerne", C(x * 40, 16, z * (LONG + 9)), 1.5, { Leger = true, Lueur = BRAISE })
	end
end
Plan.piece(c, "Barriere", C(0, 0, 40), nil, { Lueur = BRAISE })

-- Charpente et moules suspendus : un robot en cours de montage au bout de deux bras.
for i = -2, 2 do
	Plan.bloc(c, V(150, 1.4, 2), C(0, 45, i * 22), "Blindage", SOMBRE, true)
end
for _, x in { -1, 1 } do
	Plan.bloc(c, V(2, 1.4, 120), C(x * 26, 46.4, 0), "Blindage", SOMBRE, true)
end
Plan.robot(c, C(0, 27, LONG + 9), 1.9, { Pattes = "90999909", Rayon = 2.4 })
Plan.piece(c, "Bras", C(-17, 16.2, LONG + 9) * A(0, rad(-90), 0), 1.6, { Leger = true, Anime = "Balance" })
Plan.piece(c, "Bras", C(17, 16.2, LONG + 9) * A(0, rad(90), 0), 1.6, { Leger = true, Anime = "Balance" })
Plan.piece(c, "Plateforme", C(0, 16.2, LONG + 9), V(1, 4.4, 0.55), { Leger = true, Lueur = BRAISE })

for _, x in { -1, 1 } do
	table.insert(c.Departs, C(x * 52, 4.8, 34) * A(0, rad(x * 57), 0))
	table.insert(c.Departs, C(x * 52, 4.8, -34) * A(0, rad(x * 123), 0))
	table.insert(c.Pilotes, C(x * (LARGE + 7), 16.2, 0) * A(0, x * math.pi / 2, 0))
	table.insert(c.Pilotes, C(x * 25, 16.2, LONG + 5))
	table.insert(c.Pilotes, C(x * 25, 16.2, -LONG - 5) * A(0, math.pi, 0))
end
table.insert(c.Departs, C(0, 0, 32))
table.insert(c.Departs, C(0, 0, -38) * A(0, math.pi, 0))
for _, p in { { 0, 0, 2 }, { 0, 0, -22 }, { 10, 0, 26 }, { -10, 0, 26 }, { 38, 2.4, 6 }, { -38, 2.4, 6 }, { 38, 2.4, -24 }, { -38, 2.4, -24 }, { 46.5, 4.8, 0 }, { -46.5, 4.8, 0 } } do
	table.insert(c.Largages, V(p[1], p[2], p[3]))
end

c.Ambiance = {
	Heure = 21.5,
	Latitude = 20,
	Force = 1.1,
	Ambiant = Color3.fromRGB(74, 66, 84),
	Dehors = Color3.fromRGB(96, 86, 108),
	Soleil = Color3.fromRGB(0, 0, 0),
	Exposition = 0.25,
	Air = { Densite = 0.34, Decalage = 0, Couleur = Color3.fromRGB(120, 78, 66), Fond = Color3.fromRGB(110, 44, 20), Eclat = 0, Brume = 1.6 },
	Teinte = { Contraste = 0.14, Saturation = 0.1, Couleur = Color3.fromRGB(255, 244, 236) },
	Eclat = 0.6,
	Poussiere = "Braises",
}
return c
