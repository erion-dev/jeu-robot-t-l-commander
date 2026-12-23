--!strict
-- La fonderie : là où les robots sont coulés. De nuit, éclairée par le métal en fusion ; deux terrasses de chaque côté.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE, BRAISE = Plan.Sombre, Plan.Orange, Plan.Braise
local LARGE, LONG = 104, 80 -- demi-côtés : faces intérieures des murs
local METAL = Color3.fromRGB(255, 120, 34)

local c = Plan.carte("Fonderie", "LA FONDERIE", "Attention, c'est chaud", V(-3000, 0, 0), { Min = Vector2.new(-LARGE + 1.2, -LONG + 1.2), Max = Vector2.new(LARGE - 1.2, LONG - 1.2) }, 142, 92)

Plan.bloc(c, V(250, 4, 204), C(0, -2, 0), "Grille", Color3.fromRGB(112, 114, 124))
Plan.bloc(c, V(100, 0.5, 96), C(0, -0.2, 0), "Pont", Color3.fromRGB(98, 100, 110), true)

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
	canal(C(x * 30, 0, 0), 5, 156)
end
canal(C(0, 0, 36), 4, 56)
canal(C(0, 0, -50) * A(0, math.pi / 2, 0), 4, 54)

-- Terrasses : une marche, puis une autre.
for _, x in { -1, 1 } do
	Plan.bloc(c, V(18, 2.4, 116), C(x * 65, 1.2, 0), "Pont", Color3.fromRGB(112, 116, 126))
	Plan.bloc(c, V(30, 4.8, 160), C(x * 89, 2.4, 0), "Pont", Color3.fromRGB(120, 124, 134))
	Plan.bloc(c, V(0.5, 0.5, 116), C(x * 55.95, 2, 0), "Neon", ORANGE, true)
	Plan.bloc(c, V(0.5, 0.5, 160), C(x * 73.95, 4.4, 0), "Neon", ORANGE, true)
end

-- Murs : 13 pans de long, 10 de large.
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
mur(C(0, 0, -LONG) * A(0, math.pi, 0), 13, 0)
mur(C(0, 0, LONG), 13, 0)
mur(C(LARGE, 0, 0) * A(0, math.pi / 2, 0), 10, 0.04)
mur(C(-LARGE, 0, 0) * A(0, -math.pi / 2, 0), 10, 0.04)

-- Le grand creuset, au-dessus du mur du fond, verse son métal dans le canal.
local grand = C(0, 26, -LONG - 7)
Plan.piece(c, "Creuset", grand, 2.4, { Leger = true, Lueur = METAL })
Plan.bloc(c, V(3.4, 40, 1.2), C(0, 20, -LONG + 1.6), "Neon", METAL, true)
Plan.bloc(c, V(6, 1.4, 9), C(0, 40.4, -LONG - 2) * A(rad(-8), 0, 0), "Blindage", SOMBRE, true)
Plan.lampe(c, V(0, 14, -LONG + 7), BRAISE, 50, 3.2)
for _, x in { -1, 1 } do
	Plan.lampe(c, V(x * 30, 6, 42), BRAISE, 44, 2)
	Plan.lampe(c, V(x * 30, 6, -26), BRAISE, 44, 2)
	Plan.lampe(c, V(x * 84, 30, 0), Plan.Froid, 60, 2.6, { Vers = V(x * 50, 0, 0), Angle = 110, Ombre = x > 0 })
end

