--!strict
-- L'usine : la chaîne où naissent les robots, et qui ne s'arrête jamais. Un tapis roulant en fait le tour et porte tout ce qu'on pose
-- dessus, robots compris ; six presses s'abattent sur lui en cadence. De chaque côté, un géant à moitié monté.

local Plan = require(script.Parent.Plan)
local Pieges = require(script.Parent.Pieges)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE, ACIER = Plan.Sombre, Plan.Orange, Plan.Acier
local LARGE, LONG = 122, 92 -- demi-côtés : le pied des murs
local MUR = 24
local TX, TZ, BANDE = 66, 40, 10 -- le tour du tapis, et sa largeur
local BETON, CLAIR = Color3.fromRGB(116, 118, 122), Color3.fromRGB(150, 153, 158)
local JAUNE, CYAN = Color3.fromRGB(240, 176, 40), Color3.fromRGB(110, 214, 255)
local LUEUR = Color3.fromRGB(255, 214, 160)

local c = Plan.carte("Usine", "L'USINE", "Les tapis t'emportent, les presses t'écrasent", V(6000, 0, 0), { Min = Vector2.new(-LARGE + 0.4, -LONG + 0.4), Max = Vector2.new(LARGE - 0.4, LONG - 0.4) }, 170, 112)

-- Sol : du béton usé, la chaîne au milieu sur des plaques de métal, des lignes jaunes le long des allées.
Plan.bloc(c, V(420, 4, 340), C(0, -2, 0), "Beton", BETON)
Plan.bloc(c, V(TX * 2 - BANDE - 3, 0.3, TZ * 2 - BANDE - 3), C(0, -0.1, 0), "Pont", CLAIR, true)
for _, s in { -1, 1 } do
	Plan.bloc(c, V(LARGE * 2 - 24, 0.3, 0.7), C(0, -0.08, s * 52), "SmoothPlastic", JAUNE, true)
	Plan.bloc(c, V(LARGE * 2 - 24, 0.3, 0.7), C(0, -0.08, s * 68), "SmoothPlastic", JAUNE, true)
	Plan.bloc(c, V(0.7, 0.3, LONG * 2 - 60), C(s * 79, -0.07, 0), "SmoothPlastic", JAUNE, true)
	Plan.bloc(c, V(0.7, 0.3, LONG * 2 - 60), C(s * 94, -0.07, 0), "SmoothPlastic", JAUNE, true)
	for i = -7, 7 do
		Plan.bloc(c, V(5, 0.3, 1), C(i * 14, -0.075, s * 60), "SmoothPlastic", CLAIR, true)
	end
end

-- Le tapis : quatre bandes qui se donnent la suite, toujours dans le même sens. Sous chaque presse, une enclume d'acier.
local V0 = Pieges.Tapis.Vitesse
local B = BANDE / 2
Plan.tapis(c, C(-B, 0, -TZ) * A(0, rad(-90), 0), BANDE, TX * 2, V0) -- au nord, vers l'est
Plan.tapis(c, C(TX, 0, -B) * A(0, rad(180), 0), BANDE, TZ * 2, V0) -- à l'est, vers le sud
Plan.tapis(c, C(B, 0, TZ) * A(0, rad(90), 0), BANDE, TX * 2, V0) -- au sud, vers l'ouest
Plan.tapis(c, C(-TX, 0, B), BANDE, TZ * 2, V0) -- à l'ouest, vers le nord
local n = 0
for _, p in { { -32, -TZ, 90 }, { 32, -TZ, 90 }, { TX, 0, 0 }, { 32, TZ, 90 }, { -32, TZ, 90 }, { -TX, 0, 0 } } do
	local cadre = C(p[1], 0, p[2]) * A(0, rad(p[3]), 0)
	Plan.presse(c, cadre, n * Pieges.Presse.Cycle / 6)
	n += 1
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do -- le danger est peint au sol
			Plan.bloc(c, V(6, 0.3, 1), cadre * C(x * 10.4, -0.05, z * 6.6), "SmoothPlastic", ORANGE, true)
		end
	end
	Plan.lampe(c, (cadre * C(0, 14, 7)).Position, ORANGE, 26, 1.8)
