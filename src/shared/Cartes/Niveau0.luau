--!strict
-- Le niveau zéro : des pièces jaunes vides, de la moquette humide et des néons qui bourdonnent, sans fin ni fenêtre. Le même plan des
-- deux côtés, retourné : personne n'a le meilleur coin.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local CASE = 29 -- côté d'une case ; les cloisons suivent la grille
local COTE = CASE * 4 -- demi-côté : faces intérieures des murs
local PLAFOND = 46 -- combat de boss : le géant y tient debout, saute, et sa caméra passe au-dessus de lui
local LINTEAU = 29 -- hauteur sous les passages, au même moment : les cornes du géant y tiennent
local BAS, PASSAGE = 26, 16 -- le reste du temps
local EPAIS = 2.2
local PAPIER, SALE = Color3.fromRGB(226, 206, 112), Color3.fromRGB(202, 180, 92)
local MOQUETTE = Color3.fromRGB(176, 156, 92)
local DALLE = Color3.fromRGB(214, 204, 158)
local PLINTHE = Color3.fromRGB(120, 98, 52)
local NEON, MORT = Color3.fromRGB(255, 246, 204), Color3.fromRGB(150, 142, 112)
local ENCRE = Color3.fromRGB(34, 30, 24)

local c = Plan.carte("Niveau0", "LE NIVEAU ZÉRO", "Certains murs mènent ailleurs", V(-3000, 0, -3000), {
	Min = Vector2.new(-COTE + 0.6, -COTE + 0.6),
	Max = Vector2.new(COTE - 0.6, COTE - 0.6),
}, 168, 111)
c.Plafond, c.Toits = BAS, { Bas = BAS, Haut = PLAFOND }

Plan.bloc(c, V(486, 4, 486), C(0, -2, 0), "Moquette", MOQUETTE)
Plan.bloc(c, V(486, 3, 486), C(0, PLAFOND + 1.5, 0), "Dalle", DALLE).Toit = "Haut"
Plan.bloc(c, V(486, 3, 486), C(0, BAS + 1.5, 0), "Dalle", DALLE).Toit = "Bas"

-- Un pan de mur le long de X, avec ses plinthes. `bas` et `haut` : ses hauteurs.
local function pan(cadre: CFrame, long: number, bas: number, haut: number, leger: boolean?)
	Plan.bloc(c, V(long, haut - bas, EPAIS), cadre * C(0, (bas + haut) / 2, 0), "Papier", PAPIER, leger)
	if bas == 0 then
		Plan.bloc(c, V(long + 0.24, 1, EPAIS + 0.24), cadre * C(0, 0.5, 0), "SmoothPlastic", PLINTHE, true)
	end
	if haut == PLAFOND then
		Plan.bloc(c, V(long + 0.2, 0.5, EPAIS + 0.2), cadre * C(0, PLAFOND - 0.25, 0), "SmoothPlastic", SALE, true).Toit = "Haut"
		Plan.bloc(c, V(long + 0.2, 0.5, EPAIS + 0.2), cadre * C(0, BAS - 0.25, 0), "SmoothPlastic", SALE, true).Toit = "Bas"
		-- Une moulure à la hauteur des passages : sans elle, on ne sent pas combien le mur est haut.
		Plan.bloc(c, V(long + 0.22, 0.7, EPAIS + 0.22), cadre * C(0, LINTEAU + 0.36, 0), "SmoothPlastic", SALE, true).Toit = "Haut"
	else
		Plan.bloc(c, V(long + 0.3, 0.4, EPAIS + 0.3), cadre * C(0, haut + 0.05, 0), "SmoothPlastic", PLINTHE, true)
	end
end

