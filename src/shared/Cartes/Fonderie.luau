--!strict
-- La fonderie : là où les robots sont coulés. Une nef géante, de nuit, éclairée par le métal en fusion. Au fond, le haut fourneau ;
-- au centre, le moule d'un robot que remplit une poche pendue au pont roulant ; deux terrasses de chaque côté, avec leurs marteaux-pilons.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE, BRAISE = Plan.Sombre, Plan.Orange, Plan.Braise
local LARGE, LONG = 128, 96 -- demi-côtés : le pied des murs
local MUR = 24 -- hauteur des murs ; les pilotes sont juste au-dessus
local METAL = Color3.fromRGB(255, 120, 34)
local COULE = Color3.fromRGB(255, 150, 50) -- métal qui tombe : plus chaud
local FOSSE = 44 -- les deux rivières de métal, à cette distance du milieu

local c = Plan.carte("Fonderie", "LA FONDERIE", "La lave brûle : passe par les ponts", V(-3000, 0, 0), { Min = Vector2.new(-LARGE + 2.2, -LONG + 2.2), Max = Vector2.new(LARGE - 2.2, LONG - 2.2) }, 176, 112)

-- Sol : de grandes dalles, et entre elles de vraies fosses où coule le métal.
local DALLE, CENTRE = Color3.fromRGB(134, 134, 142), Color3.fromRGB(118, 118, 126)
for _, x in { -1, 1 } do
	Plan.bloc(c, V(104, 4, 240), C(x * 100, -2, 0), "Grille", DALLE)
	Plan.bloc(c, V(36, 4, 240), C(x * 22, -2, 0), "Pont", CENTRE)
end
Plan.bloc(c, V(8, 4, 144), C(0, -2, 48), "Pont", CENTRE)
Plan.bloc(c, V(8, 4, 40), C(0, -2, -102), "Pont", CENTRE)

-- Fosse : le métal affleure, entre deux rebords. On s'y enfonce jusqu'aux chevilles, et il brûle ; les ponts passent par-dessus.
-- `ponts` : milieu et largeur de chacun, le long de la fosse.
local PONT = Color3.fromRGB(150, 153, 162)
local function fosse(cadre: CFrame, large: number, long: number, ponts: { { number } })
	Plan.canal(c, cadre * C(0, -0.42, 0), large, long, METAL, 3)
	Plan.bloc(c, V(large, 0.6, long), cadre * C(0, -1.2, 0), "Blindage", SOMBRE).Contour = true
	for _, x in { -1, 1 } do
		Plan.bloc(c, V(1.2, 0.7, long), cadre * C(x * (large / 2 + 0.4), -0.1, 0), "Blindage", SOMBRE, true)
	end
	local debut = -long / 2
	for i = 1, #ponts + 1 do
		local pont = ponts[i]
		local fin = if pont then pont[1] - pont[2] / 2 else long / 2
		if fin - debut > 1 then
			table.insert(c.Laves, { Cadre = cadre * C(0, -0.42, (debut + fin) / 2), Large = large - 0.6, Long = fin - debut })
		end
		if pont then
			-- Un tablier d'acier plein, bordé de lumière : on voit de loin où passer.
			Plan.bloc(c, V(large + 2.4, 0.9, pont[2]), cadre * C(0, -0.45, pont[1]), "Pont", PONT)
			for _, z in { -1, 1 } do
				Plan.bloc(c, V(large + 2.4, 0.5, 0.7), cadre * C(0, -0.12, pont[1] + z * (pont[2] / 2 - 0.35)), "Blindage", SOMBRE, true)
				Plan.bloc(c, V(large + 1.4, 0.5, 0.22), cadre * C(0, -0.09, pont[1] + z * (pont[2] / 2 - 1.1)), "Neon", ORANGE, true)
				for _, x in { -1, 1 } do
					Plan.bloc(c, V(0.8, 0.9, 0.8), cadre * C(x * (large / 2 + 0.7), 0.35, pont[1] + z * (pont[2] / 2 + 0.2)), "Blindage", SOMBRE, true)
				end
			end
			debut = pont[1] + pont[2] / 2
		end
	end
