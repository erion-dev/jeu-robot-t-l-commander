--!strict
-- L'arène : un colisée blindé en plein jour, que six pattes géantes tiennent comme une pince.

local Plan = require(script.Parent.Plan)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local rad = math.rad
local SOMBRE, ORANGE = Plan.Sombre, Plan.Orange
local RAYON = 118 -- face intérieure des murs
local PANS = 42

local c = Plan.carte("Arene", "L'ARÈNE", "Les tremplins t'envoient en l'air", V(3000, 0, 0), { Rayon = RAYON - 1.2 }, RAYON + 13, 104)

-- Sol en anneaux : plaques, béton, plaques claires autour du plateau.
Plan.bloc(c, V(340, 4, 340), C(0, -2.2, 0), "Beton", Color3.fromRGB(96, 98, 106))
Plan.cylindre(c, 239, 4, C(0, -2, 0), "Pont", Color3.fromRGB(112, 116, 126))
Plan.cylindre(c, 152, 0.4, C(0, -0.16, 0), "Neon", ORANGE, true)
Plan.cylindre(c, 151.2, 0.4, C(0, -0.13, 0), "Beton", Color3.fromRGB(104, 107, 116), true)
Plan.cylindre(c, 78, 0.4, C(0, -0.1, 0), "Pont", Color3.fromRGB(140, 144, 154), true)

-- Mur d'enceinte et tribunes.
for i = 0, PANS - 1 do
	local pan = A(0, rad(i * 360 / PANS), 0)
	local e = i % 2 * 0.04 -- deux pans voisins se recouvrent sans scintiller
	Plan.piece(c, "Mur", pan * C(0, 0, RAYON), V(1.1, 1, 1))
	Plan.barriere(c, V(18, 40, 1), pan * C(0, 32, RAYON))
	-- Balcon des pilotes, puis gradins.
	Plan.bloc(c, V(21, 1, 14), pan * C(0, 11.5 - e, RAYON + 7.6), "Pont", Color3.fromRGB(104, 108, 118))
	if i % 2 == 0 then
		Plan.piece(c, "Rambarde", pan * C(0, 12, RAYON + 1.8), V(2.24, 1, 1))
	else
		Plan.piece(c, "Rambarde", pan * C(-4.5, 12, RAYON + 1.8), V(1.12, 1, 1))
		Plan.piece(c, "Rambarde", pan * C(4.5, 12, RAYON + 1.8), V(1.12, 1, 1))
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
	Plan.patte(c, (axe * C(0, 24, RAYON + 34)).Position, (axe * C(0, 33, RAYON - 16)).Position, 9.6, false, 0.5)
	Plan.piece(c, "Pilier", axe * C(0, 9, RAYON + 36), V(2.4, 1.2, 2.4), { Leger = true })
	-- Projecteurs entre les pattes.
	local mat = A(0, rad(i * 60), 0) * C(0, 12, RAYON + 15)
	Plan.piece(c, "Projecteur", mat, 1.1)
	if i % 2 == 0 then
		Plan.lampe(c, (mat * C(0, 24, -1)).Position, Plan.Froid, 60, 1.2, { Vers = (mat * C(0, -12, -40)).Position, Angle = 90 })
	end
end

-- Au centre, le plateau ; autour, trois ceintures d'abris : murets, piliers, puis trois petits plateaux et trois barrages.
Plan.piece(c, "Plateforme", C(0, 0, 0), V(2.1, 1, 2.1))
Plan.lampe(c, V(0, 5, 0), ORANGE, 24, 1)
for i = 0, 5 do
	local axe = A(0, rad(i * 60), 0)
	local entre = axe * A(0, rad(30), 0)
	Plan.piece(c, "Barriere", entre * C(0, 0, 45), 1.3)
	Plan.piece(c, "Pilier", axe * C(0, 0, 63), 1.15)
	if i % 2 == 0 then
		Plan.piece(c, "Caisse", axe * C(7.2, 0, 65) * A(0, 0.3, 0), 1.3)
		-- Petit plateau, un pilier derrière.
		Plan.piece(c, "Plateforme", axe * C(0, 0, 94), V(1.2, 1, 1.2))
		Plan.piece(c, "Barriere", axe * C(20, 0, 87) * A(0, rad(62), 0), 1.3)
	else
		Plan.piece(c, "Caisse", axe * C(-7.4, 0, 62) * A(0, -0.2, 0), 1.3)
		-- Barrage : deux conteneurs en chicane.
		Plan.piece(c, "Conteneur", axe * C(-9.5, 0, 90) * A(0, rad(74), 0), 1.2, { Teinte = SOMBRE:Lerp(Color3.new(1, 1, 1), 0.55) })
		Plan.piece(c, "Conteneur", axe * C(15.5, 0, 98) * A(0, rad(100), 0), 1.2, { Teinte = SOMBRE:Lerp(Color3.new(1, 1, 1), 0.4) })
		Plan.piece(c, "Caisse", axe * C(5.5, 0, 85) * A(0, 0.5, 0), 1.25)
	end
	Plan.piece(c, "Pilier", entre * C(0, 0, 80), 1.05)
	Plan.tremplin(c, (entre * C(0, 0, 63)).Position, if i % 2 == 0 then ORANGE else Plan.Bleu)
	table.insert(c.Departs, Plan.autour(i * 60 + 30, 102))
	table.insert(c.Pilotes, Plan.autour(i * 60 + 30, RAYON + 7, 12))
	table.insert(c.Largages, Plan.autour(i * 60, 47).Position)
	table.insert(c.Largages, Plan.autour(i * 60 + 42, 71).Position)
end

c.Ambiance = {
	Rayons = 0.06, -- du soleil, devant les bords
	Echo = "Arena",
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
	Son = "FondArene",
}
return Plan.agrandir(c, 2)
