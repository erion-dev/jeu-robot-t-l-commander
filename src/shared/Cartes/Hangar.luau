--!strict
-- Le hangar : là où tout le monde arrive. Statue géante du robot au milieu, trois portails vers les arènes au fond.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local LARGE, FOND, DEVANT = 54, -56, 58 -- murs de côté en ±X, mur du fond, mur derrière l'arrivée

local c = Plan.carte("Hangar", "LE HANGAR", "Choisis une arène", V(0, 0, 0), 90, 50)

-- Sol : grandes plaques, allée centrale plus claire, lignes au sol qui mènent aux portails.
Plan.bloc(c, V(140, 4, 140), C(0, -2, 0), "Pont", Color3.fromRGB(88, 92, 102))
Plan.cylindre(c, 58, 0.5, C(0, -0.15, -4), "Beton", Color3.fromRGB(92, 96, 106), true)
Plan.cylindre(c, 50, 0.5, C(0, -0.1, -4), "Pont", Color3.fromRGB(128, 132, 142), true)
Plan.bloc(c, V(16, 0.5, 32), C(0, -0.13, 40), "Pont", Color3.fromRGB(128, 132, 142), true)
for _, x in { -8.4, 8.4 } do
	Plan.bloc(c, V(0.5, 0.5, 30), C(x, -0.17, 40), "Neon", ORANGE, true)
end
for _, d in { 0, -60, 60 } do
	local axe = C(0, 0, -4) * A(0, rad(d), 0)
	for _, x in { -5.4, 5.4 } do
		Plan.bloc(c, V(0.45, 0.5, 18), axe * C(x, -0.17, -34), "Neon", ORANGE, true)
	end
	Plan.bloc(c, V(10, 0.5, 20), axe * C(0, -0.13, -34), "Pont", Color3.fromRGB(128, 132, 142), true)
end

-- Murs : un rang de blindage, puis de la tôle sombre jusqu'aux poutres.
local function mur(cadre: CFrame, long: number)
	Plan.bloc(c, V(long, 34, 3), cadre * C(0, 28.5, 2.6), "Blindage", Color3.fromRGB(104, 110, 124))
	local n = math.floor(long / 16 + 0.5)
	for i = 1, n do
		Plan.piece(c, "Mur", cadre * C((i - (n + 1) / 2) * 16, 0, 0))
	end
	for i = 0, n do
		Plan.bloc(c, V(1.6, 33, 1.6), cadre * C((i - n / 2) * 16, 28.5, 0.6), "Blindage", SOMBRE, true)
	end
	-- Deux longues bandes de lumière froide, hautes et étroites comme des fenêtres.
	for i = 1, n do
		Plan.bloc(c, V(11, 2.2, 0.4), cadre * C((i - (n + 1) / 2) * 16, 33, 1), "Neon", Color3.fromRGB(150, 185, 225), true)
	end
end
mur(C(0, 0, FOND) * A(0, math.pi, 0), 112)
mur(C(0, 0, DEVANT), 112)
mur(C(LARGE, 0, 1) * A(0, math.pi / 2, 0), 112)
mur(C(-LARGE, 0, 1) * A(0, -math.pi / 2, 0), 112)

-- Toit : poutres et panneaux, ouvert au-dessus de la statue pour laisser entrer le soleil.
for i = -3, 3 do
	local z = i * 17 + 1
	for _, y in { 44, 40 } do
		Plan.bloc(c, V(110, 1, 1.4), C(0, y, z), "Blindage", SOMBRE, true)
	end
	for k = -6, 5 do
		Plan.bloc(c, V(0.6, 0.6, 9.9), C((k + 0.5) * 9, 42, z) * A(0, math.pi / 2, 0) * A(rad(if k % 2 == 0 then 24 else -24), 0, 0), "Blindage", SOMBRE, true)
	end
end
for _, x in { -1, 1 } do
	Plan.bloc(c, V(30, 1, 120), C(x * 40, 45.4, 1), "Tole", Color3.fromRGB(100, 105, 118))
end
Plan.bloc(c, V(50, 1, 26), C(0, 45.4, 47), "Tole", Color3.fromRGB(100, 105, 118))
Plan.bloc(c, V(50, 1, 22), C(0, 45.4, -47), "Tole", Color3.fromRGB(100, 105, 118))

-- La statue : le robot, trois fois plus grand, sur son plateau. On passe entre ses pattes.
Plan.piece(c, "Plateforme", C(0, -1.5, -4), V(2.35, 1, 2.35))
Plan.robot(c, C(0, 0.9, -4) * A(0, math.pi, 0), 3.1, { Site = 0.2, Lacet = 0.35, Tete = A(0.12, -0.12, 0) }, true)
Plan.lampe(c, V(0, 4, -4), ORANGE, 26, 1.6)
Plan.lampe(c, V(0, 43, 22), Plan.Froid, 60, 5, { Vers = V(0, 18, -4), Ombre = true, Angle = 60 })

