--!strict
-- La plateforme : un puits en pleine mer, la nuit, dans l'orage. La foudre cherche tout ce qui est en métal ; elle prévient d'un cercle au
-- sol. Tout autour il n'y a que l'eau, et une autre plateforme, au loin.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE, ACIER = Plan.Sombre, Plan.Orange, Plan.Acier
local LARGE, LONG = 118, 88 -- demi-côtés du pont
local MER = -34
local MOUILLE, PLAQUE = Color3.fromRGB(96, 102, 110), Color3.fromRGB(122, 128, 136)
local JAUNE, BLANC = Color3.fromRGB(236, 180, 50), Color3.fromRGB(226, 232, 236)
local CHAUD, ECLAIR, ROUGE = Color3.fromRGB(255, 206, 140), Color3.fromRGB(150, 200, 255), Color3.fromRGB(255, 60, 40)

local c = Plan.carte("Tempete", "LA PLATEFORME", "La foudre tombe : quitte vite les cercles", V(6000, 0, 3000), { Min = Vector2.new(-LARGE + 0.4, -LONG + 0.4), Max = Vector2.new(LARGE - 0.4, LONG - 0.4) }, 150, 108)
c.Foudre = { Toutes = 8 }
c.Mer = { Y = MER, Cote = 1600 }
c.Ciel = "Orage"

-- Le pont : de grandes plaques qui luisent sous la pluie, des caillebotis, les lignes de danger au bord.
Plan.bloc(c, V(LARGE * 2, 4, LONG * 2), C(0, -2, 0), "Pont", MOUILLE).Reflet = 0.12
Plan.bloc(c, V(LARGE * 2 + 6, 3, LONG * 2 + 6), C(0, -2.4, 0), "Blindage", SOMBRE)
Plan.bloc(c, V(LARGE * 2 - 30, 6, LONG * 2 - 30), C(0, -7, 0), "Blindage", SOMBRE, true)
for i, p in { { -72, 44, 40, 34 }, { 74, -44, 40, 34 }, { -74, -42, 36, 30 }, { 70, 46, 44, 30 }, { 0, 62, 34, 26 }, { 0, -62, 34, 26 } } do
	Plan.bloc(c, V(p[3], 0.3, p[4]), C(p[1], -0.06 - i * 0.002, p[2]), "Grille", PLAQUE, true)
	Plan.bloc(c, V(p[3] + 1.4, 0.3, p[4] + 1.4), C(p[1], -0.09 - i * 0.002, p[2]), "SmoothPlastic", SOMBRE, true)
end
for _, s in { -1, 1 } do
	Plan.bloc(c, V(LARGE * 2 - 12, 0.3, 0.9), C(0, -0.05, s * (LONG - 5)), "SmoothPlastic", JAUNE, true)
	Plan.bloc(c, V(0.9, 0.3, LONG * 2 - 12), C(s * (LARGE - 5), -0.052, 0), "SmoothPlastic", JAUNE, true)
	-- Les flaques.
	for i, p in { { 34, 28, 13 }, { 88, 12, 16 }, { 52, 72, 11 }, { -30, 70, 15 }, { 96, -66, 12 }, { -44, 22, 10 } } do
		local f = Plan.cylindre(c, p[3], 0.3, C(s * p[1], -0.04 - i * 0.002, s * p[2]) * A(0, i, 0), "SmoothPlastic", Color3.fromRGB(52, 60, 72), true)
		f.Reflet, f.Verre = 0.4, 0.35
	end
end

-- Le bord : un garde-corps, et rien derrière. Des feux de position aux angles.
local function bord(cadre: CFrame, long: number, nb: number)
	Plan.barriere(c, V(long + 6, 60, 3.4), cadre * C(0, 30, 1.2))
	Plan.bloc(c, V(long + 2, 1.5, 1.4), cadre * C(0, 0.75, 0.2), "Blindage", ORANGE)
	for i = 1, nb do
		local x = (i - (nb + 1) / 2) * long / nb
		Plan.piece(c, "Rambarde", cadre * C(x, 1.4, 0.2), V(long / nb / 8, 1.25, 3))
		if i % 3 == 2 then
			Plan.bloc(c, V(1, 1, 1), cadre * C(x + long / nb / 2, 6.4, 0.2), "Neon", CHAUD, true)
		end
	end
