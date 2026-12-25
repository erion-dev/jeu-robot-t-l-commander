--!strict
-- Le hangar : là où tout le monde arrive. Statue géante du robot au milieu, un portail par arène au fond, et entre eux, plus grand et bleu,
-- celui des modes de jeu.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local LARGE, FOND, DEVANT = 138, -152, 96 -- murs de côté en ±X, mur du fond, mur derrière l'arrivée
local MILIEU, LONG = (FOND + DEVANT) / 2, DEVANT - FOND
local TOIT = 72
local CLAIR, FONCE = Color3.fromRGB(140, 144, 154), Color3.fromRGB(108, 112, 122)
local NEON = Color3.fromRGB(150, 185, 225)

local c = Plan.carte("Hangar", "LE HANGAR", "Choisis une arène ou un mode de jeu", V(0, 0, 0), { Min = Vector2.new(-LARGE + 0.5, FOND + 0.5), Max = Vector2.new(LARGE - 0.5, DEVANT - 0.5) }, 230, 130)

-- Sol : grandes plaques, un rond-point autour de la statue, des lignes au sol qui mènent aux portails.
Plan.bloc(c, V(LARGE * 2 + 18, 4, LONG + 18), C(0, -2, MILIEU), "Pont", FONCE)
Plan.cylindre(c, 58, 0.5, C(0, -0.15, -4), "Beton", Color3.fromRGB(92, 96, 106), true)
Plan.cylindre(c, 50, 0.5, C(0, -0.1, -4), "Pont", CLAIR, true)
Plan.bloc(c, V(16, 0.5, 66), C(0, -0.13, 57), "Pont", CLAIR, true)
for _, x in { -8.4, 8.4 } do
	Plan.bloc(c, V(0.5, 0.5, 64), C(x, -0.17, 57), "Neon", ORANGE, true)
end
-- Une allée en travers, du garage à l'atelier.
Plan.bloc(c, V(208, 0.5, 11), C(0, -0.16, 36), "Pont", CLAIR, true)
for _, z in { 30.2, 41.8 } do
	Plan.bloc(c, V(208, 0.5, 0.4), C(0, -0.18, z), "Neon", NEON, true)
end
-- Angle et distance de chacun, vus du pied de la statue. Sans carte : les modes de jeu.
type Portail = { Carte: string?, Angle: number, Loin: number, Taille: number }
local PORTAILS: { Portail } = {
	{ Carte = "Casse", Angle = 81, Loin = 107, Taille = 1 },
	{ Carte = "Banquise", Angle = 65, Loin = 109, Taille = 1 },
	{ Carte = "Lune", Angle = 49, Loin = 111, Taille = 1 },
	{ Carte = "Abysses", Angle = 33, Loin = 113, Taille = 1 },
	{ Carte = "Arene", Angle = 17, Loin = 115, Taille = 1 },
	{ Carte = nil, Angle = 0, Loin = 116, Taille = 1.22 },
	{ Carte = "Entrepot", Angle = -17, Loin = 115, Taille = 1 },
	{ Carte = "Usine", Angle = -33, Loin = 113, Taille = 1 },
	{ Carte = "Niveau0", Angle = -49, Loin = 111, Taille = 1 },
	{ Carte = "Tempete", Angle = -65, Loin = 109, Taille = 1 },
	{ Carte = "Gare", Angle = -81, Loin = 107, Taille = 1 },
	{ Carte = "Fonderie", Angle = -97, Loin = 105, Taille = 1 }, -- en face, c'est le garage
}
for _, x in PORTAILS do
	local axe = C(0, 0, -4) * A(0, rad(x.Angle), 0)
	local long = x.Loin - 42
	for _, cote in { -5.4 * x.Taille, 5.4 * x.Taille } do
		Plan.bloc(c, V(0.45, 0.5, long - 2), axe * C(cote, -0.17, -38 - long / 2), "Neon", if x.Carte then ORANGE else Plan.Bleu, true)
	end
	Plan.bloc(c, V(10 * x.Taille, 0.5, long), axe * C(0, -0.13 - math.abs(x.Angle) * 1e-4, -38 - long / 2), "Pont", CLAIR, true)
end

