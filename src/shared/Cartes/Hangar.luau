--!strict
-- Le hangar : là où tout le monde arrive. Statue géante du robot au milieu, un portail par arène au fond, et entre eux, plus grand et bleu,
-- celui des modes de jeu.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local LARGE, FOND, DEVANT = 80, -86, 58 -- murs de côté en ±X, mur du fond, mur derrière l'arrivée
local MILIEU = (FOND + DEVANT) / 2

local c = Plan.carte("Hangar", "LE HANGAR", "Choisis une arène ou un mode de jeu", V(0, 0, 0), { Min = Vector2.new(-LARGE + 0.5, FOND + 0.5), Max = Vector2.new(LARGE - 0.5, DEVANT - 0.5) }, 124, 74)

-- Sol : grandes plaques, allée centrale plus claire, lignes au sol qui mènent aux portails.
Plan.bloc(c, V(178, 4, 166), C(0, -2, MILIEU), "Pont", Color3.fromRGB(88, 92, 102))
Plan.cylindre(c, 58, 0.5, C(0, -0.15, -4), "Beton", Color3.fromRGB(92, 96, 106), true)
Plan.cylindre(c, 50, 0.5, C(0, -0.1, -4), "Pont", Color3.fromRGB(128, 132, 142), true)
Plan.bloc(c, V(16, 0.5, 32), C(0, -0.13, 40), "Pont", Color3.fromRGB(128, 132, 142), true)
for _, x in { -8.4, 8.4 } do
	Plan.bloc(c, V(0.5, 0.5, 30), C(x, -0.17, 40), "Neon", ORANGE, true)
end
-- Angle et distance de chacun, vus du pied de la statue. Sans carte : les modes de jeu.
type Portail = { Carte: string?, Angle: number, Loin: number, Taille: number }
local PORTAILS: { Portail } = {
	{ Carte = "Casse", Angle = 77, Loin = 66, Taille = 1 },
	{ Carte = "Abysses", Angle = 50, Loin = 74, Taille = 1 },
	{ Carte = "Arene", Angle = 24, Loin = 78, Taille = 1 },
	{ Carte = nil, Angle = 0, Loin = 78, Taille = 1.2 },
	{ Carte = "Entrepot", Angle = -24, Loin = 78, Taille = 1 },
	{ Carte = "Niveau0", Angle = -50, Loin = 74, Taille = 1 },
	{ Carte = "Fonderie", Angle = -77, Loin = 66, Taille = 1 },
}
for _, x in PORTAILS do
	local axe = C(0, 0, -4) * A(0, rad(x.Angle), 0)
	for _, cote in { -5.4 * x.Taille, 5.4 * x.Taille } do
		Plan.bloc(c, V(0.45, 0.5, 36), axe * C(cote, -0.17, -44), "Neon", if x.Carte then ORANGE else Plan.Bleu, true)
	end
	Plan.bloc(c, V(10 * x.Taille, 0.5, 38), axe * C(0, -0.13 - math.abs(x.Angle) * 1e-4, -44), "Pont", Color3.fromRGB(128, 132, 142), true)
end

-- Murs : un rang de blindage, puis de la tôle sombre jusqu'aux poutres.
local function mur(cadre: CFrame, long: number)
	Plan.bloc(c, V(long + 8, 34, 3), cadre * C(0, 28.5, 2.6), "Blindage", Color3.fromRGB(104, 110, 124))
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
mur(C(0, 0, FOND) * A(0, math.pi, 0), 160)
mur(C(0, 0, DEVANT), 160)
mur(C(LARGE, 0, MILIEU) * A(0, math.pi / 2, 0), 144)
mur(C(-LARGE, 0, MILIEU) * A(0, -math.pi / 2, 0), 144)

-- Toit : poutres et panneaux, ouvert au-dessus de la statue pour laisser entrer le soleil.
for i = -5, 3 do
	local z = i * 17 + 1
	for _, y in { 44, 40 } do
		Plan.bloc(c, V(162, 1, 1.4), C(0, y, z), "Blindage", SOMBRE, true)
	end
	for k = -9, 8 do
		Plan.bloc(c, V(0.6, 0.6, 9.9), C((k + 0.5) * 9, 42, z) * A(0, math.pi / 2, 0) * A(rad(if k % 2 == 0 then 24 else -24), 0, 0), "Blindage", SOMBRE, true)
	end