end
bord(C(0, 0, -LONG) * A(0, math.pi, 0), LARGE * 2, 15)
bord(C(0, 0, LONG), LARGE * 2, 15)
bord(C(LARGE, 0, 0) * A(0, math.pi / 2, 0), LONG * 2, 11)
bord(C(-LARGE, 0, 0) * A(0, -math.pi / 2, 0), LONG * 2, 11)
for _, x in { -1, 1 } do
	for _, z in { -1, 1 } do
		-- Les jambes de la plateforme plongent dans l'eau.
		Plan.cylindre(c, 17, 44, C(x * (LARGE - 26), -27, z * (LONG - 24)), "Blindage", ORANGE, true)
		Plan.cylindre(c, 19, 3, C(x * (LARGE - 26), -14, z * (LONG - 24)), "Blindage", SOMBRE, true)
		Plan.cylindre(c, 1.6, 12, C(x * (LARGE - 1), 6, z * (LONG - 1)), "Blindage", SOMBRE, true)
		Plan.bloc(c, V(2, 1.6, 2), C(x * (LARGE - 1), 12.6, z * (LONG - 1)), "Neon", ROUGE, true)
	end
	Plan.bloc(c, V(5, 5, LONG * 2 - 50), C(x * (LARGE - 26), -22, 0) * A(rad(5 * x), 0, 0), "Blindage", ACIER, true)
	-- Une passerelle court le long du pont, au-dessus de l'eau : c'est de là qu'on regarde.
	local s = x
	local tour = if s > 0 then 0 else math.pi
	Plan.bloc(c, V(150, 1, 13), C(0, 19.4, s * (LONG + 10)), "Grille", PLAQUE)
	for i = -2, 2 do
		Plan.bloc(c, V(2, 30, 2), C(i * 34, 4, s * (LONG + 13)), "Blindage", ORANGE, true)
	end
	for i = -4, 4 do
		Plan.piece(c, "Rambarde", C(i * 16, 19.9, s * (LONG + 4.4)), V(2, 1, 1))
	end
	for _, p in { -56, 0, 56 } do
		table.insert(c.Pilotes, C(p, 19.9, s * (LONG + 9)) * A(0, tour, 0))
	end
end

-- Au centre, l'héliport.
Plan.piece(c, "Heliport", C(0, 0, 0) * A(0, rad(22.5), 0), 1, { Lueur = CHAUD })
Plan.cylindre(c, 25, 0.3, C(0, 2.36, 0), "SmoothPlastic", JAUNE, true)
Plan.cylindre(c, 22.6, 0.3, C(0, 2.38, 0), "Pont", SOMBRE, true)
for _, x in { -4.4, 4.4 } do
	Plan.bloc(c, V(2, 0.3, 13), C(x, 2.4, 0), "SmoothPlastic", BLANC, true)
end
Plan.bloc(c, V(7, 0.3, 2), C(0, 2.4, 0), "SmoothPlastic", BLANC, true)
Plan.lampe(c, V(0, 9, 0), CHAUD, 40, 1.4)

-- La tour de forage, à l'ouest : on se bat entre ses pieds. En face, le quartier des équipages.
Plan.piece(c, "Derrick", C(-72, 0, 0), 1.2, { Lueur = CHAUD })
Plan.lampe(c, V(-72, 13, 0), CHAUD, 44, 2.4)
Plan.lampe(c, V(-72, 62, 0), Plan.Froid, 70, 2, { Vers = V(-40, 0, 0), Angle = 80 })
Plan.piece(c, "Quartier", C(94, 0, 2) * A(0, rad(90), 0), 1.2, { Lueur = CHAUD })
for _, z in { -16, 18 } do
	Plan.lampe(c, V(82, 9, z), CHAUD, 34, 2)
end
-- La grue surveille le pont, sa flèche se balance dans le vent. La torchère brûle au-dessus de l'eau.
local grue = C(38, 0, -58)
Plan.piece(c, "Grue", grue, 1.15, { Lueur = CHAUD })
Plan.piece(c, "Fleche", grue * C(0, 21 * 1.15, 0) * A(0, rad(70), 0), 1.15, { Lueur = ROUGE, Anime = "Balance", Leger = true })
local torche = C(-LARGE + 9, 0, -LONG + 12) * A(0, rad(48), 0)
Plan.piece(c, "Torchere", torche, 1.25, { Lueur = Plan.Braise })
c.Flamme = { Place = (torche * C(0, 33.4 * 1.25, -25.6 * 1.25)).Position, Taille = 7 }
Plan.lampe(c, (torche * C(0, 36, -20)).Position, Plan.Braise, 60, 3.4)

-- Trois paratonnerres : ils ont tant servi qu'ils brillent encore.
for i, p in { { -20, 40 }, { 44, 44 }, { -28, -44 } } do
	Plan.piece(c, "Paratonnerre", C(p[1], 0, p[2]) * A(0, i, 0), 1.1, { Lueur = ECLAIR })
	Plan.lampe(c, V(p[1], 15, p[2]), ECLAIR, 30, 2)
end

-- De quoi se mettre à couvert : collecteurs, têtes de puits, conteneurs, citernes.
for _, p in { { -36, 62, 90 }, { -96, 40, 0 }, { 20, 66, 20 }, { 66, 66, 90 }, { -52, -66, 24 }, { 8, -44, 90 }, { 70, -26, 0 }, { -104, -40, 90 }, { 24, 34, -30 }, { -36, 14, 70 } } do
	Plan.piece(c, "Collecteur", C(p[1], 0, p[2]) * A(0, rad(p[3]), 0), 1.2, { Lueur = CHAUD })
