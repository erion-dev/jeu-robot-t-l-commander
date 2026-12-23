--!strict
-- L'arène : un colisée blindé en plein jour, que six pattes géantes tiennent comme une pince.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local RAYON = 62 -- face intérieure des murs

local c = Plan.carte("Arene", "L'ARÈNE", "Le duel, le vrai", V(3000, 0, 0), RAYON + 13, 50)

-- Sol en anneaux : plaques, béton, plaques claires autour du plateau.
Plan.bloc(c, V(210, 4, 210), C(0, -2.2, 0), "Beton", Color3.fromRGB(96, 98, 106))
Plan.cylindre(c, 126, 4, C(0, -2, 0), "Pont", Color3.fromRGB(112, 116, 126))
Plan.cylindre(c, 78, 0.4, C(0, -0.16, 0), "Neon", ORANGE, true)
Plan.cylindre(c, 77.2, 0.4, C(0, -0.13, 0), "Beton", Color3.fromRGB(104, 107, 116), true)
Plan.cylindre(c, 48, 0.4, C(0, -0.1, 0), "Pont", Color3.fromRGB(140, 144, 154), true)

-- Mur d'enceinte et tribunes : 24 pans.
for i = 0, 23 do
	local pan = A(0, rad(i * 15), 0)
	local e = i % 2 * 0.04 -- deux pans voisins se recouvrent sans scintiller
	Plan.piece(c, "Mur", pan * C(0, 0, RAYON), V(1.03, 1, 1))
	Plan.barriere(c, V(16.6, 40, 1), pan * C(0, 32, RAYON))
	-- Balcon des pilotes, puis gradins.
	Plan.bloc(c, V(20, 1, 14), pan * C(0, 11.5 - e, RAYON + 7.6), "Pont", Color3.fromRGB(104, 108, 118))
	if i % 2 == 0 then
		Plan.piece(c, "Rambarde", pan * C(0, 12, RAYON + 1.8), V(2, 1, 1))
	else
		Plan.piece(c, "Rambarde", pan * C(-4.2, 12, RAYON + 1.8))
		Plan.piece(c, "Rambarde", pan * C(4.2, 12, RAYON + 1.8))
	end
	for k = 0, 3 do
		Plan.bloc(c, V(22 + k * 1.2, 4, 4.5), pan * C(0, 13 + k * 3 - e, RAYON + 16.8 + k * 4.4), "Beton", if k % 2 == 0 then SOMBRE else Color3.fromRGB(112, 118, 132))
		if (i + k) % 3 == 0 then
			Plan.bloc(c, V(12, 0.3, 0.3), pan * C(0, 14.6 + k * 3, RAYON + 14.5 + k * 4.4), "Neon", ORANGE, true)
		end
	end
	Plan.bloc(c, V(26, 30, 3), pan * C(0, 15 - e, RAYON + 35.5 + e), "Blindage", SOMBRE)
end

-- Six pattes géantes plantées derrière les tribunes, griffes au-dessus du combat.
for i = 0, 5 do
	local axe = A(0, rad(i * 60 + 30), 0)
	Plan.patte(c, (axe * C(0, 24, RAYON + 34)).Position, (axe * C(0, 33, RAYON - 14)).Position, 9, false, 0.5)
	Plan.piece(c, "Pilier", axe * C(0, 9, RAYON + 36), V(2.4, 1.2, 2.4), { Leger = true })
	-- Projecteurs entre les pattes.
	local mat = A(0, rad(i * 60), 0) * C(0, 12, RAYON + 15)
	Plan.piece(c, "Projecteur", mat, 1.1)
	if i % 2 == 0 then
		Plan.lampe(c, (mat * C(0, 24, -1)).Position, Plan.Froid, 60, 1.1, { Vers = V(0, 0, 0), Angle = 80 })
	end
end

-- Au centre, le plateau ; autour, de quoi se cacher : six murets bas, six piliers.
Plan.piece(c, "Plateforme", C(0, 0, 0), V(1.45, 1, 1.45))
Plan.lampe(c, V(0, 5, 0), ORANGE, 20, 1)
for i = 0, 5 do
	local axe = A(0, rad(i * 60), 0)
	Plan.piece(c, "Pilier", axe * C(0, 0, 41), 0.85)
	Plan.piece(c, "Barriere", axe * A(0, rad(30), 0) * C(0, 0, 32))
	if i % 2 == 0 then
		Plan.piece(c, "Caisse", axe * C(5.4, 0, 42.5) * A(0, 0.3, 0))
	else
		Plan.piece(c, "Caisse", axe * C(-5.6, 0, 40) * A(0, -0.2, 0))
	end
	table.insert(c.Departs, Plan.autour(i * 60 + 30, 50))
	table.insert(c.Pilotes, Plan.autour(i * 60 + 30, RAYON + 7, 12))
	table.insert(c.Largages, Plan.autour(i * 60 + 15, 30).Position)
	table.insert(c.Largages, Plan.autour(i * 60 + 48, 49).Position)
end

c.Ambiance = {
	Heure = 15,
	Latitude = 34,
	Force = 2.6,
	Ambiant = Color3.fromRGB(48, 53, 68),
	Dehors = Color3.fromRGB(76, 84, 104),
	Soleil = Color3.fromRGB(30, 18, 5),
	Exposition = -0.05,
	Air = { Densite = 0.26, Decalage = 0.1, Couleur = Color3.fromRGB(150, 158, 178), Fond = Color3.fromRGB(120, 95, 100), Eclat = 0.2, Brume = 1 },
	Teinte = { Contraste = 0.12, Saturation = 0.12, Couleur = Color3.fromRGB(255, 255, 255) },
	Eclat = 0.35,
}
return c