end
for _, x in { -1, 1 } do
	fosse(C(x * FOSSE, 0, 0), 8, 192, { { -68, 12 }, { -15, 12 }, { 21, 12 }, { 60, 12 } })
end
-- Devant le haut fourneau, la fosse du milieu : à découvert à sa bouche, puis sous un tablier.
fosse(C(0, 0, -53), 8, 58, { { 7, 44 } })

-- Terrasses : une marche, puis une autre, bordées de blindage et de lumière.
for _, x in { -1, 1 } do
	Plan.bloc(c, V(26, 2.4, 152), C(x * 85, 1.2, 0), "Pont", Color3.fromRGB(132, 134, 142))
	Plan.bloc(c, V(40, 4.8, 200), C(x * 116, 2.4, 0), "Pont", Color3.fromRGB(142, 144, 152))
	Plan.bloc(c, V(0.4, 0.5, 152), C(x * 71.9, 1.7, 0), "Neon", ORANGE, true)
	Plan.bloc(c, V(0.4, 0.5, 192), C(x * 95.9, 4.1, 0), "Neon", ORANGE, true)
	for i = -4, 4 do
		Plan.bloc(c, V(1.2, 2.2, 3), C(x * 71.9, 1.15, i * 18), "Blindage", SOMBRE, true)
		Plan.bloc(c, V(1.2, 2.2, 3), C(x * 95.9, 3.6, i * 22), "Blindage", SOMBRE, true)
	end
end

-- Murs : travées de 32, verrières rougeoyantes. Au-dessus, le balcon des pilotes puis le haut de la nef.
local function mur(cadre: CFrame, n: number, e: number) -- e : décalage, les coins se recouvrent sans scintiller
	for i = 1, n do
		local x = (i - (n + 1) / 2) * 32
		Plan.piece(c, "Arcade", cadre * C(x, 0, 0), nil, { Lueur = BRAISE })
		Plan.piece(c, "Rambarde", cadre * C(x - 8, MUR + 0.2, 1.6), V(2, 1, 1))
		Plan.piece(c, "Rambarde", cadre * C(x + 8, MUR + 0.2, 1.6), V(2, 1, 1))
		-- Contreforts du haut, un par pilier.
		Plan.bloc(c, V(5, 62, 3), cadre * C(x + 16, 55, 15.5), "Blindage", SOMBRE, true)
	end
	Plan.barriere(c, V(n * 32 + 4, 46, 1), cadre * C(0, MUR + 23, 0))
	Plan.bloc(c, V(n * 32 + 34, 1, 17), cadre * C(0, MUR - 0.3 - e, 9.4), "Pont", Color3.fromRGB(100, 104, 114))
	Plan.bloc(c, V(n * 32 + 38, 88, 3), cadre * C(0, 44 - e, 18.5), "Blindage", Color3.fromRGB(116, 110, 120))
	Plan.bloc(c, V(n * 32 + 34, 0.7, 0.7), cadre * C(0, 48, 16.8), "Neon", BRAISE, true)
end
local NORD, SUD = C(0, 0, -LONG) * A(0, math.pi, 0), C(0, 0, LONG)
local EST, OUEST = C(LARGE, 0, 0) * A(0, math.pi / 2, 0), C(-LARGE, 0, 0) * A(0, -math.pi / 2, 0)
mur(NORD, 8, 0)
mur(SUD, 8, 0)
mur(EST, 6, 0.04)
mur(OUEST, 6, 0.04)