end
for i, p in { { -50, 30 }, { -92, 20 }, { -56, -28 }, { -94, -20 }, { 34, 14 }, { 34, -20 }, { 0, 48 }, { -6, -72 }, { 58, -76 } } do
	Plan.piece(c, "Puits", C(p[1], 0, p[2]) * A(0, i * 0.8, 0), 1.15, { Lueur = CHAUD })
end
for i, p in { { -74, 66, 8 }, { -58, 50, 100 }, { 100, -48, 0 }, { 88, -52, 4 }, { 96, 60, 78 }, { -84, -62, 70 } } do
	Plan.piece(c, "Conteneur", C(p[1], 0, p[2]) * A(0, rad(p[3]), 0), 1.15, { Teinte = ({ Color3.fromRGB(230, 130, 90), Color3.fromRGB(130, 170, 200), Color3.fromRGB(220, 190, 120) })[i % 3 + 1] })
end
Plan.piece(c, "Conteneur", C(92.5, 8.5 * 1.15, -50) * A(0, rad(22), 0), 1.15, { Teinte = Color3.fromRGB(150, 180, 160) })
for _, p in { { 104, -74 }, { 92, -76 }, { -104, 68 } } do
	Plan.piece(c, "Citerne", C(p[1], 0, p[2]), 1.2)
end
for i, p in { { 52, 26 }, { 57, 31 }, { -18, -26 }, { 22, -70 }, { -30, 76 }, { 60, 6 } } do
	Plan.piece(c, "Caisse", C(p[1], 0, p[2]) * A(0, i * 1.3, 0), 1.2)
end
for _, p in { { -14, 24, 20 }, { 18, -30, -40 }, { 74, 28, 90 } } do
	Plan.piece(c, "Barriere", C(p[1], 0, p[2]) * A(0, rad(p[3]), 0), 1.2, { Lueur = ORANGE })
end
-- Les canots pendent au-dessus de l'eau.
for _, x in { 26, 52 } do
	Plan.piece(c, "Canot", C(x, 0.6, LONG + 1.6) * A(0, rad(-90), 0), 1.1, { Lueur = CHAUD, Leger = true })
end
-- Une autre plateforme, au loin, et sa torche.
local loin = A(0, rad(218), 0) * C(0, 0, -520)
Plan.piece(c, "Derrick", loin * C(0, 16, 0), 1.5, { Lueur = CHAUD, Leger = true })
Plan.piece(c, "Quartier", loin * C(38, 16, 0), 1.5, { Lueur = CHAUD, Leger = true })
Plan.bloc(c, V(120, 9, 74), loin * C(12, 12, 0), "Blindage", SOMBRE, true)
for _, x in { -36, 60 } do
	Plan.cylindre(c, 14, 60, loin * C(x, -20, 0), "Blindage", SOMBRE, true)
end

for i, p in { { -44, 100, Plan.Froid }, { 44, 100, Plan.Froid }, { -60, -100, Plan.Froid }, { 60, -100, Plan.Froid } } do
	Plan.piece(c, "Projecteur", C(p[1] :: number, 19.9, p[2] :: number) * A(0, if (p[2] :: number) > 0 then 0 else math.pi, 0), 0.9)
	Plan.lampe(c, V(p[1] :: number, 40, (p[2] :: number) * 0.96), p[3] :: Color3, 70, 2.4, { Vers = V((p[1] :: number) * 0.8, 0, (p[2] :: number) * 0.36), Angle = 95, Ombre = i == 1 })
end

for _, p in { { -100, 76 }, { 6, 76 }, { 74, 76 }, { 104, -30 }, { 70, -78 }, { -34, -76 }, { -102, -8 }, { 60, 44 } } do
	table.insert(c.Departs, Plan.versCentre(V(p[1], 0, p[2])))
end
for _, p in { { 0, 28 }, { 0, -28 }, { -48, 0 }, { 50, -4 }, { -72, 26 }, { -72, -26 }, { -12, 60 }, { 40, 58 }, { 76, 50 }, { 54, -42 }, { 84, -30 }, { -20, -58 }, { -76, -46 } } do
	table.insert(c.Largages, V(p[1], 0, p[2]))
end
c.Zone = V(0, 2.4, 0)

c.Sol = "Flaque"
c.Ambiance = {
	Echo = "NoReverb",
	Heure = 18.6,
	Latitude = 40,
	Force = 0.9,
	Ambiant = Color3.fromRGB(84, 94, 112),
	Dehors = Color3.fromRGB(96, 108, 130),
	Soleil = Color3.fromRGB(10, 14, 24),
	Exposition = 0.24,
	Air = { Densite = 0.44, Decalage = 0, Couleur = Color3.fromRGB(74, 86, 104), Fond = Color3.fromRGB(34, 42, 58), Eclat = 0, Brume = 2.6 },
	Teinte = { Contraste = 0.14, Saturation = 0.02, Couleur = Color3.fromRGB(232, 242, 255) },
	Eclat = 0.65,
	Poussiere = "Pluie",
	Son = "FondTempete",
}
return Plan.agrandir(c, 2)