-- Murs : un rang de blindage, puis de la tôle sombre jusqu'aux poutres, coupée de grandes fenêtres.
local function mur(cadre: CFrame, long: number)
	Plan.bloc(c, V(long + 8, TOIT - 10, 3), cadre * C(0, 11.5 + (TOIT - 10) / 2, 2.6), "Blindage", Color3.fromRGB(104, 110, 124))
	local n = math.floor(long / 16 + 0.5)
	local pas = long / n
	for i = 1, n do
		Plan.piece(c, "Mur", cadre * C((i - (n + 1) / 2) * pas, 0, 0), V(pas / 16, 1, 1))
	end
	for i = 0, n, 2 do
		Plan.bloc(c, V(2.4, TOIT - 11, 2.4), cadre * C((i - n / 2) * pas, 12 + (TOIT - 11) / 2, 0.4), "Blindage", SOMBRE, true)
	end
	-- Deux étages de fenêtres hautes : lumière froide dans des cadres sombres.
	for i = 1, n, 2 do
		local x = (i - n / 2) * pas
		if math.abs(x) < long / 2 - 4 then
			for _, e in { { 34, 13 }, { 55, 9 } } do
				Plan.bloc(c, V(pas * 1.5, e[2] + 1.4, 0.6), cadre * C(x, e[1], 0.95), "Blindage", SOMBRE, true)
				for k = -1, 1 do
					Plan.bloc(c, V(pas * 0.42, e[2], 0.6), cadre * C(x + k * pas * 0.47, e[1], 0.8), "Neon", NEON, true)
				end
			end
		end
	end
end
mur(C(0, 0, FOND) * A(0, math.pi, 0), LARGE * 2)
mur(C(0, 0, DEVANT), LARGE * 2)
mur(C(LARGE, 0, MILIEU) * A(0, math.pi / 2, 0), LONG)
mur(C(-LARGE, 0, MILIEU) * A(0, -math.pi / 2, 0), LONG)

-- Toit : fermes et panneaux, ouvert au-dessus de la statue pour laisser entrer le soleil.
for i = 0, 8 do
	local z = FOND + 14 + i * 27.5
	for _, y in { TOIT - 2, TOIT - 8 } do
		Plan.bloc(c, V(LARGE * 2 + 4, 1.4, 2), C(0, y, z), "Blindage", SOMBRE, true)
	end
	for k = -9, 8 do
		Plan.bloc(c, V(0.9, 0.9, 16), C((k + 0.5) * 15.2, TOIT - 5, z) * A(0, math.pi / 2, 0) * A(rad(if k % 2 == 0 then 21 else -21), 0, 0), "Blindage", SOMBRE, true)
	end
end
for _, x in { -1, 1 } do
	Plan.bloc(c, V(LARGE - 32, 1, LONG + 4), C(x * (LARGE + 34) / 2, TOIT, MILIEU), "Tole", Color3.fromRGB(100, 105, 118))
	-- Longues rampes de lumière sous les fermes.
	for i = 0, 7 do
		Plan.bloc(c, V(1.6, 0.6, 18), C(x * 72, TOIT - 9.4, FOND + 27.7 + i * 27.5), "Neon", Color3.fromRGB(190, 210, 235), true)
	end
end
Plan.bloc(c, V(74, 1, DEVANT - 24), C(0, TOIT, 24 + (DEVANT - 24) / 2), "Tole", Color3.fromRGB(100, 105, 118))
Plan.bloc(c, V(74, 1, -36 - FOND), C(0, TOIT, (FOND - 36) / 2), "Tole", Color3.fromRGB(100, 105, 118))

-- La statue : le robot, trois fois plus grand, sur son plateau. On passe entre ses pattes.
Plan.piece(c, "Plateforme", C(0, -1.5, -4), V(2.35, 1, 2.35))
Plan.robot(c, C(0, 0.9, -4) * A(0, math.pi, 0), 3.1, { Site = 0.2, Lacet = 0.35, Tete = A(0.12, -0.12, 0) }, true)
Plan.lampe(c, V(0, 4, -4), ORANGE, 26, 1.6)
Plan.lampe(c, V(0, 60, 26), Plan.Froid, 60, 5, { Vers = V(0, 18, -4), Ombre = true, Angle = 60 })

