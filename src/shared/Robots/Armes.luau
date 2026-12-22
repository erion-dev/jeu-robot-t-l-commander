--!strict
-- Ce qu'une pince peut porter pour frapper : patte arrachée, robot détruit, armes tombées du ciel. Et la grenade, qu'on gagne.
-- Règles seulement : les formes sont modélisées par tools/modeles/armes.py, les mouvements dans Gestes. Repère comme dans
-- Membre : origine au milieu, -Z vers le bout, la poignée derrière (Z = 3), le tranchant vers -Y.

export type Arme = {
	Nom: string,
	Portee: number, -- distance maximum entre les deux robots
	Force: number, -- multiplie les coups de pince
	Patte: number, -- et encore une fois sur une patte
	Choc: number, -- équilibre perdu en plus
	Recharge: number,
	Duree: number, -- secondes du mouvement
	Contact: number, -- et moment où il touche
	Coups: number, -- avant de se briser ; un lancer qui touche en use deux
	Bout: number, -- où est la pointe, pour la traînée de lumière
	Lame: number?, -- longueur de cette traînée depuis la pointe ; nil : un simple ruban
	Special: string?, -- ce qu'elle seule sait faire, montré avec les touches
	Couleur: Color3,
}

local CYAN = Color3.fromRGB(70, 200, 255)
local ORANGE = Color3.fromRGB(255, 122, 24)
local ROUGE = Color3.fromRGB(255, 60, 40)

local Armes: { [string]: Arme } = {
	Patte = { Nom = "Patte", Portee = 15, Force = 1.5, Patte = 1, Choc = 0, Recharge = 0.9, Duree = 0.6, Contact = 0.18, Coups = 6, Bout = -3, Couleur = ORANGE },
	-- Robot détruit, tenu à deux pinces. Lancé, il renverse celui qu'il touche et explose : il ne sert qu'une fois.
	Epave = { Nom = "Carcasse", Portee = 15, Force = 2.2, Patte = 1, Choc = 25, Recharge = 1.4, Duree = 0.95, Contact = 0.33, Coups = 4, Bout = -2, Couleur = ORANGE },
	Epee = {
		Nom = "Épée plasma",
		Portee = 18,
		Force = 1.7,
		Patte = 1,
		Choc = 0,
		Recharge = 0.65,
		Duree = 0.52,
		Contact = 0.15,
		Coups = 12,
		Bout = -8,
		Lame = 8,
		Special = "lame de plasma",
		Couleur = CYAN,
	},
	Marteau = {
		Nom = "Marteau",
		Portee = 15,
		Force = 2.5,
		Patte = 0.8,
		Choc = 25,
		Recharge = 1.3,
		Duree = 1.05,
		Contact = 0.38,
		Coups = 8,
		Bout = -5,
		Lame = 3,
		Special = "séisme",
		Couleur = ORANGE,
	},
	Hache = {
		Nom = "Hache",
		Portee = 16,
		Force = 1.6,
		Patte = 1.7, -- faite pour couper les pattes
		Choc = 8,
		Recharge = 1,
		Duree = 0.85,
		Contact = 0.26,
		Coups = 10,
		Bout = -5,
		Lame = 4,
		Special = "tourbillon",
		Couleur = ROUGE,
	},
	-- Ne se porte pas : elle se lance (voir Combat.Grenade).
	Grenade = {
		Nom = "Grenade",
		Portee = 0,
		Force = 0,
		Patte = 0,
		Choc = 0,
		Recharge = 0,
		Duree = 0,
		Contact = 0,
		Coups = 1,
		Bout = 1,
		Couleur = ROUGE,
	},
}

return {
	Liste = Armes,
	-- Celles qui tombent du ciel : un événement rare. Une toutes les `Delai` secondes, `Maximum` dans
	-- l'arène (mains comprises).
	AuSol = { "Epee", "Marteau", "Hache" },
	Maximum = 2,
	Delai = 120,
	Premiere = 60,
	-- Le troisième coup d'une série, propre à chaque arme.
	-- Épée : un croissant de plasma part droit devant et traverse les robots.
	Plasma = { Vitesse = 80, Portee = 52, Largeur = 5.5, Corps = 16, Choc = 16, Poussee = 15 },
	-- Marteau : chaque coup secoue le sol à `Avant` studs du robot ; le troisième (`Lourd`) renverse ceux qui ne se gardent pas.
	Seisme = { Avant = 12, Rayon = 8, RayonLourd = 14, Corps = 7, Patte = 10, Choc = 24, Poussee = 16 },
	-- Hache : un tour complet, qui coupe net la patte la plus proche de chaque robot.
	Tourbillon = { Rayon = 15, Corps = 8, Choc = 18, Poussee = 12 },
}