end
c.Convoi = { V(-TX, 0.5, -TZ), V(TX, 0.5, -TZ), V(TX, 0.5, TZ), V(-TX, 0.5, TZ) }
for i = 0, 6 do
	Plan.piece(c, "Ebauche", C(-TX, 0.5, -TZ), 0.5, { Lueur = if i % 3 == 0 then CYAN else ORANGE, Anime = "Convoi", Leger = true }).Avance = i / 7
end

-- Les deux postes de montage : un géant sans toutes ses pattes, tenu par un berceau, et les bras qui le soudent.
for _, s in { -1, 1 } do
	local la = C(s * 34, 0, 0) * A(0, rad(if s > 0 then 62 else 242), 0)
	Plan.piece(c, "Socle", la, V(1.7, 1.3, 1.7), { Lueur = ORANGE })
	Plan.robot(c, la * C(0, 1.3, 0), 1.55, { Pattes = if s > 0 then "11010110" else "01101011", Baisse = 0.4, Penche = A(rad(3), 0, rad(-3)), Tete = A(rad(-10), rad(18 * s), 0), Site = 0.16 }, true)
	Plan.piece(c, "Berceau", la * C(0, 13.4, 0), 1.15, { Lueur = CYAN, Leger = true })
	Plan.bloc(c, V(1.6, 1.6, 50), C(s * 34, 30.6, 0), "Blindage", SOMBRE, true)
	for i, d in { 88, 208, 328 } do
		local bras = la * A(0, rad(d), 0) * C(0, 0, 14.6)
		Plan.piece(c, "Soudeur", bras, 0.95, { Lueur = if i == 2 then CYAN else LUEUR })
		table.insert(c.Gerbes, { Place = (bras * C(0, 8.4, -7.6)).Position, Large = 0.4, Force = 0.35 })
	end
	Plan.lampe(c, V(s * 34, 22, 0), Plan.Froid, 44, 2.6, { Vers = V(s * 34, 0, 0), Angle = 85, Ombre = s > 0 })
	Plan.lampe(c, (la * C(6, 7, -9)).Position, CYAN, 24, 1.8)
end

-- Murs : tôle et béton, de hautes verrières sales, une galerie tout autour.
local function mur(cadre: CFrame, long: number, nb: number, e: number)
	Plan.bloc(c, V(long, MUR, 3), cadre * C(0, MUR / 2 - e, 1.5), "Blindage", ACIER)
	Plan.bloc(c, V(long, 5, 0.6), cadre * C(0, 2.5, -0.05), "Beton", BETON, true)
	Plan.bloc(c, V(long, 0.8, 0.5), cadre * C(0, 5.3, -0.1), "SmoothPlastic", ORANGE, true)
	Plan.bloc(c, V(long + 6, 1.4, 4.4), cadre * C(0, MUR - 0.6 - e, 1), "Blindage", SOMBRE)
	Plan.barriere(c, V(long + 4, 60, 1), cadre * C(0, MUR + 30, 0.6))
	Plan.bloc(c, V(long + 34, 1, 15), cadre * C(0, MUR - 0.3 - e, 9.4), "Grille", ACIER)
	Plan.bloc(c, V(long + 38, 66, 3), cadre * C(0, 33 - e, 18), "Blindage", SOMBRE)
	for i = 1, nb do
		local x = (i - (nb + 1) / 2) * long / nb
		Plan.bloc(c, V(2.2, MUR, 1.6), cadre * C(x, MUR / 2, -0.4), "Blindage", SOMBRE, true)
		Plan.bloc(c, V(0.5, 7, 0.4), cadre * C(x, 13, -1.3), "Neon", if i % 2 == 0 then ORANGE else CYAN, true)
		Plan.piece(c, "Rambarde", cadre * C(x - long / nb / 4, MUR + 0.2, 2), V(long / nb / 16, 1, 1))
		Plan.piece(c, "Rambarde", cadre * C(x + long / nb / 4, MUR + 0.2, 2), V(long / nb / 16, 1, 1))
		-- Au-dessus de la galerie, la verrière.
		for k = 0, 1 do
			Plan.bloc(c, V(long / nb * 0.72, 9, 0.6), cadre * C(x, MUR + 13 + k * 10.6, 16.4), "Neon", Color3.fromRGB(116, 134, 150), true)
			Plan.bloc(c, V(0.7, 9, 0.8), cadre * C(x, MUR + 13 + k * 10.6, 16.3), "SmoothPlastic", SOMBRE, true)
		end
		if i < nb then
			Plan.piece(c, "Tuyaux", cadre * C(x + long / nb / 2, 15.4, -0.4), V(long / nb / 17, 1.2, 1.2))
		end
	end
