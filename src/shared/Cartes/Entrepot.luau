--!strict
-- L'entrepôt sans fin : un premier sous-sol de béton où l'on stockait les robots oubliés. Des piliers et des tubes qui grésillent à
-- perte de vue, et au-delà de la dernière rambarde, des géants éteints dont les yeux brillent encore.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local COTE = 116 -- demi-côté : faces intérieures des murs
local PLAFOND = 64 -- combat de boss : le géant y tient debout, saute, et sa caméra passe au-dessus de lui
local TUBES = 46 -- les tubes y pendent au bout de câbles ; plus haut, il fait noir
local BAS = 35 -- le reste du temps
local MAILLE = 37 -- entre deux piliers
local K = MAILLE / 32 -- les cloisons et le stock suivent la grille
local BETON, MUR = Color3.fromRGB(132, 131, 122), Color3.fromRGB(154, 152, 141)
local USE = Color3.fromRGB(196, 112, 44) -- peinture orange passée
local TUBE = Color3.fromRGB(226, 236, 196)
local MORT = Color3.fromRGB(96, 98, 90)

local c = Plan.carte("Entrepot", "L'ENTREPÔT SANS FIN", "Le courant saute : allume tes phares", V(0, 0, -3000), {
	Min = Vector2.new(-COTE + 0.6, -COTE + 0.6),
	Max = Vector2.new(COTE - 0.6, COTE - 0.6),
}, 168, 111)
c.Panne = { Toutes = 58, Duree = 11 }
c.Plafond, c.Toits = BAS, { Bas = BAS, Haut = PLAFOND }

-- Sol et plafond continuent bien après l'enceinte.
Plan.bloc(c, V(486, 4, 486), C(0, -2, 0), "Beton", Color3.fromRGB(118, 118, 112))
Plan.bloc(c, V(486, 3, 486), C(0, PLAFOND + 1.5, 0), "Beton", Color3.fromRGB(84, 84, 78)).Toit = "Haut"
Plan.bloc(c, V(486, 3, 486), C(0, BAS + 1.5, 0), "Beton", Color3.fromRGB(84, 84, 78)).Toit = "Bas"
Plan.cylindre(c, 67, 0.4, C(0, -0.17, 0), "Pont", Color3.fromRGB(98, 100, 104), true)

-- Allées peintes au sol, usées : des traits qui s'interrompent.
for i = -3, 2 do
	for k = -3, 2 do
		local x, z = (i + 0.5) * MAILLE, (k + 0.5) * MAILLE
		if (i * 3 + k * 5) % 4 ~= 0 then
			Plan.bloc(c, V(0.8, 0.4, 16), C(x - 13, -0.17, z), "Beton", USE, true)
		end
		if (i * 5 + k * 2) % 3 ~= 0 then
			Plan.bloc(c, V(16, 0.4, 0.8), C(x, -0.172, z + 13), "Beton", USE, true)
		end
	end
end

-- Piliers : une grille régulière ; quelques-uns manquent près du centre pour se battre à l'aise. Dehors, ils s'enfoncent dans le noir.
local ABSENTS = { ["-1,-1"] = true, ["0,0"] = true, ["1,-2"] = true, ["-2,1"] = true }
for i = -6, 5 do
	for k = -6, 5 do
		local x, z = (i + 0.5) * MAILLE, (k + 0.5) * MAILLE
		local loin = math.max(math.abs(x), math.abs(z))
		if loin < COTE and not ABSENTS[`{i},{k}`] then
			Plan.bloc(c, V(5.2, PLAFOND, 5.2), C(x, PLAFOND / 2, z), "Beton", MUR)
			Plan.bloc(c, V(6.4, 1.8, 6.4), C(x, PLAFOND - 0.8, z), "Beton", BETON, true).Toit = "Haut"
			Plan.bloc(c, V(6.4, 1.8, 6.4), C(x, BAS - 0.8, z), "Beton", BETON, true).Toit = "Bas"
			Plan.bloc(c, V(5.4, 1.7, 5.4), C(x, 6.6, z), "Beton", USE, true)
			Plan.bloc(c, V(5.42, 0.6, 5.42), C(x, 8.6, z), "Beton", SOMBRE, true)
			-- Colliers d'acier, là où le béton a été coulé en plusieurs fois.
			Plan.bloc(c, V(5.7, 0.9, 5.7), C(x, 24, z), "Blindage", SOMBRE, true)
			Plan.bloc(c, V(5.7, 0.9, 5.7), C(x, 43, z), "Blindage", SOMBRE, true).Toit = "Haut"
		elseif loin > COTE + 6 then
			local noir = math.clamp((loin - COTE) / 95, 0, 1)
			Plan.bloc(c, V(5.2, PLAFOND, 5.2), C(x, PLAFOND / 2, z), "Beton", MUR:Lerp(Color3.fromRGB(26, 28, 28), noir), true)
		end
	end