-- Au fond, derrière les portails : le géant des combats de boss, qui dort debout.
Plan.bloc(c, V(62, 1.4, 30), C(0, 0.7, -136), "Blindage", FONCE)
Plan.bloc(c, V(62.4, 0.4, 0.5), C(0, 1, -121), "Neon", Plan.Braise, true)
Plan.robot(c, C(0, 1.4, -137) * A(0, math.pi, 0), 6.4, { Baisse = 0.7, Rayon = 2.3, Site = -0.5, Tete = A(rad(-16), 0, 0) }, true)
for _, x in { -1, 1 } do
	Plan.lampe(c, V(x * 30, 8, -120), Plan.Braise, 50, 3)
	Plan.lampe(c, V(x * 30, 50, -98), Plan.Chaud, 60, 9, { Vers = V(0, 24, -137), Angle = 60 })
end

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
local atelier = C(118, 0, 36) * A(0, math.pi / 2, 0)
baie(atelier, "09999990", 0.3)
Plan.piece(c, "Bras", atelier * C(-10, 0, 4) * A(0, rad(-52), 0), 0.95)
Plan.piece(c, "Bras", atelier * C(10, 0, 4) * A(0, rad(52), 0), 0.95)
Plan.piece(c, "Console", atelier * C(0, 0, -10.5))
Plan.lampe(c, (atelier * C(0, 15, -3)).Position, Plan.Chaud, 26, 2.2)
Plan.patte(c, V(114, 4.4, 58), V(121, 0.4, 61), 1, false, 0.4)
Plan.piece(c, "Caisse", C(124, 0, 56) * A(0, 0.2, 0))
Plan.piece(c, "Caisse", C(124.4, 4.95, 56.4) * A(0, 0.5, 0), 0.72)
Plan.piece(c, "Citerne", C(124, 0, 74), 1.3)
Plan.piece(c, "Citerne", C(124, 0, 88), 1.3, { Teinte = Color3.fromRGB(255, 196, 160) })
Plan.piece(c, "Tuyaux", C(LARGE - 0.6, 13, 60) * A(0, math.pi / 2, 0))
Plan.piece(c, "Tuyaux", C(LARGE - 0.6, 13, 12) * A(0, math.pi / 2, 0))
-- Du fret empilé contre les murs, jamais dans une allée.
local BLEU, ROUILLE = Color3.fromRGB(190, 205, 230), Color3.fromRGB(255, 190, 150)
for _, s in { -1, 1 } do
	for i, p in { { 126, -58, 0.05, 0 }, { 114, -60, -0.08, 0 }, { 121, -59, 0.02, 1 }, { 96, -112, 0.7, 0 }, { 84, -122, 0.9, 0 }, { 90, -117, 0.78, 1 }, { 62, -138, 1.5, 0 } } do
		Plan.piece(c, "Conteneur", C(s * p[1], p[4] * 8.5 * 1.25, p[2]) * A(0, s * p[3], 0), 1.25, { Teinte = if (i + s) % 3 == 0 then BLEU elseif (i + s) % 3 == 1 then ROUILLE else nil })
	end
	for _, p in { { 104, -52, 0.5 }, { 108, -70, 0.2 }, { 72, -128, 0.9 }, { 48, -142, 0.3 }, { 128, -40, 0.1 } } do
		Plan.piece(c, "Caisse", C(s * p[1], 0, p[2]) * A(0, p[3], 0), 1.1)
	end
end

-- Côté gauche : le garage. Chacun y voit son propre robot, sur un plateau qui tourne (GarageController), et change ses pièces et ses couleurs.
local garage = C(-114, 0, 36) * A(0, -math.pi / 2, 0)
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
Plan.piece(c, "Conteneur", C(-124, 0, 74) * A(0, 0.06, 0), 1.25, { Teinte = ROUILLE })
Plan.piece(c, "Caisse", C(-110, 0, 72) * A(0, -0.25, 0), 1.1)
Plan.piece(c, "Caisse", C(-110.4, 0, 65.6) * A(0, 0.12, 0), 0.9)
Plan.piece(c, "Caisse", C(-109.8, 4.95 * 1.1, 72.2) * A(0, 0.3, 0), 0.7)
Plan.piece(c, "Citerne", C(-124, 0, 90) * A(0, 1, 0), 1.2)

