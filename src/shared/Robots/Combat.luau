--!strict
-- Règles du combat, communes au serveur (qui décide) et aux écrans (qui montrent). Calcul pur, testé hors de Roblox.

local Combat = {
	Vie = 100,
	ViePatte = 40,
	DegatsCorps = 20, -- tir dans le corps ou la tête
	DegatsPatte = 22, -- tir dans une patte : deux tirs l'arrachent...
	DegatsPatteCorps = 6, -- ...et abîment un peu le robot
	DegatsArrachee = 8, -- en plus, quand une patte part
	Recharge = 1.2, -- secondes entre deux tirs
	Vitesse = 170, -- studs par seconde
	Rayon = 0.5,
	Duree = 2.5,
	PorteeArracher = 13, -- distance entre les deux robots
	RechargeArracher = 4,
	EquilibreArracher = 25, -- effort demandé à celui qui arrache
	Retour = 5, -- secondes avant de réapparaître
	Protection = 3,
	HauteurBouche = 6, -- au-dessus du centre de la racine
	LongueurBouche = 5.5,
}

local AVANCE = 0.15 -- secondes d'avance acceptées (délai du réseau), jamais cumulées
local ECART_BOUCHE = 7

function Combat.direction(lacet: number, site: number): Vector3
	return Vector3.new(-math.sin(lacet) * math.cos(site), math.sin(site), -math.cos(lacet) * math.cos(site))
end

function Combat.tourelle(racine: Vector3): Vector3
	return racine + Vector3.new(0, Combat.HauteurBouche, 0)
end

local function fini(v: any): boolean
	return typeof(v) == "Vector3" and v.Magnitude < 1e5 -- faux aussi pour NaN
end

-- Tir demandé par un joueur : direction et départ sûrs, ou nil si la demande n'a pas de sens.
function Combat.valider(racine: Vector3, origine: any, direction: any): (Vector3?, Vector3?)
	if not (fini(origine) and fini(direction) and direction.Magnitude > 0.5) then
		return nil, nil
	end
	local d = direction.Unit
	local bouche = Combat.tourelle(racine) + d * Combat.LongueurBouche
	return if (origine - bouche).Magnitude <= ECART_BOUCHE then origine else bouche, d
end

-- Cadence : renvoie le prochain moment permis, ou nil si c'est trop tôt.
function Combat.recharger(maintenant: number, prochain: number, recharge: number): number?
	if maintenant < prochain - AVANCE then
		return nil
	end
	return math.max(maintenant, prochain) + recharge
end

-- État des pattes en texte, un chiffre par patte : 0 = arrachée, 9 = intacte.
function Combat.texte(vies: { number }): string
	local t = ""
	for _, vie in vies do
		t ..= tostring(math.clamp(math.ceil(vie / Combat.ViePatte * 9), 0, 9))
	end
	return t
end

return Combat