-- Le haut fourneau : sa bouche nourrit la fosse du milieu. Deux tours de chauffe de chaque côté, reliées par de grosses conduites.
Plan.piece(c, "Fourneau", C(0, 0, -LONG - 1) * A(0, math.pi, 0), 1.2, { Lueur = METAL })
Plan.canal(c, C(0, 1.1, -74), 7.6, 9, COULE, 3)
Plan.lampe(c, V(0, 10, -66), BRAISE, 60, 6)
table.insert(c.Gerbes, { Place = V(0, 4, -74), Large = 7, Force = 0.6 })
for _, x in { -1, 1 } do
	Plan.piece(c, "Cowper", C(x * 34, 0, -LONG + 4) * A(0, math.pi, 0), nil, { Lueur = BRAISE })
	Plan.piece(c, "Cowper", C(x * 56, 0, -LONG + 1) * A(0, math.pi, 0), V(1.1, 1.2, 1.1), { Lueur = BRAISE })
	Plan.piece(c, "Conduit", C(x * 45, 58, -LONG + 2), V(1.1, 1.1, 1.1), { Leger = true })
	Plan.piece(c, "Conduit", C(x * 21, 50, -LONG + 3) * A(0, 0, rad(x * -14)), V(0.9, 1, 1), { Leger = true })
end

-- Au centre : le moule d'un robot. La poche verse dans sa cuve, pendue au pont roulant.
Plan.piece(c, "Moule", C(0, 0, 0), nil, { Lueur = METAL })
Plan.piece(c, "Poche", C(0, 20, 0), 1.15, { Lueur = METAL })
Plan.chute(c, V(0, 20, 0), 6.6, 2.3, COULE)
Plan.lampe(c, V(0, 13, 0), BRAISE, 60, 5)
for _, x in { -1, 1 } do
	Plan.cylindre(c, 0.7, 16, C(x * 4.1, 61, 0), "Blindage", SOMBRE, true)
end
Plan.bloc(c, V(16, 6, 22), C(0, 72, 0), "Blindage", SOMBRE, true)
Plan.bloc(c, V(16.4, 1, 22.4), C(0, 70.4, 0), "Neon", ORANGE, true)
for _, z in { -9, 9 } do
	for i = -1.5, 1.5 do
		Plan.piece(c, "Poutre", C(i * 72, 66, z), V(2.25, 1.8, 1.6), { Leger = true })
	end
end

-- La charpente : quatre fermes, et un toit ouvert au milieu par où entre la nuit.
for _, z in { -84, -46, 46, 84 } do
	for i = -1.5, 1.5 do
		Plan.piece(c, "Poutre", C(i * 72, 80, z), V(2.25, 1.8, 1.4), { Leger = true })
	end
end
for _, x in { -1, 1 } do
	Plan.bloc(c, V(112, 1.6, 236), C(x * 98, 93, 0) * A(0, 0, rad(x * -7)), "Tole", Color3.fromRGB(128, 116, 114), true)
	Plan.bloc(c, V(2.4, 3, 236), C(x * 42, 99, 0), "Blindage", SOMBRE, true)
end
for _, p in { { -58, 40, 22 }, { 62, 46, -30 }, { -24, 44, 62 }, { 30, 50, 52 }, { -76, 48, -52 }, { 84, 42, 58 } } do
	Plan.piece(c, "Chaine", C(p[1], p[2], p[3]) * A(0, p[1], 0), V(1.6, 1.5, 1.6), { Leger = true })
end