-- La mezzanine, au-dessus de l'entrée : un escalier de chaque côté, et toute la salle sous les yeux.
local ETAGE, BORD = 15, DEVANT - 24
Plan.bloc(c, V(168, 1.6, 24), C(0, ETAGE - 0.8, DEVANT - 12), "Pont", CLAIR)
Plan.bloc(c, V(168, 0.5, 0.4), C(0, ETAGE - 0.8, BORD - 0.1), "Neon", ORANGE, true)
for i = -5, 5 do
	Plan.piece(c, "Rambarde", C(i * 15.2, ETAGE, BORD + 0.6), V(1.9, 1, 1))
	if i % 2 == 0 and math.abs(i) > 1 then
		Plan.bloc(c, V(2.2, ETAGE - 1.6, 2.2), C(i * 15.2, (ETAGE - 1.6) / 2, BORD + 2.2), "Blindage", SOMBRE)
	end
end
for _, x in { -1, 1 } do
	for i = 1, 14 do -- marches d'un stud : on les monte en marchant
		Plan.bloc(c, V(1.9, i + 0.4, 12), C(x * (84 + (15 - i) * 1.9 - 0.95), (i + 0.4) / 2 - 0.4, DEVANT - 8), "Pont", if i % 2 == 0 then CLAIR else FONCE)
	end
	for _, z in { -1.6, -14.4 } do
		Plan.bloc(c, V(30, 0.9, 0.9), C(x * 98.4, ETAGE / 2 + 2.6, DEVANT + z) * A(0, 0, rad(x * -27.8)), "Blindage", SOMBRE, true)
	end
	Plan.piece(c, "Console", C(x * 22, ETAGE, BORD + 3.4) * A(0, 0, 0), 1.1)
	Plan.piece(c, "Caisse", C(x * 74, ETAGE, DEVANT - 5) * A(0, 0.3 * x, 0))
	Plan.lampe(c, V(x * 40, ETAGE + 12, DEVANT - 8), Plan.Chaud, 44, 1.8)
	Plan.lampe(c, V(x * 34, 11, DEVANT - 8), ORANGE, 34, 1.2)
end

-- Grands ventilateurs au-dessus de la mezzanine, piliers de la charpente entre les portails et le long des allées.
for _, x in { -58, -22, 22, 58 } do
	local cadre = C(x, 30, DEVANT - 1.4)
	Plan.piece(c, "Turbine", cadre, 1.5)
	Plan.piece(c, "Helice", cadre * C(0, 7.5 * 1.5, 0), 1.5, { Anime = "Tourne" })
end
for _, d in { 29.5, 48.5, 67.5 } do
	for _, s in { -1, 1 } do
		Plan.piece(c, "Pilier", C(0, 0, -4) * A(0, rad(s * d), 0) * C(0, 0, -112), V(1.3, TOIT / 20, 1.3))
	end
end
for _, x in { -1, 1 } do
	Plan.piece(c, "Pilier", C(x * 30, 0, 26) * A(0, rad(45), 0), 0.9)
	Plan.piece(c, "Pilier", C(x * 17, 0, 64), V(0.7, 0.66, 0.7))
	Plan.piece(c, "Pilier", C(x * 74, 0, 54), V(1.3, TOIT / 20, 1.3))
	Plan.piece(c, "Pilier", C(x * 74, 0, 16), V(1.3, TOIT / 20, 1.3))
	Plan.lampe(c, V(x * 60, 40, -62), Plan.Froid, 60, 6, { Vers = V(x * 56, 0, -66), Angle = 120 })
	Plan.lampe(c, V(x * 98, 40, -8), Plan.Froid, 60, 6, { Vers = V(x * 96, 0, -8), Angle = 120 })
	Plan.lampe(c, V(x * 48, 40, 48), Plan.Froid, 60, 6, { Vers = V(x * 48, 0, 44), Angle = 120 })
end

for i = -1, 1 do
	for k = 0, 1 do
		table.insert(c.Pilotes, C(i * 5, 0, 36 + k * 6))
	end
end

c.Ambiance = {
	Echo = "Hangar",
	Heure = 14.2,
	Latitude = 18,
	Force = 2.4,
	Ambiant = Color3.fromRGB(94, 98, 114),
	Dehors = Color3.fromRGB(112, 118, 136),
	Soleil = Color3.fromRGB(24, 14, 4),
	Exposition = 0.05,
	Air = { Densite = 0.3, Decalage = 0, Couleur = Color3.fromRGB(150, 152, 165), Fond = Color3.fromRGB(110, 90, 90), Eclat = 0.1, Brume = 1 },
	Teinte = { Contraste = 0.1, Saturation = 0.1, Couleur = Color3.fromRGB(255, 252, 248) },
	Eclat = 0.4,
	Poussiere = "Poussiere",
	Son = "FondHangar",
}
return c