-- Une cloison entre deux cases : pleine, percée d'un passage, à moitié, ou basse.
local function cloison(cadre: CFrame, genre: string, k: number, leger: boolean?)
	if genre == "P" then
		pan(cadre, CASE + EPAIS, 0, PLAFOND, leger)
	elseif genre == "O" then
		-- Passage de 16 de large, plus ou moins au milieu.
		local x = (k % 3 - 1) * 2.5
		local g, d = CASE / 2 - 8 + x, CASE / 2 - 8 - x
		pan(cadre * C(-CASE / 2 + g / 2 - EPAIS / 4, 0, 0), g + EPAIS / 2, 0, PLAFOND, leger)
		pan(cadre * C(CASE / 2 - d / 2 + EPAIS / 4, 0, 0), d + EPAIS / 2, 0, PLAFOND, leger)
		pan(cadre * C(x, 0, 0), 16, LINTEAU, PLAFOND, leger)
		Plan.sous(c, "Bas", function()
			Plan.bloc(c, V(16, LINTEAU - PASSAGE, EPAIS), cadre * C(x, (LINTEAU + PASSAGE) / 2, 0), "Papier", PAPIER, leger)
			Plan.bloc(c, V(16.2, 0.5, EPAIS + 0.2), cadre * C(x, BAS - 0.25, 0), "SmoothPlastic", SALE, true)
		end)
	elseif genre == "D" then
		local s = if k % 2 == 0 then 1 else -1
		pan(cadre * C(s * CASE / 4, 0, 0), CASE / 2 + EPAIS / 2, 0, PLAFOND, leger)
	elseif genre == "B" then
		pan(cadre, CASE * 0.62, 0, 6, leger)
	end
end

-- Plan d'une moitié : une ligne par rangée de cases, de l'avant (-Z) vers le milieu ; l'autre moitié est la même, retournée.
-- « . » rien, P plein, O passage, D demi, B bas. `Debout` : cloisons entre deux cases voisines ; `Couche` : entre une rangée et la suivante.
local DEBOUT = { "P.O.D.B", ".O.PO.D", "O.B..DO", "..O...P" }
local COUCHE = { "O.PD..O.", ".D.O.P.B", "P.O..O.D" }
local MILIEU = "OD..B.DO" -- la ligne du milieu est son propre retournement
for _, s in { 1, -1 } do
	local tour = A(0, if s > 0 then 0 else math.pi, 0)
	for k, ligne in DEBOUT do
		for i = 1, 7 do
			cloison(tour * C((i - 4) * CASE, 0, (k - 4.5) * CASE) * A(0, math.pi / 2, 0), ligne:sub(i, i), i + k)
		end
	end
	for k, ligne in COUCHE do
		for i = 1, 8 do
			cloison(tour * C((i - 4.5) * CASE, 0, (k - 4) * CASE), ligne:sub(i, i), i * 2 + k)
		end
	end
	for i = 1, 4 do
		cloison(tour * C((i - 4.5) * CASE, 0, 0), MILIEU:sub(i, i), i)
	end
end

-- Des murs déchirés : on y entre d'un côté, on ressort de l'autre côté de la carte, dans le même sens.
for _, cadre in { C(0, 0, -2.5 * CASE) * A(0, math.pi / 2, 0), C(1.5 * CASE, 0, -2 * CASE) } do
	Plan.passages(c, cadre * C(0, 0, -EPAIS / 2), A(0, math.pi, 0) * cadre * C(0, 0, -EPAIS / 2), Color3.fromRGB(255, 244, 176))
end

-- Néons encastrés : deux par case. Certains sont morts, quelques-uns éclairent vraiment.
local VRAIS = { ["0,0"] = 1, ["-3,-3"] = 1, ["2,2"] = 1, ["-3,2"] = 2, ["2,-3"] = 1, ["-1,-3"] = 1, ["0,2"] = 1, ["-3,0"] = 0, ["2,-1"] = 2 }
local function neons(sous: number)
	for i = -7, 6 do
		for k = -7, 6 do
			local x, z = (i + 0.5) * CASE, (k + 0.5) * CASE
			local loin = math.max(math.abs(x), math.abs(z))
			local vrai = VRAIS[`{i},{k}`]
			local place = V(x, sous - 0.12, z)
			local mort = (i * 7 + k * 3) % 6 == 0 and not vrai
			if vrai and vrai > 0 then
				Plan.lampe(c, place - V(0, 0.1, 0), NEON, 48, 2.2, { Vers = V(x, 0, z), Angle = 150, Tube = V(5.4, 0.3, 11), Clignote = vrai == 2 })
			elseif loin < COTE or (i + k) % 2 == 0 then
				local noir = math.clamp((loin - COTE) / 95, 0, 1)
				Plan.bloc(c, V(5.4, 0.3, 11), C(place), if mort then "SmoothPlastic" else "Neon", if mort then MORT else NEON:Lerp(Color3.fromRGB(120, 104, 54), noir), true)
			end
			if loin < COTE then
				for _, cote in { -1, 1 } do
					Plan.bloc(c, V(0.4, 0.5, 11.8), C(x + cote * 2.9, sous - 0.2, z), "SmoothPlastic", DALLE, true)
					Plan.bloc(c, V(6.2, 0.5, 0.4), C(x, sous - 0.2, z + cote * 5.7), "SmoothPlastic", DALLE, true)
				end
				-- Une bouche d'aération par-ci par-là.
				if (i * 3 + k * 5) % 4 == 1 then
					Plan.bloc(c, V(4, 0.3, 4), C(x + 9, sous - 0.1, z + 4), "Grille", SALE, true)
				end
			end
		end
	end