-- À couvert, tout en grand. Tout est symétrique : personne n'a le meilleur côté.
for _, x in { -1, 1 } do
	-- La nef : roues dentées à demi enterrées, lingots qui refroidissent, creusets et cuves.
	Plan.piece(c, "Rouage", C(x * 27, 1.5, 39) * A(0, rad(x * 58), 0) * A(0, 0, rad(7)), 1.3, { Lueur = BRAISE })
	Plan.piece(c, "Lingots", C(x * 23, 0, -44) * A(0, rad(x * 24), 0), 1.35, { Lueur = METAL })
	Plan.piece(c, "Creuset", C(x * 61, 0, -36) * A(0, rad(x * 70), 0), 1.6, { Lueur = METAL })
	Plan.piece(c, "Citerne", C(x * 60, 0, 40) * A(0, x, 0), V(1.7, 1.75, 1.7), { Lueur = BRAISE })
	Plan.piece(c, "Barriere", C(x * 57, 0, 2) * A(0, rad(x * -80), 0), 1.45, { Lueur = BRAISE })
	Plan.piece(c, "Lingots", C(x * 61, 0, 76) * A(0, rad(x * -18), 0), 1.35, { Lueur = METAL })
	Plan.piece(c, "Conteneur", C(x * 24, 0, 77) * A(0, rad(x * 62), 0), 1.35, { Teinte = Color3.fromRGB(255, 190, 150), Lueur = BRAISE })
	-- Première terrasse.
	Plan.piece(c, "Barriere", C(x * 84, 2.4, 33) * A(0, rad(x * 82), 0), 1.45, { Lueur = BRAISE })
	Plan.piece(c, "Caisse", C(x * 82, 2.4, -20) * A(0, x * 0.4, 0), 1.6)
	Plan.piece(c, "Caisse", C(x * 84, 2.4, -62) * A(0, x * 0.2, 0), 1.6)
	-- Seconde terrasse : le marteau-pilon frappe un lingot rouge.
	local pilon = C(x * 116, 4.8, 0) * A(0, x * math.pi / 2, 0)
	Plan.piece(c, "Pilon", pilon, V(1.15, 1.1, 1.15), { Lueur = BRAISE })
	Plan.bloc(c, V(3, 1.6, 6), pilon * C(0, 7.6, 0), "Neon", METAL, true)
	Plan.piece(c, "Masse", pilon * C(0, 8.4, 0), 1.1, { Leger = true, Anime = "Frappe" })
	table.insert(c.Gerbes, { Place = (pilon * C(0, 8.4, 0)).Position, Large = 5, Force = 1, Coup = true })
	Plan.lampe(c, V(x * 104, 13, 0), BRAISE, 48, 3.4)
	Plan.piece(c, "Barriere", C(x * 106, 4.8, 42) * A(0, math.pi / 2, 0), 1.45, { Lueur = BRAISE })
	Plan.piece(c, "Barriere", C(x * 106, 4.8, -42) * A(0, math.pi / 2, 0), 1.45, { Lueur = BRAISE })
	Plan.piece(c, "Citerne", C(x * 116, 4.8, 84) * A(0, x * 2, 0), V(1.7, 1.75, 1.7), { Lueur = BRAISE })
	Plan.piece(c, "Citerne", C(x * 116, 4.8, -84) * A(0, x * 4, 0), V(1.7, 1.75, 1.7), { Lueur = BRAISE })
	-- Lumière des fosses, et la nuit qui tombe du toit.
	Plan.lampe(c, V(x * FOSSE, 7, 52), BRAISE, 58, 3.4)
	Plan.lampe(c, V(x * FOSSE, 7, -50), BRAISE, 58, 3.4)
	-- Lueur qui monte vers la charpente.
	Plan.lampe(c, V(x * 78, 50, -58), BRAISE, 60, 2.4)
	Plan.lampe(c, V(x * 78, 50, 58), BRAISE, 60, 2.4)
	Plan.lampe(c, V(x * 74, 56, 0), Plan.Froid, 60, 4, { Vers = V(x * 66, 0, 0), Angle = 120, Ombre = x > 0 })
	-- Au-dessus du balcon : deux roues géantes qui s'entraînent, et la conduite de vapeur.
	local cote = if x > 0 then EST else OUEST
	for k, z in { -16.9, 16.9 } do
		Plan.piece(c, "Rouage", cote * C(z, 54, 13) * A(0, 0, rad(if k == 1 then 0 else 11.25)), 1.8, { Leger = true, Anime = if k == 1 then "Engrenage" else "Contraire", Lueur = BRAISE })
	end
	for _, z in { -64, 64 } do
		Plan.piece(c, "Conduit", cote * C(z, 40, 11), 1.7, { Leger = true })
		Plan.piece(c, "Turbine", cote * C(z, 62, 14.5), 2.4, { Leger = true, Lueur = BRAISE })
		Plan.piece(c, "Helice", cote * C(z, 71 + 0.6, 14.5), 2.4, { Leger = true, Anime = "Tourne", Lueur = BRAISE })
	end