end

-- Poutres, gaines d'aération et tuyaux sous chaque plafond. En haut, un second étage de poutres que rien ne porte plus.
for toit: Plan.Toit, sous in { Haut = PLAFOND, Bas = BAS } :: any do
	Plan.sous(c, toit, function()
		for i = -5, 5 do
			Plan.bloc(c, V(440, 1.8, 1.6), C(0, sous - 0.9, (i + 0.5) * MAILLE), "Beton", Color3.fromRGB(92, 92, 86), true)
		end
		for _, x in { -46, 65 } do
			Plan.bloc(c, V(5, 2.6, 440), C(x, sous - 3.4, 0), "Tole", Color3.fromRGB(140, 140, 134), true)
			for k = -5, 5 do
				Plan.bloc(c, V(5.4, 3, 0.8), C(x, sous - 3.4, k * MAILLE), "Blindage", SOMBRE, true)
			end
		end
		for i, x in { -83, -81.6, -80.4, 26, 27.2 } do
			Plan.bloc(c, V(0.8, 0.8, 440), C(x, sous - 2.4 - i % 2 * 0.3, 0), "Blindage", if i % 2 == 0 then USE else Plan.Acier, true)
		end
	end)
end
Plan.sous(c, "Haut", function()
	for _, x in { -2, 1 } do
		Plan.bloc(c, V(1.4, 2.4, 440), C((x + 0.5) * MAILLE + 5, 52, 0), "Blindage", Color3.fromRGB(70, 72, 70), true)
		Plan.bloc(c, V(2.6, 0.4, 440), C((x + 0.5) * MAILLE + 5, 50.7, 0), "Blindage", USE, true)
	end
end)

-- Tubes : un par case. Certains sont morts, trois grésillent ; seuls quelques-uns éclairent vraiment.
local VRAIS = { ["0,0"] = 1, ["-2,-2"] = 1, ["2,2"] = 1, ["-2,1"] = 2, ["2,-1"] = 1, ["0,2"] = 1, ["0,-2"] = 2, ["1,0"] = 0, ["-2,-1"] = 0 }
local function tubes(y: number, sous: number)
	for i = -5, 5 do
		for k = -5, 5 do
			local x, z = i * MAILLE, k * MAILLE
			local loin = math.max(math.abs(x), math.abs(z))
			local vrai = VRAIS[`{i},{k}`]
			local place = V(x, y, z)
			Plan.bloc(c, V(2.1, 0.5, 15), C(x, y + 0.5, z), "Blindage", SOMBRE, true)
			if loin <= COTE + MAILLE and sous - y > 4 then
				for _, bout in { -6, 6 } do
					Plan.bloc(c, V(0.14, sous - y - 0.7, 0.14), C(x, (sous + y + 0.7) / 2, z + bout), "Blindage", SOMBRE, true)
				end
			end
			if vrai and vrai > 0 then
				Plan.lampe(c, place, TUBE, 60, 4, { Vers = V(x, 0, z), Angle = 130, Tube = V(1.3, 0.4, 14), Clignote = vrai == 2, Ombre = x == 0 and z == 0 })
			elseif loin <= COTE then
				local mort = (i * 7 + k * 3) % 5 == 0
				Plan.bloc(c, V(1.3, 0.4, 14), C(place), if mort then "SmoothPlastic" else "Neon", if mort then MORT else TUBE, true).Courant = not mort
			elseif (i * 5 + k * 3) % 4 == 0 then
				local noir = math.clamp((loin - COTE) / 90, 0, 1)
				Plan.bloc(c, V(1.3, 0.4, 14), C(place), "Neon", TUBE:Lerp(Color3.fromRGB(34, 36, 30), 0.35 + 0.6 * noir), true).Courant = true
			end
		end
	end
end
Plan.sous(c, "Haut", function()
	tubes(TUBES, PLAFOND)
end)
Plan.sous(c, "Bas", function()
	tubes(BAS - 2.6, BAS)
end)
Plan.lampe(c, V(-98, 9, -98), ORANGE, 40, 1.6)
Plan.lampe(c, V(98, 9, 98), ORANGE, 40, 1.6)