-- Portails.
for _, p in { { "Arene", 0 }, { "Casse", 60 }, { "Fonderie", -60 } } do
	local cadre = C(0, 0, -4) * A(0, rad(p[2] :: number), 0) * C(0, 0, if p[2] == 0 then -46 else -42)
	Plan.piece(c, "Porte", cadre)
	-- Pieds du panneau que chaque écran pose au-dessus (DecorController).
	for _, x in { -8, 8 } do
		Plan.bloc(c, V(0.7, 10, 0.7), cadre * C(x, 22, 0), "Blindage", SOMBRE, true)
	end
	table.insert(c.Portes, { Vers = p[1] :: string, Cadre = cadre })
	Plan.lampe(c, (cadre * C(0, 8, 5)).Position, ORANGE, 22, 1.8)
end

-- Côté droit : atelier, un robot sans pattes avant sur son socle entre deux bras de réparation.
local function baie(cadre: CFrame, pattes: string?, lacet: number)
	Plan.piece(c, "Socle", cadre)
	Plan.robot(c, cadre * C(0, 1, 0), 1, { Pattes = pattes, Baisse = if pattes then 0.5 else 0, Lacet = lacet })
	Plan.bloc(c, V(6.4, 2, 6.4), cadre * C(0, 5, 0), "SmoothPlastic", SOMBRE).Barriere = true
end
local atelier = C(41, 0, 14) * A(0, math.pi / 2, 0)
baie(atelier, "09999990", 0.3)
Plan.piece(c, "Bras", atelier * C(-10, 0, 4) * A(0, rad(-52), 0), 0.95)
Plan.piece(c, "Bras", atelier * C(10, 0, 4) * A(0, rad(52), 0), 0.95)
Plan.piece(c, "Console", atelier * C(0, 0, -10.5))
Plan.lampe(c, (atelier * C(0, 15, -3)).Position, Plan.Chaud, 26, 2.2)
Plan.patte(c, V(38, 4.4, 34), V(45, 0.4, 37), 1, false, 0.4)
Plan.piece(c, "Caisse", C(46, 0, 32) * A(0, 0.2, 0))
Plan.piece(c, "Caisse", C(46.4, 4.95, 32.4) * A(0, 0.5, 0), 0.72)
Plan.piece(c, "Citerne", C(45, 0, 46), 0.9)
Plan.piece(c, "Tuyaux", C(LARGE - 0.6, 13, 30) * A(0, math.pi / 2, 0))

-- Côté gauche : robot prêt à partir, réserve.
local pret = C(-41, 0, 14) * A(0, -math.pi / 2, 0)
baie(pret, nil, -0.25)
Plan.piece(c, "Console", pret * C(0, 0, -10.5))
Plan.lampe(c, (pret * C(0, 15, -3)).Position, Plan.Chaud, 26, 2.2)
Plan.piece(c, "Conteneur", C(-44, 0, 40) * A(0, 0.06, 0), nil, { Teinte = Color3.fromRGB(255, 190, 150) })
Plan.piece(c, "Caisse", C(-34, 0, 45) * A(0, -0.25, 0))
Plan.piece(c, "Caisse", C(-33.4, 0, 39) * A(0, 0.12, 0), 0.8)
Plan.piece(c, "Caisse", C(-33.8, 4.95, 44.8) * A(0, 0.3, 0), 0.62)
Plan.piece(c, "Rambarde", pret * C(-9.5, 0, -4) * A(0, math.pi / 2, 0))
Plan.piece(c, "Rambarde", pret * C(9.5, 0, -4) * A(0, math.pi / 2, 0))

-- Grands ventilateurs au-dessus de l'entrée et sur les côtés, piliers autour de la statue.
for _, x in { -30, 30 } do
	local cadre = C(x, 15, DEVANT - 1)
	Plan.piece(c, "Turbine", cadre)
	Plan.piece(c, "Helice", cadre * C(0, 7.5, 0), nil, { Anime = "Tourne" })
end
for _, x in { -1, 1 } do
	Plan.piece(c, "Pilier", C(x * 30, 0, 26) * A(0, rad(45), 0), 0.9)
	Plan.piece(c, "Pilier", C(x * 17, 0, 51), 0.9)
	Plan.lampe(c, V(x * 38, 30, -34), Plan.Froid, 50, 1.6)
	-- Rampes de lumière sous les poutres.
	for i = -2, 2 do
		Plan.bloc(c, V(1.2, 0.5, 10), C(x * 36, 39.2, i * 17 + 9.5), "Neon", Color3.fromRGB(190, 210, 235), true)
	end
end

for i = -1, 1 do
	for k = 0, 1 do
		table.insert(c.Pilotes, C(i * 5, 0, 36 + k * 6))
	end
end

c.Ambiance = {
	Heure = 14.2,
	Latitude = 18,
	Force = 2.4,
	Ambiant = Color3.fromRGB(66, 70, 84),
	Dehors = Color3.fromRGB(96, 102, 120),
	Soleil = Color3.fromRGB(24, 14, 4),
	Exposition = 0.05,
	Air = { Densite = 0.3, Decalage = 0, Couleur = Color3.fromRGB(150, 152, 165), Fond = Color3.fromRGB(110, 90, 90), Eclat = 0.1, Brume = 1 },
	Teinte = { Contraste = 0.1, Saturation = 0.1, Couleur = Color3.fromRGB(255, 252, 248) },
	Eclat = 0.4,
	Poussiere = "Poussiere",
}
return c