end
Plan.piece(c, "Barriere", C(0, 0, 52), 1.45, { Lueur = BRAISE })

-- Au-dessus de l'entrée : un robot géant en cours de montage au bout de deux bras.
Plan.piece(c, "Plateforme", C(0, MUR + 0.2, LONG + 9), V(1.6, 3.2, 0.7), { Leger = true, Lueur = BRAISE })
Plan.robot(c, C(0, MUR + 7.8, LONG + 9), 3, { Pattes = "90999909", Rayon = 2.4 })
Plan.piece(c, "Bras", C(-27, MUR + 0.2, LONG + 9) * A(0, rad(-90), 0), 2.6, { Leger = true, Anime = "Balance" })
Plan.piece(c, "Bras", C(27, MUR + 0.2, LONG + 9) * A(0, rad(90), 0), 2.6, { Leger = true, Anime = "Balance" })
Plan.lampe(c, V(0, 56, 78), Plan.Chaud, 60, 2.4, { Vers = V(0, 40, LONG + 9), Angle = 100 })

for _, x in { -1, 1 } do
	table.insert(c.Departs, Plan.versCentre(V(x * 108, 4.8, 64)))
	table.insert(c.Departs, Plan.versCentre(V(x * 108, 4.8, -64)))
	Plan.lampe(c, V(x * FOSSE, 4, 0), METAL, 34, 1.6)
	table.insert(c.Pilotes, C(x * (LARGE + 6), MUR + 0.2, 0) * A(0, x * math.pi / 2, 0))
	table.insert(c.Pilotes, C(x * 62, MUR + 0.2, LONG + 6))
	table.insert(c.Pilotes, C(x * 82, MUR + 0.2, -LONG - 6) * A(0, math.pi, 0))
end
table.insert(c.Departs, C(0, 0, 66))
table.insert(c.Departs, C(0, 0, -56) * A(0, math.pi, 0))
for _, p in {
	{ 14, 2.4, 0 }, { -14, 2.4, 0 }, { 0, 0, -36 }, { 30, 0, 60 }, { -30, 0, 60 }, { 84, 2.4, 6 }, { -84, 2.4, 6 }, { 84, 2.4, -42 }, { -84, 2.4, -42 },
	{ 104, 4.8, 24 }, { -104, 4.8, 24 }, { 38, 0, -68 }, { -38, 0, -68 },
} do
	table.insert(c.Largages, V(p[1], p[2], p[3]))
end
c.Zone = V(14, 0, -14)

c.Ambiance = {
	Echo = "Hangar",
	Heure = 21.5,
	Latitude = 20,
	Force = 1.1,
	Ambiant = Color3.fromRGB(116, 98, 108),
	Dehors = Color3.fromRGB(128, 112, 124),
	Soleil = Color3.fromRGB(0, 0, 0),
	Exposition = 0.35,
	Air = { Densite = 0.3, Decalage = 0, Couleur = Color3.fromRGB(120, 78, 66), Fond = Color3.fromRGB(110, 44, 20), Eclat = 0, Brume = 1.5 },
	Teinte = { Contraste = 0.14, Saturation = 0.1, Couleur = Color3.fromRGB(255, 244, 236) },
	Eclat = 0.6,
	Poussiere = "Braises",
	Son = "FondFonderie",
}
return Plan.agrandir(c, 2, 2, 4.8) -- les terrasses gardent leurs marches