end
Plan.sous(c, "Haut", function()
	neons(PLAFOND)
end)
Plan.sous(c, "Bas", function()
	neons(BAS)
end)

-- Enceinte : un mur, une ouverture, et derrière la galerie du public. Au-delà, les pièces continuent.
for i = 0, 3 do
	local mur = A(0, rad(i * 90), 0) * C(0, 0, COTE)
	local e = i % 2 * 0.04
	Plan.bloc(c, V(COTE * 2 + 8, 10 - e, 3), mur * C(0, (10 - e) / 2, 1.5), "Papier", PAPIER)
	Plan.bloc(c, V(COTE * 2 + 8, 0.6, 3.5), mur * C(0, 10.2 - e, 1.5), "SmoothPlastic", PLINTHE, true)
	Plan.bloc(c, V(COTE * 2, 1, 0.3), mur * C(0, 0.5, -0.02), "SmoothPlastic", PLINTHE, true)
	Plan.barriere(c, V(COTE * 2 + 8, PLAFOND - 9, 2), mur * C(0, 9 + (PLAFOND - 9) / 2, 1.2))
	Plan.bloc(c, V(COTE * 2 + 30, 11, 12), mur * C(0, 5.5 - e, 9.6), "Papier", SALE)
	Plan.bloc(c, V(COTE * 2 + 30, 1, 12.2), mur * C(0, 11.5 - e, 9.6), "Moquette", MOQUETTE)
	for k = -4, 4 do
		Plan.bloc(c, V(2.6, PLAFOND - 10, 2.6), mur * C(k * CASE, 10 + (PLAFOND - 10) / 2, 1.5 + e), "Papier", PAPIER, true)
		if k < 4 then
			Plan.piece(c, "Rambarde", mur * C((k + 0.5) * CASE, 12, 4.2), V(3.3, 1, 1), { Teinte = Color3.fromRGB(230, 206, 130) })
		end
	end
	-- Les pièces d'à côté, vues par-dessus la rambarde : des murs qui s'enfoncent dans le jaune.
	for k = -6, 5 do
		local genre = ("P.OPD.PO.PDO"):sub((k * 5 + i * 3) % 12 + 1, (k * 5 + i * 3) % 12 + 1)
		cloison(mur * C((k + 0.5) * CASE, 0, 36 + (k * 7 + i) % 3 * 17), genre, k + 8, true)
		if k % 2 == 0 then
			cloison(mur * C(k * CASE, 0, 52 + k % 4 * 9) * A(0, math.pi / 2, 0), "O", k + 9, true)
		end
	end
	Plan.bloc(c, V(490, PLAFOND + 2, 4), A(0, rad(i * 90), 0) * C(0, PLAFOND / 2, 241 + i % 2 * 0.1), "Papier", Color3.fromRGB(120, 104, 54), true)
end

