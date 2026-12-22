--!strict
-- Ce qu'une pince peut porter pour frapper : patte arrachée, armes tombées du ciel. Et la grenade, qu'on gagne.
-- Règles seulement : les formes sont modélisées par tools/modeles/armes.py. Repère comme dans Membre : origine au milieu,
-- -Z vers le bout, la poignée derrière (Z = 3), le tranchant vers -Y.

export type Arme = {
	Nom: string,
	Portee: number, -- distance maximum entre les deux robots
	Force: number, -- multiplie les coups de pince
	Patte: number, -- et encore une fois sur une patte
	Choc: number, -- équilibre perdu en plus
	Recharge: number,
	Coups: number, -- avant de se briser ; un lancer qui touche en use deux
	Bout: number, -- où est la pointe, pour le ruban de lumière
	Couleur: Color3,
}

local CYAN = Color3.fromRGB(70, 200, 255)
local ORANGE = Color3.fromRGB(255, 122, 24)
local ROUGE = Color3.fromRGB(255, 60, 40)

local Armes: { [string]: Arme } = {
	Patte = { Nom = "Patte", Portee = 15, Force = 1.5, Patte = 1, Choc = 0, Recharge = 0.9, Coups = 6, Bout = -3, Couleur = ORANGE },
	Epee = {
		Nom = "Épée plasma",
		Portee = 18,
		Force = 1.7,
		Patte = 1,
		Choc = 0,
		Recharge = 0.65,
		Coups = 12,
		Bout = -8,
		Couleur = CYAN,
	},
	Marteau = {
		Nom = "Marteau",
		Portee = 15,
		Force = 2.5,
		Patte = 0.8,
		Choc = 25,
		Recharge = 1.3,
		Coups = 8,
		Bout = -5,
		Couleur = ORANGE,
	},
	Hache = {
		Nom = "Hache",
		Portee = 16,
		Force = 1.6,
		Patte = 1.7, -- faite pour couper les pattes
		Choc = 8,
		Recharge = 1,
		Coups = 10,
		Bout = -5,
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
		Coups = 1,
		Bout = 1,
		Couleur = ROUGE,
	},
}

-- Celles qui tombent du ciel : un événement rare. Une toutes les `Delai` secondes, `Maximum` dans
-- l'arène (mains comprises).
local AuSol = { "Epee", "Marteau", "Hache" }

return { Liste = Armes, AuSol = AuSol, Maximum = 2, Delai = 120, Premiere = 60 }
