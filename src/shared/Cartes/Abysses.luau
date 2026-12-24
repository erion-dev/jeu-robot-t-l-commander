--!strict
-- Les abysses : le fond de l'océan autour d'un sous-marin brisé en deux. Le public regarde depuis un tunnel de verre, une baleine
-- mécanique tourne au-dessus, et sous l'eau on retombe lentement.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local RAYON = 118
local PANS = 36
local SURFACE = 96
local LAGON, CYAN = Color3.fromRGB(70, 225, 235), Color3.fromRGB(120, 235, 255)
local CORAIL, ROSE, VIOLET, OR = Color3.fromRGB(255, 112, 74), Color3.fromRGB(255, 120, 165), Color3.fromRGB(168, 128, 255), Color3.fromRGB(255, 196, 92)
local ALGUE = Color3.fromRGB(96, 168, 96)
local PIERRE = Color3.fromRGB(196, 206, 214)

local c = Plan.carte("Abysses", "LES ABYSSES", "Sous l'eau, on saute trois fois plus haut", V(3000, 0, 3000), { Rayon = RAYON - 0.2 }, RAYON + 13, 104)
c.Eau = true

Plan.bloc(c, V(640, 4, 640), C(0, -2, 0), "Sable", Color3.fromRGB(150, 156, 150))
-- La surface, très haut, et l'eau sombre au loin.
Plan.bloc(c, V(700, 1, 700), C(0, SURFACE, 0), "Neon", Color3.fromRGB(96, 196, 214), true).Verre = 0.25
for i = 0, 11 do
	Plan.bloc(c, V(190, SURFACE + 6, 4), A(0, rad(i * 30), 0) * C(0, SURFACE / 2, 318), "Neon", Color3.fromRGB(10, 52, 72), true)
end

-- Enceinte : le mur de la station, puis le tunnel de verre du public, posé sur des roches.
for i = 0, PANS - 1 do
	local pan = A(0, rad(i * 360 / PANS), 0)
	local e = i % 2 * 0.04
	Plan.piece(c, "Mur", pan * C(0, 0, RAYON + 1.2), V(1.32, 1, 1), { Lueur = LAGON, Teinte = Color3.fromRGB(178, 204, 214) })
	Plan.barriere(c, V(22, 48, 1), pan * C(0, 36, RAYON + 0.6))
	Plan.bloc(c, V(26, 1, 15), pan * C(0, 11.5 - e, RAYON + 9), "Grille", Color3.fromRGB(126, 140, 148))
	Plan.bloc(c, V(26, 11, 13), pan * C(0, 5.4 - e, RAYON + 9.4), "Blindage", SOMBRE, true)
	-- Vitres : devant, au-dessus, derrière.
	for _, x in { { 4.6, 1.3, -6 }, { 11.6, 4.4, 52 }, { 14.2, 9, 90 }, { 11.6, 13.6, 128 }, { 4.6, 16.7, 186 } } do
		local vitre = Plan.bloc(c, V(22.6, if math.abs(x[2] - 9) > 7 then 8.4 else 6, 0.25), pan * C(0, 12 + x[1], RAYON + x[2]) * A(rad(x[3]), 0, 0), "SmoothPlastic", CYAN, true)
		vitre.Verre, vitre.Reflet = 0.88, 0.05
	end
	Plan.piece(c, "Arceau", pan * A(0, rad(180 / PANS), 0) * C(0, 12, RAYON + 9.8) , V(1, 1.42, 1), { Lueur = LAGON })
	if i % 3 == 0 then
		Plan.bloc(c, V(6, 0.3, 0.6), pan * C(0, 12.2, RAYON + 3), "Neon", LAGON, true)
	end
	-- Le relief derrière.
	local h = (i * 7) % 5
	Plan.piece(c, "Roche", pan * C(h * 2 - 4, -1, RAYON + 24 + h * 3) * A(0, i * 1.7, 0), V(2.3 + h * 0.2, 1.5 + h * 0.5, 2), { Teinte = PIERRE, Leger = true })
	if i % 4 == 1 then
		Plan.piece(c, "Aiguille", pan * C(6, -1, RAYON + 52) * A(0, i, 0), V(1.9, 1.5 + h * 0.2, 1.9), { Teinte = PIERRE, Lueur = CORAIL, Leger = true })
	end
end