-- À couvert. Tout est symétrique : personne n'a le meilleur côté.
for _, x in { -1, 1 } do
	Plan.piece(c, "Creuset", C(x * 44, 0, -28) * A(0, math.pi / 2, 0), nil, { Lueur = METAL })
	Plan.piece(c, "Creuset", C(x * 17, 0, 62) * A(0, x * 0.5, 0), 0.8, { Lueur = METAL })
	Plan.piece(c, "Citerne", C(x * 43, 0, 30) * A(0, x, 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Citerne", C(x * 46, 0, 66) * A(0, x * 2, 0), 0.9, { Lueur = BRAISE })
	Plan.piece(c, "Barriere", C(x * 15, 0, 14) * A(0, rad(x * 70), 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Barriere", C(x * 43, 0, 4) * A(0, rad(x * -80), 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Pilier", C(x * 16, 0, -20), 0.9, { Lueur = BRAISE })
	Plan.piece(c, "Pilier", C(x * 14, 0, 36), 0.8, { Lueur = BRAISE })
	Plan.piece(c, "Conteneur", C(x * 44, 0, -62) * A(0, x * 1.2, 0), nil, { Teinte = Color3.fromRGB(255, 190, 150), Lueur = BRAISE })
	-- Première terrasse.
	Plan.piece(c, "Barriere", C(x * 66, 2.4, 22) * A(0, rad(x * 82), 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Caisse", C(x * 63, 2.4, -14) * A(0, x * 0.4, 0))
	-- Seconde terrasse.
	Plan.piece(c, "Barriere", C(x * 84, 4.8, 34) * A(0, math.pi / 2, 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Barriere", C(x * 84, 4.8, -34) * A(0, math.pi / 2, 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Conteneur", C(x * 90, 4.8, 2) * A(0, x * 0.12, 0), nil, { Teinte = Color3.fromRGB(200, 206, 220), Lueur = BRAISE })
	Plan.piece(c, "Caisse", C(x * 82, 4.8, -12) * A(0, x * 0.3, 0))
	Plan.piece(c, "Caisse", C(x * 95, 4.8, -46) * A(0, x * 0.1, 0))
	Plan.piece(c, "Pilier", C(x * 62, 0, 70), 0.95, { Lueur = BRAISE })
	Plan.piece(c, "Pilier", C(x * 62, 0, -70), 0.95, { Lueur = BRAISE })
	for _, z in { -56, -24, 24, 56 } do
		Plan.piece(c, "Tuyaux", C(x * (LARGE - 2.6), 11.4, z) * A(0, x * math.pi / 2, 0))
	end
	for _, z in { -48, 0, 48 } do
		local cadre = C(x * (LARGE + 14.5), 20, z) * A(0, x * math.pi / 2, 0)
		Plan.piece(c, "Turbine", cadre, 1.2, { Lueur = BRAISE })
		Plan.piece(c, "Helice", cadre * C(0, 9, 0), 1.2, { Anime = "Tourne", Lueur = BRAISE })
	end
	for _, z in { -1, 1 } do
		Plan.piece(c, "Citerne", C(x * 62, 16, z * (LONG + 9)), 1.7, { Leger = true, Lueur = BRAISE })
	end
end
Plan.piece(c, "Barriere", C(0, 0, 70), nil, { Lueur = BRAISE })
Plan.piece(c, "Barriere", C(0, 0, -34), nil, { Lueur = BRAISE })

-- Charpente et moules suspendus : un robot en cours de montage au bout de deux bras.
for i = -3, 3 do
	Plan.bloc(c, V(230, 1.4, 2), C(0, 45, i * 25), "Blindage", SOMBRE, true)
end
for _, x in { -1, 1 } do
	Plan.bloc(c, V(2, 1.4, 184), C(x * 40, 46.4, 0), "Blindage", SOMBRE, true)
end
Plan.robot(c, C(0, 27, LONG + 9), 1.9, { Pattes = "90999909", Rayon = 2.4 })
Plan.piece(c, "Bras", C(-17, 16.2, LONG + 9) * A(0, rad(-90), 0), 1.6, { Leger = true, Anime = "Balance" })
Plan.piece(c, "Bras", C(17, 16.2, LONG + 9) * A(0, rad(90), 0), 1.6, { Leger = true, Anime = "Balance" })
Plan.piece(c, "Plateforme", C(0, 16.2, LONG + 9), V(1, 4.4, 0.55), { Leger = true, Lueur = BRAISE })

for _, x in { -1, 1 } do
	table.insert(c.Departs, Plan.versCentre(V(x * 88, 4.8, 58)))
	table.insert(c.Departs, Plan.versCentre(V(x * 88, 4.8, -62)))
	table.insert(c.Pilotes, C(x * (LARGE + 7), 16.2, 0) * A(0, x * math.pi / 2, 0))
	table.insert(c.Pilotes, C(x * 36, 16.2, LONG + 5))
	table.insert(c.Pilotes, C(x * 36, 16.2, -LONG - 5) * A(0, math.pi, 0))
end
table.insert(c.Departs, C(0, 0, 54))
table.insert(c.Departs, C(0, 0, -64) * A(0, math.pi, 0))
for _, p in {
	{ 0, 0, 2 }, { 0, 0, -44 }, { 18, 0, 48 }, { -18, 0, 48 }, { 65, 2.4, 4 }, { -65, 2.4, 4 }, { 65, 2.4, -40 }, { -65, 2.4, -40 },
	{ 78, 4.8, 18 }, { -78, 4.8, 18 }, { 30, 0, -72 }, { -30, 0, -72 },
} do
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