for _, s in { 1, -1 } do
	local tour = if s > 0 then 0 else math.pi
	-- Taches d'humidité au bas des murs et au sol.
	for _, p in { { 20, -30, 14 }, { -44, -62, 18 }, { 74, -24, 12 }, { 4, -98, 16 }, { -86, -20, 15 } } do
		local f = Plan.cylindre(c, p[3], 0.4, C(s * p[1], -0.17, s * p[2]), "Moquette", Color3.fromRGB(96, 82, 44), true)
		f.Reflet = 0.03
		Plan.cylindre(c, p[3] * 0.6, 0.4, C(s * p[1] + p[3] * 0.4, -0.165, s * p[2] + 2), "Moquette", Color3.fromRGB(104, 90, 48), true)
	end
	-- Quelqu'un est déjà passé : des flèches à l'encre, qui ne sont pas d'accord entre elles.
	for i, p in { { -72.5, -COTE + 0.02, 0 }, { 43.5, -COTE + 0.02, 180 } } do
		local signe = C(s * p[1], 6.4, s * p[2]) * A(0, tour, 0) * A(0, 0, rad(p[3]))
		Plan.bloc(c, V(5, 0.5, 0.1), signe, "SmoothPlastic", ENCRE, true)
		Plan.bloc(c, V(2.2, 0.5, 0.1), signe * C(1.9, 0.7, 0) * A(0, 0, rad(-42 - i)), "SmoothPlastic", ENCRE, true)
		Plan.bloc(c, V(2.2, 0.5, 0.1), signe * C(1.9, -0.7, 0) * A(0, 0, rad(42 - i)), "SmoothPlastic", ENCRE, true)
	end
	-- Un robot oublié, assis dans un coin, face au mur.
	Plan.robot(c, C(s * 101, 0.1, s * 72) * A(0, tour + rad(-80), 0), 1.1, { Pattes = "99099909", Baisse = 2, Penche = A(rad(-8), 0, rad(5)), Rayon = 4.4, Site = -0.5, Tete = A(rad(-24), rad(-10), 0) })
	Plan.cylindre(c, 7, 6, C(s * 101, 3, s * 72), "Blindage", Plan.Acier).Contour = true
	-- Quelques affaires abandonnées.
	Plan.piece(c, "Caisse", C(s * 92, 0, s * -66) * A(0, 0.3, 0), 1.1, { Teinte = Color3.fromRGB(226, 206, 150) })
	Plan.piece(c, "Caisse", C(s * -66, 0, s * -102) * A(0, 0.8, 0), 1.1, { Teinte = Color3.fromRGB(226, 206, 150) })
	Plan.piece(c, "Barriere", C(s * 14, 0, s * -52) * A(0, rad(20), 0), 1.2, { Lueur = Color3.fromRGB(196, 150, 60) })
	Plan.piece(c, "Console", C(s * -106, 0, s * -44) * A(0, rad(if s > 0 then 90 else -90), 0), 1.4, { Lueur = NEON })
	-- Ce qui regarde, au bout du couloir : on ne voit que ses yeux.
	Plan.robot(c, C(s * 14.5, 0, s * -186) * A(0, tour + math.pi, 0), 2.2, { Site = 0, Lacet = 0, Tete = A(rad(-6), 0, rad(9)) })

	table.insert(c.Departs, Plan.versCentre(V(s * 101, 0, s * 101)))
	table.insert(c.Departs, Plan.versCentre(V(s * 101, 0, s * -101)))
	table.insert(c.Departs, Plan.versCentre(V(s * 14, 0, s * -101)))
	for _, p in { { 43, 43 }, { 14, -72 }, { 72, 14 }, { 72, -72 }, { 43, -14 }, { 14, 14 }, { -43, -101 } } do
		table.insert(c.Largages, V(s * p[1], 0, s * p[2]))
	end
end
for i = 0, 3 do
	for _, x in { -30, 30 } do
		table.insert(c.Pilotes, A(0, rad(i * 90), 0) * C(x + 14, 12, COTE + 8.5))
	end
end

c.Sol = "Moquette"
c.Ambiance = {
	Echo = "CarpettedHallway",
	Heure = 0,
	Latitude = 0,
	Force = 0.1,
	Ambiant = Color3.fromRGB(158, 148, 108),
	Dehors = Color3.fromRGB(158, 148, 108),
	Soleil = Color3.fromRGB(0, 0, 0),
	Exposition = 0.1,
	Air = { Densite = 0.52, Decalage = 0, Couleur = Color3.fromRGB(176, 156, 88), Fond = Color3.fromRGB(96, 82, 40), Eclat = 0, Brume = 2.2 },
	Teinte = { Contraste = 0.08, Saturation = 0, Couleur = Color3.fromRGB(255, 251, 230) },
	Eclat = 0.45,
	Poussiere = "Poussiere",
	Son = "FondNiveau0",
}
return Plan.agrandir(c, 2, 1.5)