-- Enceinte : un muret, une barrière invisible au-dessus, puis la galerie du public.
for i = 0, 3 do
	local mur = A(0, rad(i * 90), 0) * C(0, 0, COTE)
	local e = i % 2 * 0.04
	Plan.bloc(c, V(COTE * 2 + 8, 6.4, 3), mur * C(0, 3.2 - e, 1.5), "Beton", MUR)
	Plan.bloc(c, V(COTE * 2 + 8, 0.6, 3.4), mur * C(0, 6.5 - e, 1.5), "Blindage", SOMBRE)
	Plan.bloc(c, V(COTE * 2, 0.7, 0.2), mur * C(0, 4.6, -0.05), "Beton", USE, true)
	Plan.barriere(c, V(COTE * 2 + 8, PLAFOND - 6, 2), mur * C(0, 6 + (PLAFOND - 6) / 2, 1.2))
	Plan.bloc(c, V(COTE * 2 + 30, 0.8, 11), mur * C(0, 11.6 - e, 9), "Grille", Color3.fromRGB(120, 122, 126))
	for k = -7, 7 do
		Plan.piece(c, "Rambarde", mur * C(k * 16, 12, 4), V(2, 1, 1))
		if k % 2 == 0 then
			Plan.bloc(c, V(1.2, 12, 1.2), mur * C(k * 16 + 8, 6, 13), "Blindage", SOMBRE, true)
		end
	end
	-- Chiffre peint sur le muret : un grand « 1 ».
	for _, x in { -74, 74 } do
		local signe = mur * C(x, 0, -0.06)
		Plan.bloc(c, V(0.9, 3.6, 0.2), signe * C(0, 2.2, 0), "SmoothPlastic", USE, true)
		Plan.bloc(c, V(2.4, 0.7, 0.2), signe * C(0, 0.6, 0), "SmoothPlastic", USE, true)
		Plan.bloc(c, V(1.2, 0.6, 0.2), signe * C(0.7, 3.6, 0) * A(0, 0, rad(-35)), "SmoothPlastic", USE, true)
	end
end

-- Cloisons : des morceaux de couloirs, des pièces sans porte. Les hautes coupent la vue, les basses servent d'abri.
local function cloison(x: number, z: number, long: number, travers: boolean, haute: boolean)
	local haut = if haute then 17 else 6
	long *= K
	local cadre = C(x, 0, z) * A(0, if travers then 0 else math.pi / 2, 0)
	Plan.bloc(c, V(long, haut, 2.2), cadre * C(0, haut / 2, 0), "Beton", MUR)
	Plan.bloc(c, V(long + 0.3, 0.6, 2.7), cadre * C(0, haut + 0.05, 0), "Beton", BETON, true)
	Plan.bloc(c, V(long + 0.04, 0.9, 2.28), cadre * C(0, 3.4, 0), "Beton", USE, true)
	if haute then
		-- Fers à béton qui dépassent, un tuyau au milieu.
		for i = 1, 3 do
			Plan.bloc(c, V(0.18, 1.6, 0.18), cadre * C(long * (i / 4 - 0.5) * 1.6, haut + 0.9, 0.3) * A(rad(i * 7 - 12), 0, rad(9 - i * 6)), "Blindage", Color3.fromRGB(150, 96, 60), true)
		end
		Plan.bloc(c, V(long, 0.5, 0.5), cadre * C(0, 12.8, 1.35), "Blindage", Plan.Acier, true)
	end
