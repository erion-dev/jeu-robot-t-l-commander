--!strict
-- La banquise : une station polaire prise dans la nuit, sous une aurore. Au centre, un robot géant gelé debout dans un bloc de glace ;
-- un brise-glace a percé la falaise et n'est jamais reparti. Sur la glace, on glisse.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local RAYON = 121
local PANS = 34
local GLACE, NEIGE = Color3.fromRGB(196, 226, 244), Color3.fromRGB(226, 236, 250)
local GIVRE = Color3.fromRGB(206, 220, 236) -- la tôle de la station, blanchie par le froid
local BLEU, FEU = Color3.fromRGB(120, 214, 255), Color3.fromRGB(255, 176, 96)

local c = Plan.carte("Banquise", "LA BANQUISE", "Ça glisse : freine avant le mur", V(3000, 0, -3000), { Rayon = RAYON - 0.2 }, RAYON + 13, 104)
c.Glisse = 0.34

-- Le lac gelé, et la neige qui l'entoure. Sous la glace, des ombres.
Plan.bloc(c, V(640, 4, 640), C(0, -2, 0), "Neige", NEIGE)
Plan.cylindre(c, 176, 0.5, C(0, -0.2, 0), "Glacier", GLACE).Reflet = 0.18
for i = 0, 15 do -- le bord du lac n'est pas un cercle parfait
	local a = i * 2.4
	Plan.cylindre(c, 30 + (i * 7) % 4 * 6, 0.5, A(0, a, 0) * C(0, -0.215 - i * 0.0004, 80 + (i * 5) % 3 * 5), "Glacier", GLACE, true).Reflet = 0.18
end

-- Enceinte : la falaise de glace, une seconde plus haute derrière, puis des montagnes.
for i = 0, PANS - 1 do
	local pan = A(0, rad(i * 360 / PANS), 0)
	local h = (i * 7) % 5
	Plan.piece(c, "Falaise", pan * C(0, 0, RAYON + 1.1), V(1.46, 1.06 + h * 0.05, 1.1))
	Plan.barriere(c, V(23, 60, 1), pan * C(0, 30, RAYON + 0.6))
	Plan.bloc(c, V(27, 1, 14), pan * C(0, 11.6 - i % 2 * 0.04, RAYON + 12), "Neige", NEIGE)
	Plan.bloc(c, V(27, 11, 13), pan * C(0, 5.4 - i % 2 * 0.04, RAYON + 12.4), "Glacier", GLACE, true)
	Plan.piece(c, "Rambarde", pan * C(0, 12.1, RAYON + 6), V(2.86, 1, 1), { Teinte = GIVRE })
	Plan.piece(c, "Falaise", pan * C(h - 2, 4 + h, RAYON + 24 + h), V(1.75, 1.5 + h * 0.16, 1.4), { Leger = true })
	if i % 2 == 0 then
		Plan.piece(c, "Pic", pan * C(h * 3 - 6, 0, RAYON + 52 + h * 6) * A(0, i, 0), V(5 + h * 0.5, 4.2 + h * 0.7, 5), { Leger = true, Lueur = BLEU })
	end
end

-- Le géant gelé : on voit ses pattes à travers la glace, son corps dépasse.
local bloc = A(0, rad(24), 0)
Plan.robot(c, bloc * C(0, -1.6, 0), 4.4, { Baisse = 0.2, Penche = A(rad(-5), 0, rad(4)), Tete = A(rad(-16), rad(-14), 0), Rayon = 2.5, Site = -0.25 }, true)
for i, p in {
	{ 0, 0, 33, 16.4, 30, 0, 0 }, { 9, 8, 20, 22.6, 18, 24, 4 }, { -10, 7, 19, 19.2, 21, -18, -5 }, { 4, -12, 25, 20.4, 14, 9, 3 }, { -11, -10, 17, 13.4, 16, 40, -4 }, { 14, -5, 15, 12.6, 19, -12, 6 },
} do
	local b = Plan.bloc(c, V(p[3], p[4] + 3, p[5]), bloc * C(p[1], p[4] / 2 - 1.5, p[2]) * A(0, rad(p[6]), 0) * A(rad(p[7]), 0, rad(p[7] * 0.8)), "SmoothPlastic", Color3.fromRGB(120 + i * 8, 200, 236))
	b.Verre, b.Reflet = 0.5, 0.25