-- Le sous-marin, cassé en deux : on passe par la brèche.
local epave = A(0, rad(28), 0)
Plan.piece(c, "Proue", epave * C(2, -1.3, -10) * A(0, rad(7), rad(-7)), nil, { Lueur = OR })
Plan.piece(c, "Poupe", epave * C(-3, -1.8, 10) * A(0, rad(-6), rad(9)), nil, { Lueur = OR })
Plan.lampe(c, (epave * C(0, 9, 0)).Position, ORANGE, 34, 2.4)
for i, p in { { 3, -5, 9, 5, 20 }, { -7, 4, 5, 8, -30 }, { 8, 6, 6, 4, 62 }, { -4, -9, 4, 6, 100 } } do
	Plan.bloc(c, V(p[3], 0.5, p[4]), epave * C(p[1], -0.15 + i * 0.02, p[2]) * A(rad(i * 3 - 6), rad(p[5]), rad(4 - i * 2)), "Blindage", Plan.Acier, true)
end

-- Coraux et algues au pied d'un abri.
local function jardin(x: number, z: number, r: number, n: number, graine: number)
	for i = 1, n do
		local a = graine + i * 2.4
		local d = r * (0.82 + 0.3 * ((i * 0.618 + graine) % 1))
		local cadre = C(x + math.sin(a) * d, -0.15, z + math.cos(a) * d) * A(0, a * 3, 0)
		local k = 0.62 + 0.5 * ((i * 0.37 + graine * 0.7) % 1)
		local quoi = (i + math.floor(graine * 10)) % 5
		if quoi <= 1 then
			Plan.piece(c, "Corail", cadre, k * 0.8, { Teinte = if quoi == 0 then CORAIL else ROSE, Lueur = if quoi == 0 then OR else CYAN })
		elseif quoi == 2 then
			Plan.piece(c, "Eventail", cadre, k, { Teinte = VIOLET, Lueur = CYAN })
		else
			Plan.piece(c, "Algue", cadre, V(1, 0.7 + k * 0.5, 1), { Teinte = ALGUE, Lueur = LAGON, Anime = "Onde" })
		end
	end
end
-- Forêt d'algues : on s'y cache, on la traverse.
local function foret(x: number, z: number, n: number, graine: number)
	for i = 1, n do
		local a, d = i * 2.4 + graine, 3.4 * math.sqrt(i)
		Plan.piece(c, "Algue", C(x + math.sin(a) * d, -0.2, z + math.cos(a) * d) * A(0, a * 2, 0), V(1.15, 0.66 + 0.34 * ((i * 0.618) % 1), 1.15), { Teinte = ALGUE, Lueur = LAGON, Anime = "Onde" })
	end
end

