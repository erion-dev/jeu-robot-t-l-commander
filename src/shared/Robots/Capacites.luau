--!strict
-- Ce que chaque robot est seul à savoir faire (Modifs.Chassis) : l'arachnide lance un filet, le scorpion un harpon, le crabe ferme sa
-- carapace. Réglages et calcul pur, communs au serveur (CapaciteService) et aux écrans, testés hors de Roblox.

local Modifs = require(script.Parent.Modifs)

local Capacites = {}

-- `Repos` : secondes avant de pouvoir recommencer. `Rate` : part de ce temps quand elle n'a touché personne.
Capacites.Filet = {
	Nom = "Filet", Icone = "Filet", Texte = "Filet : ralentit et cloue au sol", Repos = 10, Rate = 0.7,
	Vitesse = 105, Portee = 72, Rayon = 1.7,
	Duree = 2.4, -- secondes empêtré
	Allure = 0.4, -- vitesse qui reste ; ni saut, ni vol, ni dash
	Geant = { Duree = 1.4, Allure = 0.75 }, -- trop petit pour lui
	Corps = 4, Choc = 12,
}
Capacites.Harpon = {
	Nom = "Harpon", Icone = "Harpon", Texte = "Harpon : attire l'autre, ou t'emmène", Repos = 9, Rate = 0.55,
	Vitesse = 135, Portee = 56, Rayon = 1.1,
	Traction = 58, -- studs par seconde, celui qui est tiré
	Arret = 9.6, -- distance où la chaîne lâche, entre deux robots
	Accroche = 4.5, -- pareil, quand il s'est accroché au décor
	Pres = 9, -- décor plus près que ça : rien à grimper
	Duree = 1.2, -- secondes de traction au plus
	Corps = 5, Choc = 14,
}
Capacites.Carapace = {
	Nom = "Carapace", Icone = "Carapace", Texte = "Carapace : encaisse, puis renvoie tout", Repos = 12, Rate = 0.6,
	Duree = 2.2, Minimum = 0.45, -- on peut la rouvrir après ce temps
	Subit = 0.14, -- part des dégâts qui passe
	Bouscule = 0.15, -- pareil, pour ce qui pousse ou déséquilibre
	Renvoi = 0.6, -- force d'un tir renvoyé
	Souffle = 13, -- portée de l'onde quand elle s'ouvre
	Corps = 5, Rendu = 0.6, RenduMax = 22, -- dégâts de l'onde : ceux-là, plus une part de ce qu'elle a encaissé
	Choc = { 16, 40 }, Poussee = { 16, 34 }, -- à vide, et quand elle a tout encaissé
}

export type Genre = "Filet" | "Harpon" | "Carapace"

function Capacites.de(e: Modifs.Equipement): Genre
	return Modifs.chassis(e).Capacite :: Genre
end

-- Ce que rend la carapace qui s'ouvre après avoir encaissé `stocke` dégâts : dégâts, choc et poussée.
function Capacites.onde(stocke: number): (number, number, number)
	local x = Capacites.Carapace
	local rendu = math.min(stocke * x.Rendu, x.RenduMax)
	local part = rendu / x.RenduMax
	return x.Corps + rendu, x.Choc[1] + (x.Choc[2] - x.Choc[1]) * part, x.Poussee[1] + (x.Poussee[2] - x.Poussee[1]) * part
end

-- Un tir qui frappe la carapace repart vers celui qui l'a tiré, un peu de travers. `a`, `b` : hasard, de -1 à 1.
function Capacites.ricochet(direction: Vector3, a: number, b: number): Vector3
	local retour = -direction
	local cote = retour:Cross(Vector3.yAxis)
	cote = if cote.Magnitude > 1e-3 then cote.Unit else Vector3.xAxis
	return (retour + cote * a * 0.09 + Vector3.new(0, math.abs(b) * 0.07, 0)).Unit
end

-- Vitesse vers le haut qui monte de `hauteur` studs : pour atteindre un point accroché plus haut que soi. 0 : pas la peine de sauter.
function Capacites.lever(hauteur: number, pesanteur: number): number
	return if hauteur < 2.5 then 0 else math.min(math.sqrt(2 * pesanteur * (hauteur + 3)), 44)
end

return Capacites