end
mur(C(0, 0, -LONG) * A(0, math.pi, 0), LARGE * 2, 8, 0)
mur(C(0, 0, LONG), LARGE * 2, 8, 0)
mur(C(LARGE, 0, 0) * A(0, math.pi / 2, 0), LONG * 2, 6, 0.04)
mur(C(-LARGE, 0, 0) * A(0, -math.pi / 2, 0), LONG * 2, 6, 0.04)

-- Le toit : des fermes d'acier, des bacs de tôle et des bandes de verre, et les robots finis qui attendent, pendus à leur rail.
for i = -2, 2 do
	Plan.piece(c, "Ferme", C(i * 50, 47, 0) * A(0, math.pi / 2, 0), V((LONG + 18) / 30, 1.15, 1.8), { Lueur = LUEUR, Leger = true })
	Plan.lampe(c, V(i * 50, 44, 30), LUEUR, 60, 2, { Vers = V(i * 50, 0, 26), Angle = 100 })
	Plan.lampe(c, V(i * 50, 44, -30), LUEUR, 60, 2, { Vers = V(i * 50, 0, -26), Angle = 100, Ombre = i == 0 })
end
for i = -3, 3 do
	Plan.bloc(c, V(284, 1.4, 25), C(0, 58.6 - math.abs(i) * 1.2, i * 32), "Blindage", Color3.fromRGB(92, 96, 104), true)
	Plan.bloc(c, V(284, 1, 7.4), C(0, 58.2 - math.abs(i) * 1.2, i * 32 + 16), "Neon", Color3.fromRGB(100, 118, 134), true)
end
for _, s in { -1, 1 } do
	Plan.bloc(c, V(230, 1.4, 1.6), C(0, 43.2, s * 60), "Blindage", ORANGE, true)
	for i = -3, 3 do
		local la = C(i * 33 + s * 6, 29, s * 60) * A(0, rad(90 * s + i * 7), 0)
		Plan.piece(c, "Berceau", la, 1, { Lueur = if i % 2 == 0 then CYAN else ORANGE, Leger = true })
		if i * s == 1 then -- un robot fini ; les autres attendent encore leurs pattes
			Plan.robot(c, la * C(0, -4.7, 0), 1, { Rayon = 1.2, Tete = A(rad(-14), rad(i * 9), 0), Site = -0.2 })
		else
			Plan.piece(c, "Ebauche", la * C(0, -3.6, 0), 0.95, { Lueur = if i % 2 == 0 then ORANGE else CYAN, Leger = true })
		end
	end
end

