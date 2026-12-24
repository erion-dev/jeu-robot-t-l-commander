--!strict
-- Niveaux du robot IA, du plus facile au plus dur. Le menu les montre, IAService les applique.

export type Niveau = {
	Nom: string,
	Texte: string,
	Couleur: Color3,
	Tir: number, -- secondes entre deux salves de laser
	Coup: number, -- secondes entre deux coups
	Prise: number, -- secondes entre deux essais d'arrachage
	Garde: number, -- chance de bloquer après un coup reçu
	Erreur: number, -- radians, écart maximum de visée
	Rotation: number, -- radians par seconde
	ViseTete: number, -- part des coups portés à la tête
	Force: number, -- dégâts multipliés
	Allure: number, -- part de la vitesse normale
	Pause: number, -- secondes entre deux charges
	Charge: number, -- durée d'une charge
	Dash: number, -- secondes entre deux élans
	Saut: number, -- secondes entre deux sauts pour t'écraser
	Modifs: number, -- chance que chaque pièce de son robot soit une modification
	Capacite: number, -- chance de se servir de sa capacité quand il le peut
}

local niveaux: { Niveau } = {
	{ Nom = "Facile", Texte = "Lent, maladroit, frappe doucement", Couleur = Color3.fromRGB(60, 165, 95),
		Tir = 14, Coup = 2.6, Prise = 20, Garde = 0.05, Erreur = 0.3, Rotation = 1, ViseTete = 0.15, Force = 0.6, Allure = 0.7, Pause = 16, Charge = 5, Dash = math.huge, Saut = math.huge, Modifs = 0, Capacite = 0 },
	{ Nom = "Normal", Texte = "Le robot que tu connais", Couleur = Color3.fromRGB(45, 110, 185),
		Tir = 8, Coup = 1.4, Prise = 9, Garde = 0.3, Erreur = 0.14, Rotation = 1.7, ViseTete = 0.35, Force = 1, Allure = 1, Pause = 10, Charge = 7, Dash = 10, Saut = 24, Modifs = 0.3, Capacite = 0.35 },
	{ Nom = "Difficile", Texte = "Bloque souvent, arrache vite", Couleur = Color3.fromRGB(205, 115, 25),
		Tir = 7, Coup = 1, Prise = 6, Garde = 0.5, Erreur = 0.07, Rotation = 2.4, ViseTete = 0.45, Force = 1.15, Allure = 1, Pause = 8, Charge = 7, Dash = 6, Saut = 14, Modifs = 0.5, Capacite = 0.6 },
	{ Nom = "Extrême", Texte = "Précis, brutal, ne te lâche pas", Couleur = Color3.fromRGB(205, 50, 42),
		Tir = 6.2, Coup = 0.75, Prise = 4, Garde = 0.7, Erreur = 0.03, Rotation = 3.2, ViseTete = 0.55, Force = 1.35, Allure = 1, Pause = 7, Charge = 6.5, Dash = 4, Saut = 9, Modifs = 0.7, Capacite = 0.85 },
}

return niveaux