end
-- La glace a poussé en pics tout autour de lui.
for i = 0, 8 do
	local h = 0.62 + (i * 5) % 4 * 0.14
	Plan.piece(c, "Pic", bloc * A(0, i * 0.7, 0) * C(0, -0.3, 21 + (i * 3) % 4) * A(0, i * 1.9, 0), V(0.9, h, 0.9), { Lueur = BLEU, Leger = i % 2 == 1 })
end
Plan.lampe(c, V(0, 5, 0), BLEU, 40, 3)
Plan.lampe(c, V(0, 24, 4), BLEU, 44, 1.6)

-- Le brise-glace : son étrave a percé la falaise.
local navire = A(0, rad(205), 0) * C(0, -1, RAYON - 40)
Plan.piece(c, "Etrave", navire, 1.08, { Lueur = FEU })
Plan.lampe(c, (navire * C(0, 26, -4)).Position, Plan.Chaud, 60, 3, { Vers = (navire * C(0, 0, -44)).Position, Angle = 80 })
Plan.lampe(c, (navire * C(18, 9, 14)).Position, FEU, 30, 1.6)

-- La station : trois abris reliés par des passerelles, la tour du radar, une chenillette à l'arrêt.
local base = A(0, rad(20), 0) * C(0, 0, 70)
Plan.piece(c, "Radar", base * C(0, 0, 16), 1.15, { Lueur = ORANGE, Teinte = GIVRE })
Plan.piece(c, "Parabole", base * C(0, 21 * 1.15, 16), 1.15, { Lueur = ORANGE, Teinte = GIVRE, Anime = "Radar" })
for i, p in { { -26, 2, 74 }, { 27, 6, -62 }, { 3, -16, 88 } } do
	local cadre = base * C(p[1], 0, p[2]) * A(0, rad(p[3]), 0)
	Plan.piece(c, "Abri", cadre, 1.1, { Lueur = FEU, Teinte = GIVRE })
	Plan.lampe(c, (cadre * C(if i == 1 then 9 else -9, 7, 0)).Position, FEU, 30, 2.2)
end
Plan.piece(c, "Chenille", base * C(-42, 0, -16) * A(0, rad(34), 0), 1.15, { Lueur = FEU })

-- Partout : des séracs pour se cacher, des pics, et ce que l'expédition a laissé. Rien en face du centre : on a de la vitesse à perdre.
for i, p in {
	{ 50, 14, 20, 1.5 }, { 62, -30, 74, 1.7 }, { 30, -52, -30, 1.5 }, { -8, -52, 12, 1.4 }, { -62, 12, 62, 1.6 }, { -46, 40, -24, 1.5 }, { -78, -22, 100, 1.7 },
	{ 88, 26, 70, 1.6 }, { 2, 48, 6, 1.4 }, { -30, 84, 40, 1.6 }, { 58, -76, -48, 1.7 }, { -66, 90, -56, 1.5 },
} do
	Plan.piece(c, "Serac", C(p[1], -0.2, p[2]) * A(0, rad(p[3]), 0), V(p[4], 1.2 + i % 3 * 0.16, p[4]))
end
for i, p in {
	{ 40, -12, 0.9 }, { 84, -8, 1.2 }, { 44, -62, 1.05 }, { 14, -82, 1.3 }, { -44, -32, 1.1 }, { -96, 8, 1.2 }, { -64, 62, 1.25 }, { -40, 64, 0.8 }, { 66, -56, 0.85 }, { 104, -56, 1.1 }, { -28, 32, 0.8 },
} do
	Plan.piece(c, "Pic", C(p[1], -0.4, p[2]) * A(0, i * 1.7, 0), V(p[3], p[3] * (0.85 + i % 3 * 0.1), p[3]), { Lueur = BLEU })
	if i % 3 == 1 then
		Plan.lampe(c, V(p[1], 5, p[2]), BLEU, 26, 1.4)
	end