for _, s in { 1, -1 } do -- la même chose des deux côtés, retournée
	local tour = if s > 0 then 0 else math.pi
	-- Modules de la station, reliés par un gros tuyau.
	Plan.piece(c, "Module", C(s * 62, -0.4, s * 24) * A(0, tour, 0), nil, { Lueur = OR })
	Plan.piece(c, "Module", C(s * 84, -0.4, s * 45) * A(0, tour + 0.4, 0), 0.86, { Lueur = OR })
	Plan.bloc(c, V(6, 6, 16), C(s * 73.5, 5.4, s * 34.8) * A(0, rad(46), 0), "Blindage", Plan.Acier)
	Plan.lampe(c, V(s * 66, 13, s * 40), OR, 30, 1.6)
	jardin(s * 62, s * 24, 10.4, 5, 0.3 + s * 0.1)
	-- Roches : hautes, on tourne autour.
	for i, p in { { 26, 62, 1.7 }, { 38, 71, 1.25 }, { -8, 84, 1.5 }, { 90, -14, 1.6 }, { 58, -30, 1.35 }, { 70, -72, 1.6 }, { 22, -72, 1.15 } } do
		Plan.piece(c, "Roche", C(s * p[1], -0.5, s * p[2]) * A(0, i * 1.3 + tour, 0), V(p[3], 1.15 + p[3] * 0.25, p[3]), { Teinte = PIERRE })
		jardin(s * p[1], s * p[2], p[3] * 6.3, 5, i * 0.7 + s * 0.2)
	end
	-- Cheminées qui fument.
	Plan.piece(c, "Aiguille", C(s * 42, -0.4, s * -52) * A(0, 1 + tour, 0), nil, { Teinte = PIERRE, Lueur = CORAIL })
	table.insert(c.Gerbes, { Place = V(s * 42, 29, s * -52), Large = 2.4, Force = 1, Bulles = true })
	Plan.lampe(c, V(s * 42, 31, s * -52), CORAIL, 30, 1.4)
	jardin(s * 42, s * -52, 8.4, 6, 2 + s * 0.3)
	-- Murets de la station, caisses échouées.
	Plan.piece(c, "Barriere", C(s * 34, 0, s * 32) * A(0, rad(-34), 0), 1.2, { Lueur = LAGON })
	Plan.piece(c, "Barriere", C(s * 34, 0, s * -18) * A(0, rad(58), 0), 1.2, { Lueur = LAGON })
	Plan.piece(c, "Barriere", C(s * 94, 0, s * 14) * A(0, rad(84), 0), 1.2, { Lueur = LAGON })
	Plan.piece(c, "Caisse", C(s * 52, 0, s * 47) * A(0, 0.4, 0), 1.2)
	Plan.piece(c, "Caisse", C(s * 77, 0, s * -44) * A(0, 0.9, 0), 1.2)
	Plan.piece(c, "Conteneur", C(s * 6, -0.8, s * 56) * A(0, rad(70), rad(3)), 1.2, { Teinte = Color3.fromRGB(150, 206, 210) })
	foret(s * -34, s * 84, 9, 0.4)
	foret(s * 92, s * -44, 8, 1.7)
	foret(s * 26, s * 100, 6, 2.6)
	-- Méduses entre deux eaux.
	for i, p in { { 40, 22, 6 }, { 74, 27, -12 }, { 14, 30, 72 }, { 88, 21, 66 }, { 60, 34, -84 } } do
		Plan.piece(c, "Meduse", C(s * p[1], p[2], s * p[3]) * A(0, i, 0), 0.7 + i % 3 * 0.18, { Teinte = if i % 2 == 0 then VIOLET else ROSE, Lueur = if i % 2 == 0 then CYAN else Color3.fromRGB(255, 150, 200), Anime = "Meduse", Leger = true })
	end
	-- Un géant noyé, assis derrière le tunnel.
	Plan.robot(c, C(s * -40, -2, s * 172) * A(0, tour + rad(8), 0), 4.2, { Baisse = 1.9, Penche = A(rad(7), 0, rad(-7)), Rayon = 5.4, Site = -0.3, Tete = A(rad(-14), rad(12), 0) })
	table.insert(c.Departs, Plan.versCentre(V(s * 64, 0, s * 78)))
	table.insert(c.Departs, Plan.versCentre(V(s * 101, 0, s * -4)))
	table.insert(c.Departs, Plan.versCentre(V(s * 48, 0, s * -88)))
	for _, p in { { 42, 6 }, { -4, 36 }, { 60, 62 }, { 78, 4 }, { 52, -70 }, { 24, -40 }, { 82, -58 } } do
		table.insert(c.Largages, V(s * p[1], 0, s * p[2]))
	end
end
table.insert(c.Largages, V(0, 0, 0))
c.Zone = V(4, 0, -2)

-- Bancs de poissons mécaniques, et la baleine qui fait le tour. Une pièce « Ronde » tourne autour du centre, le nez en avant.
for b, x in { { 44, 25, 7 }, { 78, 32, 9 }, { 98, 20, 6 } } do
	for i = 1, x[3] do
		local a = b * 2.1 + i * 0.085 + (i % 3) * 0.02
		Plan.piece(c, "Poisson", A(0, a, 0) * C(x[1] + (i * 1.7) % 5 - 2, x[2] + (i * 2.3) % 4, 0), 0.85 + i % 3 * 0.2, { Lueur = LAGON, Anime = "Ronde", Leger = true })
	end
end
local baleine = C(88, 58, 0) * A(0, 0, rad(-9))
Plan.piece(c, "Baleine", baleine, 1.15, { Lueur = CYAN, Anime = "Ronde", Leger = true })
Plan.piece(c, "Caudale", baleine * C(0, 1.2, 26.4 * 1.15), 1.15, { Lueur = CYAN, Anime = "Queue", Leger = true })

for i = 0, 7 do
	table.insert(c.Pilotes, A(0, rad(i * 45 + 10), 0) * C(0, 12, RAYON + 7))
end

c.Sol = "Eau"
c.Ambiance = {
	Echo = "UnderWater",
	Heure = 12.6,
	Latitude = 14,
	Force = 1.7,
	Ambiant = Color3.fromRGB(58, 104, 118),
	Dehors = Color3.fromRGB(70, 124, 138),
	Soleil = Color3.fromRGB(110, 214, 226),
	Exposition = 0.1,
	Air = { Densite = 0.5, Decalage = 0, Couleur = Color3.fromRGB(34, 128, 150), Fond = Color3.fromRGB(8, 52, 74), Eclat = 0, Brume = 2.6 },
	Teinte = { Contraste = 0.14, Saturation = 0.06, Couleur = Color3.fromRGB(222, 250, 255) },
	Eclat = 0.8,
	Poussiere = "Bulles",
	Rais = 11, -- rayons de lumière qui descendent de la surface
	Son = "FondAbysses",
}
return Plan.agrandir(c, 2)
