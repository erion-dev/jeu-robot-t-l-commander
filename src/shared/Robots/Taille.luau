--!strict
-- Taille d'un robot : 1 d'ordinaire, `Boss` pour le géant du combat de boss. Écrite sur son modèle (attribut `Taille`, absent : 1).
-- Tout ce qui se mesure depuis un robot (zones, allonge, hauteur de marche, caméra) se multiplie par elle.

local Modifs = require(script.Parent.Modifs)

local Taille = {}

-- Son ventre passe au-dessus des autres robots, et il tient sous les plafonds les plus bas.
Taille.Boss = 2.8

-- Le géant : lourd et lent à tourner, mais ses pas sont grands. Il ne vole presque pas : il saute, et le sol tremble quand il retombe.
Taille.Geant = {
	Vitesse = 1.25, -- fois celle d'un robot
	Course = 1.6, -- en courant
	Rotation = 0.85,
	Acceleration = 0.9,
	Elan = 1.8, -- vitesse de son élan
	Force = 1.7, -- dégâts de tout ce qu'il fait
	Pince = 1.6, -- en plus, pour ses pinces
	Autour = 9, -- studs : sa pince frappe aussi ceux qui sont si près de sa cible
	Onde = 2, -- rayon de l'onde de choc quand il retombe, fois celui d'un robot
	Poussee = 0.12, -- part de la poussée qu'il reçoit
	Choc = 0.3, -- part de l'équilibre qu'il perd
	-- Blessé (tête ou corps à ce qui reste, en pour cent), il enrage jusqu'à la fin : plus rapide, plus fort, des coups plus serrés.
	Rage = { Tete = 50, Corps = 35, Vitesse = 1.15, Force = 1.2, Recharge = 0.75 },
	-- Il marche sur ceux qui restent sous lui : à moins de `Rayon` studs (fois sa taille), dès cette vitesse, une fois par `Repit` secondes.
	Pietine = { Rayon = 4.2, Vitesse = 8, Repit = 1, Corps = 4, Choc = 12, Poussee = 16 },
	Turbos = { Nom = "Géant", Plus = "", Moins = "", Vol = 0.5, Plafond = 12, Montee = 8, Saut = 31, Repos = 3.4, Plein = 5 } :: Modifs.Turbos,
	Marge = 6, -- studs entre le centre d'un robot et ses pieds, à peu près : un géant frappe de plus loin, et se touche de plus loin
}

function Taille.de(modele: Instance?): number
	local k = if modele then modele:GetAttribute("Taille") else nil
	return if typeof(k) == "number" and k > 0 then k else 1
end

function Taille.enrage(tete: number, corps: number): boolean
	return tete <= Taille.Geant.Rage.Tete or corps <= Taille.Geant.Rage.Corps
end

-- Combien de fois plus loin se tient la caméra derrière un robot de cette taille : un peu moins que lui, pour qu'il en impose.
function Taille.recul(k: number): number
	return 1 + (k - 1) * 0.85
end

-- Du premier robot au second, de pied à pied : pour deux robots de même taille, c'est l'écart de leurs centres. `hauteur` : celle du
-- centre d'un robot ordinaire (Arachnide.Racine.Hauteur).
function Taille.ecart(a: Vector3, ka: number, b: Vector3, kb: number, hauteur: number): Vector3
	return b - a - Vector3.new(0, hauteur * (kb - ka), 0)
end

-- Portée d'un geste de taille `ka` sur un robot de taille `kb`, d'après la portée entre deux robots ordinaires.
function Taille.portee(portee: number, ka: number, kb: number): number
	return (portee - Taille.Geant.Marge) * ka + Taille.Geant.Marge * kb
end

return Taille