for _, s in { 1, -1 } do -- la même chose des deux côtés, retournée
	local tour = if s > 0 then 0 else math.pi
	-- L'atelier de peinture, au fond : trois cuves, chacune sa couleur.
	for i, x in { 84, 100, 116 } do
		if i < 3 then
			Plan.piece(c, "Cuve", C(s * x, 0, s * (LONG - 10 - i % 2 * 4)) * A(0, tour, 0), 1.05, { Lueur = ({ ORANGE, CYAN })[i] })
			Plan.lampe(c, V(s * x, 8, s * (LONG - 22)), ({ ORANGE, CYAN })[i], 26, 1.6)
		end
	end
	-- Les rayonnages : des allées où se glisser.
	for _, p in { { -20, 60, 0 }, { 6, 60, 0 }, { -34, 76, 0 }, { -8, 76, 0 }, { 40, 72, 64 }, { 100, 30, 90 }, { 86, 10, 90 }, { 100, -12, 90 }, { 86, -34, 90 } } do
		Plan.piece(c, "Etagere", C(s * p[1], 0, s * p[2]) * A(0, rad(p[3]) + tour, 0), V(1.15, 1, 1.15), { Lueur = ORANGE })
	end
	-- Le poste du chef d'atelier, ses armoires électriques.
	Plan.piece(c, "Poste", C(s * -92, 0, s * 72) * A(0, tour + rad(24), 0), 1.2, { Lueur = LUEUR })
	Plan.lampe(c, V(s * -84, 8, s * 58), LUEUR, 32, 2.2)
	for _, x in { -52, -62, 60 } do
		Plan.piece(c, "Armoire", C(s * x, 0, s * (LONG - 2.8)) * A(0, tour, 0), 1.05, { Lueur = CYAN })
	end
	for _, p in { { 24, 72, 0.2 }, { -60, 62, 0.9 }, { 58, 58, 0.5 }, { 104, 52, 0.1 }, { -108, 40, 0.4 }, { 10, 26, 0.3 } } do
		Plan.piece(c, "Palette", C(s * p[1], 0, s * p[2]) * A(0, p[3], 0), 1.05, { Lueur = ORANGE })
	end
	Plan.piece(c, "Barriere", C(s * -10, 0, s * 23) * A(0, rad(16), 0), 1.2, { Lueur = ORANGE })
	Plan.piece(c, "Barriere", C(s * 70, 0, s * 76) * A(0, rad(74), 0), 1.2, { Lueur = ORANGE })
	Plan.piece(c, "Conteneur", C(s * -112, 0, s * 8) * A(0, rad(4), 0), 1.1, { Teinte = Color3.fromRGB(236, 170, 110) })
	table.insert(c.Departs, Plan.versCentre(V(s * 112, 0, s * 66)))
	table.insert(c.Departs, Plan.versCentre(V(s * -24, 0, s * 84)))
	table.insert(c.Departs, Plan.versCentre(V(s * 110, 0, s * -24)))
	table.insert(c.Departs, Plan.versCentre(V(s * 56, 0, s * 82)))
	for _, p in { { 14, 14 }, { -56, 24 }, { 80, 44 }, { -10, 52 }, { -80, 52 }, { 94, -4 }, { 36, 54 } } do
		table.insert(c.Largages, V(s * p[1], 0, s * p[2]))
	end
	for _, x in { -70, 0, 70 } do
		table.insert(c.Pilotes, C(x, MUR + 0.2, s * (LONG + 6)) * A(0, tour, 0))
	end
end
c.Zone = V(0, 0, 0)

c.Ambiance = {
	Echo = "Hangar",
	Heure = 12,
	Latitude = 12,
	Force = 1,
	Ambiant = Color3.fromRGB(108, 110, 118),
	Dehors = Color3.fromRGB(112, 116, 126),
	Soleil = Color3.fromRGB(0, 0, 0),
	Exposition = 0.16,
	Air = { Densite = 0.26, Decalage = 0, Couleur = Color3.fromRGB(136, 134, 132), Fond = Color3.fromRGB(66, 60, 56), Eclat = 0, Brume = 1.2 },
	Teinte = { Contraste = 0.12, Saturation = 0.05, Couleur = Color3.fromRGB(255, 248, 240) },
	Eclat = 0.6,
	Poussiere = "Poussiere",
	Son = "FondUsine",
}
return Plan.agrandir(c, 2)