end
for i, p in { { 34, 30, 0.9 }, { 74, 8, 1 }, { 22, -62, 1.1 }, { -66, -40, 1.1 }, { -22, 60, 1 }, { -88, 26, 1 }, { 76, -66, 1.1 }, { -56, 84, 1.2 }, { 98, 14, 1.1 }, { -100, -34, 1.2 }, { -20, -102, 1 }, { 40, -98, 1.2 }, { 96, 50, 1.2 } } do
	Plan.piece(c, "Congere", C(p[1], -0.15, p[2]) * A(0, i * 2.1, 0), V(p[3], 0.7, p[3]))
end
for _, p in { { 20, 66, 30 }, { -66, -4, 84 }, { 74, -44, -20 }, { 18, -34, 60 } } do
	Plan.piece(c, "Barriere", C(p[1], 0, p[2]) * A(0, rad(p[3]), 0), 1.2, { Lueur = ORANGE, Teinte = GIVRE })
end
for _, p in { { 58, 44, 0.3 }, { 64, 49, 1 }, { 60.6, 38, 0.7 }, { -50, 10, 0.4 }, { 34, -76, 0.9 }, { -88, -8, 0.2 } } do
	Plan.piece(c, "Caisse", C(p[1], 0, p[2]) * A(0, p[3], 0), 1.2, { Teinte = GIVRE })
end
Plan.piece(c, "Conteneur", C(-74, 0, 34) * A(0, rad(28), 0), 1.25, { Teinte = Color3.fromRGB(255, 176, 120) })
Plan.piece(c, "Conteneur", C(-70, 0, -72) * A(0, rad(-34), 0), 1.25, { Teinte = Color3.fromRGB(160, 200, 235) })
Plan.piece(c, "Citerne", C(-50, 0, -92), 1.15, { Teinte = GIVRE })

-- Des balises orange suivent la falaise : on voit le mur venir.
for i = 0, 16 do
	local pan = A(0, rad(i * 360 / 17 + 5), 0)
	if math.abs((i * 360 / 17 + 5) - 205) > 14 then
		Plan.cylindre(c, 0.7, 5, pan * C(0, 2.5, RAYON - 2.6), "Blindage", SOMBRE, true)
		Plan.cylindre(c, 1, 0.8, pan * C(0, 5.2, RAYON - 2.6), "Neon", ORANGE, true)
	end
end
for i, d in { 60, 150, 270, 330 } do
	local mat = Plan.autour(d, RAYON + 12, 12.1)
	Plan.piece(c, "Projecteur", mat, 1.05, { Teinte = GIVRE })
	Plan.lampe(c, (mat * C(0, 23, -1)).Position, Plan.Froid, 60, 1.6, { Vers = (mat * C(0, -12, -45)).Position, Angle = 95, Ombre = i == 1 })
end

for i, d in { 0, 56, 112, 160, 250, 300 } do
	table.insert(c.Departs, Plan.autour(d, 101))
	table.insert(c.Pilotes, Plan.autour(i * 60 + 12, RAYON + 12, 12.1))
end
for _, p in { { 30, 6 }, { 52, 28 }, { 74, -18 }, { 46, -44 }, { 4, -64 }, { -28, -56 }, { -56, -14 }, { -36, 22 }, { -58, 34 }, { -50, 78 }, { 96, 8 }, { 78, -84 }, { -84, 70 } } do
	table.insert(c.Largages, V(p[1], 0, p[2]))
end
c.Zone = V(-30, 0, -14)

c.Sol = "Neige"
c.Ambiance = {
	Echo = "Mountains",
	Heure = 0.4,
	Latitude = 24,
	Force = 1.5,
	Ambiant = Color3.fromRGB(78, 96, 128),
	Dehors = Color3.fromRGB(92, 116, 154),
	Soleil = Color3.fromRGB(20, 60, 70),
	Exposition = 0.3,
	Air = { Densite = 0.3, Decalage = 0.1, Couleur = Color3.fromRGB(120, 160, 196), Fond = Color3.fromRGB(30, 60, 92), Eclat = 0, Brume = 1.4 },
	Teinte = { Contraste = 0.12, Saturation = 0.06, Couleur = Color3.fromRGB(236, 246, 255) },
	Eclat = 0.6,
	Poussiere = "Neige",
	Aurore = true,
	Son = "FondBanquise",
}
return Plan.agrandir(c, 2)