end
for _, x in { -1, 1 } do
	Plan.bloc(c, V(58, 1, 148), C(x * 54, 45.4, MILIEU), "Tole", Color3.fromRGB(100, 105, 118))
end
Plan.bloc(c, V(50, 1, 26), C(0, 45.4, 47), "Tole", Color3.fromRGB(100, 105, 118))
Plan.bloc(c, V(50, 1, 52), C(0, 45.4, -62), "Tole", Color3.fromRGB(100, 105, 118))

-- La statue : le robot, trois fois plus grand, sur son plateau. On passe entre ses pattes.
Plan.piece(c, "Plateforme", C(0, -1.5, -4), V(2.35, 1, 2.35))
Plan.robot(c, C(0, 0.9, -4) * A(0, math.pi, 0), 3.1, { Site = 0.2, Lacet = 0.35, Tete = A(0.12, -0.12, 0) }, true)
Plan.lampe(c, V(0, 4, -4), ORANGE, 26, 1.6)
Plan.lampe(c, V(0, 43, 22), Plan.Froid, 60, 5, { Vers = V(0, 18, -4), Ombre = true, Angle = 60 })

-- Portails.
for _, p in PORTAILS do
	local cadre = C(0, 0, -4) * A(0, rad(p.Angle), 0) * C(0, 0, -p.Loin)
	Plan.piece(c, "Porte", cadre, p.Taille, { Lueur = if p.Carte then nil else Plan.Bleu })
	-- Pieds du panneau que chaque écran pose au-dessus (DecorController).
	for _, x in { -8, 8 } do
		Plan.bloc(c, V(0.7, 10, 0.7), cadre * C(x * p.Taille, 22 * p.Taille, 0), "Blindage", SOMBRE, true)
	end
	table.insert(c.Portes, { Vers = p.Carte, Cadre = cadre, Taille = p.Taille })
	Plan.lampe(c, (cadre * C(0, 8, 5)).Position, if p.Carte then ORANGE else Plan.Bleu, 22 * p.Taille, 1.8)
end

-- Côté droit : atelier, un robot sans pattes avant sur son socle entre deux bras de réparation.
local function baie(cadre: CFrame, pattes: string?, lacet: number)
	Plan.piece(c, "Socle", cadre)
	Plan.robot(c, cadre * C(0, 1, 0), 1, { Pattes = pattes, Baisse = if pattes then 0.5 else 0, Lacet = lacet })
	Plan.bloc(c, V(6.4, 2, 6.4), cadre * C(0, 5, 0), "SmoothPlastic", SOMBRE).Barriere = true
end
local atelier = C(66, 0, 10) * A(0, math.pi / 2, 0)
baie(atelier, "09999990", 0.3)
Plan.piece(c, "Bras", atelier * C(-10, 0, 4) * A(0, rad(-52), 0), 0.95)
Plan.piece(c, "Bras", atelier * C(10, 0, 4) * A(0, rad(52), 0), 0.95)
Plan.piece(c, "Console", atelier * C(0, 0, -10.5))
Plan.lampe(c, (atelier * C(0, 15, -3)).Position, Plan.Chaud, 26, 2.2)
Plan.patte(c, V(62, 4.4, 32), V(69, 0.4, 35), 1, false, 0.4)
Plan.piece(c, "Caisse", C(71, 0, 30) * A(0, 0.2, 0))
Plan.piece(c, "Caisse", C(71.4, 4.95, 30.4) * A(0, 0.5, 0), 0.72)
Plan.piece(c, "Citerne", C(68, 0, 47), 1.1)
Plan.piece(c, "Conteneur", C(70, 0, -64) * A(0, 0.05, 0), 1.15, { Teinte = Color3.fromRGB(190, 205, 230) })
Plan.piece(c, "Caisse", C(60, 0, -74) * A(0, 0.5, 0))
Plan.piece(c, "Tuyaux", C(LARGE - 0.6, 13, 30) * A(0, math.pi / 2, 0))

