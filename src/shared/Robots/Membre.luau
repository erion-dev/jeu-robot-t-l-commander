--!strict
-- Patte arrachée ou robot détruit devenu un objet : tenu comme une massue, lancé, ou posé au sol. Même calcul pour le
-- serveur (qui juge) et les écrans (qui montrent). Calcul pur, testé hors de Roblox.
-- Repère de la patte : origine au milieu, -Z vers la pince, la hanche (la poignée) derrière.

local Membre = {
	Pesanteur = 40,
	Vitesse = 95, -- lancer, en studs par seconde
	Lever = 0.04, -- radians ajoutés vers le haut, pour compenser la chute
	Longueur = 7.2,
	Poignee = 3, -- distance du milieu à l'endroit tenu
	Duree = 45, -- secondes au sol avant de disparaître
	Maximum = 10, -- pattes dans l'arène en même temps
	-- Robot détruit : plus gros, moins nombreux, tenu par le bord du corps (`Poignee` : de la pince à son centre).
	Epave = { Poignee = 5.4, Rayon = 2, Large = 3, Duree = 40, Maximum = 3, Poussee = 1.7 },
	Rayon = 0.8, -- taille d'un objet en vol, pour ce qu'il touche
	LanceMax = 64, -- plus loin du centre, ou plus haut que HautMax : tombée sur le balcon, personne ne peut la prendre
	HautMax = 6,
	-- Lancer d'une patte ; une arme fait plus ou moins mal selon sa force (voir Armes).
	Jet = { Tete = 14, Corps = 18, Patte = 20, Choc = 30, Poussee = 18 },
}

type Mesures = { HancheVersGenou: Vector2, GenouVersCheville: Vector2 }

-- Place de chaque segment : la patte presque dépliée, un peu coudée au genou.
function Membre.segments(m: Mesures): { [string]: CFrame }
	local a, b = m.HancheVersGenou, m.GenouVersCheville
	local coude = -0.28
	local base = CFrame.new(0, 0, Membre.Longueur / 2) * CFrame.Angles(0, math.pi / 2, 0) -- X devient l'axe -Z
	local genou = base * CFrame.new(a.Magnitude, 0, 0)
	local cheville = genou * CFrame.Angles(0, 0, coude) * CFrame.new(b.Magnitude, 0, 0)
	return {
		Cuisse = base * CFrame.Angles(0, 0, -math.atan2(a.Y, a.X)),
		Tibia = genou * CFrame.Angles(0, 0, coude - math.atan2(b.Y, b.X)),
		Pince = cheville * CFrame.Angles(0, 0, math.pi / 2),
	}
end

-- Position et vitesse après `t` secondes de vol.
function Membre.vol(depart: Vector3, vitesse: Vector3, t: number): (Vector3, Vector3)
	local g = Vector3.new(0, -Membre.Pesanteur, 0)
	return depart + vitesse * t + g * (t * t / 2), vitesse + g * t
end

-- Vitesse à donner pour toucher `but` (robot IA).
function Membre.viser(depart: Vector3, but: Vector3): Vector3
	local t = math.max((but - depart).Magnitude / Membre.Vitesse, 0.05)
	return (but - depart) / t + Vector3.new(0, Membre.Pesanteur * t / 2, 0)
end

-- Rebond sur une surface ; nil : la patte s'arrête là. `lourd` : un robot entier rebondit à peine.
function Membre.rebond(vitesse: Vector3, normale: Vector3, lourd: boolean?): Vector3?
	local apres = (vitesse - normale * (2 * vitesse:Dot(normale))) * (if lourd then 0.24 else 0.38)
	return if normale.Y > 0.6 and vitesse.Magnitude < (if lourd then 60 else 30) then nil else apres
end

return Membre