end
for _, cote in { 1, -1 } do -- la même chose des deux côtés, retournée : personne n'a le meilleur coin
	local s = cote * K
	cloison(s * 34, s * 48, 28, true, true)
	cloison(s * 20, s * 62, 28, false, true)
	cloison(s * 80, s * 28, 36, false, true)
	cloison(s * 64, s * 16, 28, true, false)
	cloison(s * 48, s * -22, 22, false, false)
	cloison(s * 66, s * -48, 30, true, true)
	cloison(s * 34, s * -80, 32, true, true)
	cloison(s * 16, s * -52, 22, false, false)
	cloison(s * 86, s * -80, 26, true, false)
	-- Stock oublié.
	Plan.piece(c, "Conteneur", C(s * 60, 0, s * 78) * A(0, rad(cote * 84), 0), 1.2, { Teinte = Color3.fromRGB(196, 200, 180) })
	Plan.piece(c, "Conteneur", C(s * 60.4, 8.5 * 1.2, s * 78.3) * A(0, rad(cote * 78), 0), 1.2, { Teinte = Color3.fromRGB(255, 196, 150) })
	Plan.piece(c, "Caisse", C(s * 38, 0, s * 24) * A(0, 0.3, 0), 1.2)
	Plan.piece(c, "Caisse", C(s * 44.6, 0, s * 26) * A(0, 0.9, 0), 1.15)
	Plan.piece(c, "Caisse", C(s * 6, 0, s * 82) * A(0, 0.2, 0), 1.2)
	Plan.piece(c, "Caisse", C(s * 88, 0, s * -56) * A(0, 0.6, 0), 1.2)
	Plan.piece(c, "Barriere", C(s * 28, 0, s * -4) * A(0, rad(74), 0), 1.2, { Lueur = USE })
	Plan.piece(c, "Barriere", C(s * 2, 0, s * 30) * A(0, rad(12), 0), 1.2, { Lueur = USE })
	Plan.piece(c, "Citerne", C(s * 89, 0, s * 2) * A(0, 1, 0), 1.15, { Lueur = USE })
	Plan.piece(c, "Ferraille", C(s * -28, 0, s * 90) * A(0, cote, 0), 1)
	-- Un robot éteint, assis contre une cloison, là où on l'a laissé.
	Plan.robot(c, C(s * 41, 0.1, s * 62) * A(0, rad(if s > 0 then 20 else 200), 0), 1.2, { Pattes = "90999099", Baisse = 2, Penche = A(rad(8), 0, rad(-6)), Rayon = 4.4, Site = -0.5, Tete = A(rad(-22), rad(18), 0) })
	Plan.cylindre(c, 7.2, 6, C(s * 41, 3, s * 62), "Blindage", Plan.Acier).Contour = true
	-- Deux géants, dehors, dans le noir. Ils regardent.
	Plan.robot(c, C(s * 24, 0, s * -146) * A(0, if s > 0 then math.pi else 0, 0), 3, { Site = 0, Lacet = 0, Tete = A(rad(-8), 0, 0) })
	-- Flaques.
	for _, p in { { 6, -16, 13 }, { 74, 48, 17 }, { -40, -70, 15 }, { 52, -66, 11 }, { -10, 48, 12 } } do
		local f = Plan.cylindre(c, p[3] * K, 0.4, C(s * p[1], -0.158, s * p[2]), "SmoothPlastic", Color3.fromRGB(44, 48, 46), true)
		f.Reflet = 0.18
		local g = Plan.cylindre(c, p[3] * 0.6, 0.4, C(s * p[1] + p[3] * 0.42, -0.16, s * p[2] + 2), "SmoothPlastic", Color3.fromRGB(44, 48, 46), true)
		g.Reflet = 0.18
	end
end

-- Tout au bout, le noir.
for i = 0, 3 do
	Plan.bloc(c, V(490, PLAFOND + 2, 4), A(0, rad(i * 90), 0) * C(0, PLAFOND / 2, 241 + i % 2 * 0.1), "Beton", Color3.fromRGB(30, 32, 30), true)
end

-- Une porte immense au bout de l'allée. Elle ne mène nulle part.
Plan.piece(c, "Porte", C(-130, 0, 0) * A(0, math.pi / 2, 0), 1.35, { Leger = true, Lueur = ORANGE })

for _, cote in { 1, -1 } do
	local s = cote * K
	table.insert(c.Departs, Plan.versCentre(V(s * 90, 0, s * 90)))
	table.insert(c.Departs, Plan.versCentre(V(s * 90, 0, s * -36)))
	table.insert(c.Departs, Plan.versCentre(V(s * 8, 0, s * -88)))
	for _, p in { { 60, 40 }, { 6, 48 }, { 78, -64 }, { 32, -32 }, { 32, 88 }, { 0, 12 } } do
		table.insert(c.Largages, V(s * p[1], 0, s * p[2]))
	end
end
for i = 0, 3 do
	for _, x in { -28, 28 } do
		table.insert(c.Pilotes, A(0, rad(i * 90), 0) * C(x, 12, COTE + 7.5))
	end
end

c.Ambiance = {
	Echo = "ParkingLot",
	Heure = 0,
	Latitude = 0,
	Force = 0.15,
	Ambiant = Color3.fromRGB(112, 113, 100),
	Dehors = Color3.fromRGB(112, 113, 100),
	Soleil = Color3.fromRGB(0, 0, 0),
	Exposition = 0.15,
	Air = { Densite = 0.62, Decalage = 0, Couleur = Color3.fromRGB(96, 98, 84), Fond = Color3.fromRGB(40, 42, 36), Eclat = 0, Brume = 2.8 },
	Teinte = { Contraste = 0.1, Saturation = -0.08, Couleur = Color3.fromRGB(252, 255, 238) },
	Eclat = 0.55,
	Poussiere = "Poussiere",
	Son = "FondEntrepot",
}
return Plan.agrandir(c, 2, 1.5)