-- Côté gauche : le garage. Chacun y voit son propre robot, sur un plateau qui tourne (GarageController), et change ses pièces et ses couleurs.
local garage = C(-62, 0, 10) * A(0, -math.pi / 2, 0)
Plan.cylindre(c, 21, 0.5, garage * C(0, -0.17, 0), "Neon", ORANGE, true)
Plan.cylindre(c, 20, 0.5, garage * C(0, -0.12, 0), "Pont", SOMBRE, true)
Plan.piece(c, "Socle", garage)
Plan.bloc(c, V(9, 8, 9), garage * C(0, 5, 0), "SmoothPlastic", SOMBRE).Barriere = true
for _, x in { -1, 1 } do
	Plan.piece(c, "Bras", garage * C(x * 10.5, 0, 7) * A(0, rad(x * 58), 0), 1.05)
	Plan.piece(c, "Console", garage * C(x * 12.5, 0, -5) * A(0, rad(x * 50), 0))
	-- Le fond : un grand panneau sombre entre deux rampes de lumière.
	Plan.bloc(c, V(0.7, 21, 0.5), garage * C(x * 15.4, 12.6, 15.6), "Neon", ORANGE, true)
	Plan.bloc(c, V(1.6, 23, 1.6), garage * C(x * 16.6, 12.4, 15.6), "Blindage", SOMBRE, true)
	Plan.bloc(c, V(0.4, 14, 0.4), garage * C(x * 10.4, 10.5, 15.5), "Neon", Plan.Bleu, true)
end
Plan.bloc(c, V(32, 23, 0.6), garage * C(0, 12.4, 16), "Pont", Color3.fromRGB(70, 74, 86), true)
Plan.lampe(c, (garage * C(-9, 17, -14)).Position, Plan.Chaud, 44, 10, { Vers = (garage * C(0, 4, 0)).Position, Ombre = true, Angle = 62 })
Plan.lampe(c, (garage * C(9, 12, -13)).Position, Plan.Froid, 40, 5, { Vers = (garage * C(0, 5, 0)).Position, Angle = 70 })
Plan.lampe(c, (garage * C(0, 16, 11)).Position, Plan.Bleu, 26, 1.6)
local zone = garage * C(0, 0, -15.5)
Plan.bloc(c, V(11, 0.5, 6.6), zone * C(0, -0.14, 0), "Neon", ORANGE, true)
Plan.bloc(c, V(10.4, 0.5, 6), zone * C(0, -0.09, 0), "Pont", SOMBRE, true)
c.Garage = { Cadre = garage, Zone = zone }
Plan.piece(c, "Conteneur", C(-69, 0, 41) * A(0, 0.06, 0), 1.15, { Teinte = Color3.fromRGB(255, 190, 150) })
Plan.piece(c, "Caisse", C(-57, 0, 46) * A(0, -0.25, 0))
Plan.piece(c, "Caisse", C(-56.4, 0, 40) * A(0, 0.12, 0), 0.8)
Plan.piece(c, "Citerne", C(-69, 0, -68) * A(0, 1, 0), 1.15)
Plan.piece(c, "Caisse", C(-59, 0, -76) * A(0, 0.2, 0))
Plan.piece(c, "Caisse", C(-56.8, 4.95, 45.8) * A(0, 0.3, 0), 0.62)

-- Grands ventilateurs au-dessus de l'entrée et sur les côtés, piliers autour de la statue.
for _, x in { -36, 36 } do
	local cadre = C(x, 15, DEVANT - 1)
	Plan.piece(c, "Turbine", cadre)
	Plan.piece(c, "Helice", cadre * C(0, 7.5, 0), nil, { Anime = "Tourne" })
end
for _, x in { -1, 1 } do
	Plan.piece(c, "Pilier", C(x * 30, 0, 26) * A(0, rad(45), 0), 0.9)
	Plan.piece(c, "Pilier", C(x * 17, 0, 51), 0.9)
	Plan.lampe(c, V(x * 50, 30, -48), Plan.Froid, 60, 1.8)
	-- Rampes de lumière sous les poutres.
	for i = -4, 2 do
		Plan.bloc(c, V(1.2, 0.5, 10), C(x * 40, 39.2, i * 17 + 9.5), "Neon", Color3.fromRGB(190, 210, 235), true)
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
	Son = "FondHangar",
}
return c
