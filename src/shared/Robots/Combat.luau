--!strict
-- Règles du combat, communes au serveur (qui décide) et aux écrans (qui montrent). Calcul pur, testé hors de Roblox.
-- Ce que chaque modification y change est dans Modifs.

local Modifs = require(script.Parent.Modifs)

local Combat = {
	-- Vie de chaque partie. Le robot n'est détruit que quand sa tête est cassée ; corps cassé, la tête
	-- n'est plus protégée et prend plus de dégâts.
	Tete = 100,
	Corps = 100,
	ViePatte = 40,
	TeteExposee = 1.5,
	-- Laser : il chauffe (lumière sur le canon), puis tire une salve, au choix du pilote.
	Chauffe = 0.45,
	Rafale = { Degats = { Tete = 6, Corps = 7, Patte = 7, Vitre = 9 }, Poussee = 2.6 }, -- `Poussee` : le robot touché recule à chaque tir
	Continu = { Coups = 18, Ecart = 0.1, Degats = { Tete = 1.7, Corps = 2, Patte = 2, Vitre = 2.5 }, Poussee = 0.8 }, -- 1,8 seconde
	PorteeContinu = 140,
	-- Écraser un robot en retombant : `Direct` dessus, `Onde` autour du point de chute.
	ChuteMin = 7.5, -- hauteur minimum : un saut simple (5 studs) ne suffit pas, il faut voler
	ChuteLune = 0.34, -- pareil sur la Lune, où l'on monte encore plus haut
	ChuteEau = 0.45, -- part de la hauteur qui compte sous l'eau : un seul saut n'y suffit pas non plus
	Direct = { Rayon = 5.5, Tete = 20, Corps = 16, Vitre = 24, Choc = 40 },
	Onde = { Rayon = 11, Corps = 7, Patte = 12, Choc = 22, Poussee = 14 },
	Coup = { Tete = 5, Corps = 11, Patte = 14, Vitre = 15 }, -- une série de trois sur la même patte l'arrache
	-- La vitre autour du pilote, à l'arrière (un robot IA n'en a pas). Brisée, le pilote est à découvert : un coup, un tir ou un choc de ce
	-- côté le tue, et une pince l'attrape dans son siège. Le robot reste alors là, vide : une épave qui a toutes ses pattes.
	-- `Charge` : percuté de ce côté ; `Prise`, `Large` : jusqu'où la pince l'attrape ; `Repit` : secondes où rien ne lui arrive, une fois la
	-- vitre brisée : la même salve ne le tue jamais. Il faut huit coups de pince dans le dos, ou trois salves de laser.
	Vitre = { Vie = 130, Charge = 16, Prise = 12.5, Large = 4.4, Repit = 0.7 },
	DegatsArrachee = 8, -- au corps, quand une patte part
	-- Garde : les pinces levées devant, ou au-dessus en regardant vers le haut, arrêtent presque tout, sauf une prise.
	SiteHaut = 0.4, -- regard (radians) à partir duquel la garde passe au-dessus
	Parade = 0.2, -- part des dégâts qui passe
	ChocParade = 9, -- équilibre perdu à chaque coup bloqué
	AllureGarde = 0.5,
	-- Vie du bouclier : chaque coup arrêté en enlève. Vide, il se brise et le robot est sonné, sans défense.
	Bouclier = {
		Vie = 100,
		Usure = 1.5, -- points perdus par point de dégât arrêté : une demi-douzaine de coups de pince le brise
		Pause = 1.5, -- secondes sans rien arrêter avant qu'il se recharge
		Plein = 8, -- secondes pour se recharger en entier ; en garde, il ne se recharge pas
		Retour = 35, -- brisé, on ne peut le relever qu'à partir de là
		Etourdi = 2.2, -- secondes sans pouvoir bouger ni frapper
		Reste = 45, -- équilibre rendu : un robot sonné ne tombe pas en plus
	},
	-- Chaque coup et chaque laser chauffe le robot. Une dizaine de coups sans s'arrêter, et il surchauffe : plus de coups ni de laser, deux
	-- secondes environ. Tout le reste marche : bouger, voler, s'élancer, bloquer, saisir, lancer. Un instant sans attaquer suffit à refroidir.
	Surchauffe = {
		Max = 100,
		Coup = 9,
		Lourd = 14, -- le troisième d'une série
		Laser = 20, -- il a déjà son propre temps de recharge
		Pause = 0.8, -- secondes sans attaquer avant qu'il refroidisse : un peu plus qu'entre deux coups de pince
		Froid = 45, -- points perdus par seconde
		Retour = 45, -- en surchauffe, il n'attaque de nouveau qu'une fois redescendu là
	},
	Vitesse = 450, -- studs par seconde
	Rayon = 0.5,
	Duree = 2.5,
	-- Coups de pince ; le troisième d'une série est lourd.
	PorteeCoup = 12, -- distance entre les deux robots
	RechargeCoup = 0.7,
	DureeCoup = 0.45,
	ContactCoup = 0.16, -- la pince met un instant à arriver ; pour les armes, voir Armes
	ElanPrise = 11, -- le robot se jette sur la patte qu'il saisit (studs par seconde)
	ChocCoup = 10,
	Poussee = 13, -- studs par seconde
	Lourd = 1.8,
	SerieMax = 0.9, -- secondes, une fois la recharge finie, pour enchaîner le coup suivant d'une série
	-- Arracher : tant qu'on appuie, la pince reste tendue et ouverte. Elle se referme sur une patte
	-- qu'elle touche, tire, puis l'arrache si la cible ne s'est pas dégagée et si on n'a pas lâché.
	PinceMin = 2.5, -- la pince attrape entre ces deux distances devant le robot...
	PinceMax = 8,
	RayonPince = 3.6, -- ...et jusqu'à cet écart de côté
	RayonRamasser = 4.5, -- pour une patte posée au sol
	PorteeRompue = 18,
	-- Arracher d'un coup en s'élançant en arrière : tout de suite, et plus violent.
	Dechirure = { Corps = 10, Choc = 25 },
	-- Percuter un robot pendant un élan.
	Charge = { Portee = 10.6, Corps = 12, Patte = 10, Choc = 25, Poussee = 20, Duree = 0.6 },
	-- Grenade : gagnée toutes les `Serie` destructions sans être détruit. Tout ce qui est à moins de `Plein` est détruit.
	Grenade = {
		Serie = 3,
		Maximum = 2,
		Vitesse = 58,
		Lever = 0.16,
		Meche = 4, -- secondes en vol, si elle ne touche rien
		Colle = 1.6, -- secondes une fois collée à un robot, un mur ou au sol
		Plein = 11,
		Rayon = 26,
		Reste = 0.3, -- part des dégâts au bord
		Parade = 0.45, -- la garde n'en arrête que la moitié
		Degats = { Tete = 105, Corps = 80, Patte = 45, Vitre = 60 },
		Choc = 80,
		Poussee = 22,
	},
	DureePrise = 1.1,
	RechargeArracher = 2.5,
	EquilibreArracher = 15, -- effort demandé à celui qui arrache
	-- Se remettre une patte arrachée, la sienne ou celle d'un autre : tenue, ou au sol à moins de `Portee`.
	Remise = { Vie = 30, Portee = 10, Pause = 0.45 }, -- `Pause` : secondes sans pouvoir frapper
	-- Épave dans laquelle un pilote à pied remonte (à moins de `Portee`) : juste assez de vie pour rejouer un peu. Il lui faut `Pattes`
	-- pattes et tenir debout : s'il en manque, elle reprend celles qui traînent autour. Détruite, elle explose pour de bon et ne rapporte rien.
	-- Elle n'a pas de bouclier. La sienne n'est prête que `Sienne` secondes après en être sorti ; celle d'un autre, tout de suite.
	Carcasse = { Tete = 45, Corps = 45, Patte = 24, Pattes = 4, Portee = 9, Autour = 16, Protection = 3, Sienne = 7 },
	Retour = 5, -- secondes avant qu'un robot IA détruit soit remplacé
	Protection = 3,
	HauteurBouche = 4.4, -- au-dessus du centre de la racine
	LongueurBouche = 3.5,
}

export type Bouclier = { Vie: number, Casse: boolean, Coup: number, Brise: number }

function Combat.bouclier(): Bouclier
	return { Vie = Combat.Bouclier.Vie, Casse = false, Coup = -math.huge, Brise = -math.huge }
end

-- Le bouclier arrête un coup de cette force. Renvoie vrai s'il se brise.
function Combat.userBouclier(b: Bouclier, degats: number, maintenant: number): boolean
	if b.Casse or degats <= 0 then
		return false
	end
	b.Coup = maintenant
	b.Vie = math.max(0, b.Vie - degats * Combat.Bouclier.Usure)
	if b.Vie > 0 then
		return false
	end
	b.Casse, b.Brise = true, maintenant
	return true
end

function Combat.rechargerBouclier(b: Bouclier, enGarde: boolean, maintenant: number, dt: number)
	local x = Combat.Bouclier
	if enGarde or maintenant - b.Coup < x.Pause or (b.Casse and maintenant - b.Brise < x.Etourdi) then
		return
	end
	b.Vie = math.min(x.Vie, b.Vie + x.Vie / x.Plein * dt)
	if b.Vie >= x.Retour then
		b.Casse = false
	end
end

export type Chaleur = { Niveau: number, Trop: boolean, Dernier: number }

function Combat.chaleur(): Chaleur
	return { Niveau = 0, Trop = false, Dernier = -math.huge }
end

-- Une attaque acceptée chauffe le robot : elle va toujours au bout, même si c'est elle qui le fait surchauffer.
function Combat.echauffer(c: Chaleur, force: number, maintenant: number)
	c.Niveau = math.min(Combat.Surchauffe.Max, c.Niveau + force)
	c.Dernier = maintenant
	c.Trop = c.Trop or c.Niveau >= Combat.Surchauffe.Max
end

function Combat.refroidir(c: Chaleur, maintenant: number, dt: number)
	local x = Combat.Surchauffe
	if maintenant - c.Dernier >= x.Pause then
		c.Niveau = math.max(0, c.Niveau - x.Froid * dt)
		c.Trop = c.Trop and c.Niveau > x.Retour
	end
end

local AVANCE = 0.15 -- secondes d'avance acceptées (délai du réseau), jamais cumulées
local ECART_BOUCHE = 7

function Combat.direction(lacet: number, site: number): Vector3
	return Vector3.new(-math.sin(lacet) * math.cos(site), math.sin(site), -math.cos(lacet) * math.cos(site))
end

-- `taille` : celle du robot (voir Taille) ; absente : 1.
function Combat.tourelle(racine: Vector3, taille: number?): Vector3
	return racine + Vector3.new(0, Combat.HauteurBouche * (taille or 1), 0)
end

local function fini(v: any): boolean
	return typeof(v) == "Vector3" and v.Magnitude < 1e5 -- faux aussi pour NaN
end

-- Tir demandé par un joueur : direction et départ sûrs, ou nil si la demande n'a pas de sens.
function Combat.valider(racine: Vector3, origine: any, direction: any, taille: number?): (Vector3?, Vector3?)
	if not (fini(origine) and fini(direction) and direction.Magnitude > 0.5) then
		return nil, nil
	end
	local d = direction.Unit
	local k = taille or 1
	local bouche = Combat.tourelle(racine, k) + d * Combat.LongueurBouche * k
	return if (origine - bouche).Magnitude <= ECART_BOUCHE * k then origine else bouche, d
end

-- Cadence : renvoie le prochain moment permis, ou nil si c'est trop tôt.
function Combat.recharger(maintenant: number, prochain: number, recharge: number): number?
	if maintenant < prochain - AVANCE then
		return nil
	end
	return math.max(maintenant, prochain) + recharge
end

-- Salve de laser. Le nombre de coups et leur rythme sont comptés ici, pour l'écran et pour le serveur.
export type Mode = "Rafale" | "Continu"
-- `canon` : celui du robot (Modifs) ; il règle la rafale et le temps de recharge.
export type Salve = { Mode: Mode, Debut: number, Coups: number, Ecart: number, Prochain: number, Fin: number }
function Combat.salve(mode: Mode, maintenant: number, canon: Modifs.Canon): Salve
	local debut = maintenant + Combat.Chauffe
	local coups = if mode == "Continu" then Combat.Continu.Coups else canon.Coups
	local ecart = if mode == "Continu" then Combat.Continu.Ecart else canon.Ecart
	return { Mode = mode, Debut = debut, Coups = coups, Ecart = ecart, Prochain = debut, Fin = debut + coups * ecart }
end

-- Prend un coup de la salve s'il est temps. `avance` : secondes de tolérance (délai du réseau).
function Combat.coupSuivant(s: Salve, maintenant: number, avance: number): boolean
	if s.Coups <= 0 or maintenant < s.Prochain - avance then
		return false
	end
	s.Coups -= 1
	s.Prochain += s.Ecart
	return true
end

-- Force d'un écrasement selon la hauteur du saut au-dessus du sol ; nil : trop bas pour faire mal.
function Combat.ecrasement(chute: number): number?
	return if chute < Combat.ChuteMin then nil else math.clamp(chute / 10, 0.7, 1.4)
end

-- Patte qui frappe ou saisit vers `lacet` (repère du robot, 0 = devant) : une des deux mieux placées,
-- en alternant. `pieds` : place de chaque pied ; nil s'il n'a plus de patte. `outils` (voir Modifs) : pour frapper, une patte outillée
-- passe avant ses voisines ; pour saisir (`saisie`), seules les pinces comptent.
local AVANT_OUTIL = 0.5
function Combat.bras(pieds: { Vector3 }, absentes: { boolean }, lacet: number, alterne: boolean, outils: string?, saisie: boolean?): number?
	local vers = Combat.direction(lacet, 0)
	local premier: number?, second: number? = nil, nil
	local p1, p2 = -math.huge, -math.huge
	for i, pied in pieds do
		local outil = Modifs.outil(outils, i)
		if not absentes[i] and not (saisie and outil) then
			local score = pied.Unit:Dot(vers) + (if outil then AVANT_OUTIL else 0)
			if score > p1 then
				second, p2 = premier, p1
				premier, p1 = i, score
			elseif score > p2 then
				second, p2 = i, score
			end
		end
	end
	return if alterne and second and p2 > 0.3 then second else premier
end

-- Distance entre un point et la pince tendue vers `lacet`, vue de dessus.
function Combat.ecartPince(moi: Vector3, lacet: number, point: Vector3): number
	local d = Combat.direction(lacet, 0)
	local vers = Vector3.new(point.X - moi.X, 0, point.Z - moi.Z)
	return (vers - d * math.clamp(vers:Dot(d), Combat.PinceMin, Combat.PinceMax)).Magnitude
end

-- Part des dégâts d'une grenade à cette distance ; 0 : hors de portée.
function Combat.explosion(distance: number): number
	local g = Combat.Grenade
	if distance >= g.Rayon then
		return 0
	end
	return 1 - (1 - g.Reste) * math.clamp((distance - g.Plein) / (g.Rayon - g.Plein), 0, 1)
end

-- Partie visée par les pinces selon le regard (radians, vers le haut) et la distance de l'adversaire. `dos` : d'où vient le coup s'il a un
-- pilote sous sa vitre, de -1 (de face) à 1 (dans son dos) ; de face, la tête la cache presque. `taille` : celle de l'adversaire ;
-- `atteint` : hauteur, au-dessus de son sol, que l'attaquant ne peut pas dépasser (il faut voler pour frapper la tête d'un géant).
local OEIL = 7.4
function Combat.zone(site: number, distance: number, dos: number?, taille: number?, atteint: number?): "Tete" | "Corps" | "Patte" | "Vitre"
	local hauteur = math.min(OEIL + math.tan(math.clamp(site, -1.4, 1.4)) * distance, atteint or math.huge) / (taille or 1)
	if dos and hauteur > (if dos > 0.35 then 5.2 elseif dos > -0.35 then 8.2 else 9.4) then
		return "Vitre"
	end
	return if hauteur > 6.5 then "Tete" elseif hauteur > 3.4 then "Corps" else "Patte"
end

-- Site à envoyer pour le point regardé : `depart` et `regard` de la caméra.
function Combat.siteRegarde(depart: Vector3, regard: Vector3, sol: number, cible: Vector3, distance: number): number
	local plat = Vector3.new(regard.X, 0, regard.Z).Magnitude
	local loin = Vector3.new(cible.X - depart.X, 0, cible.Z - depart.Z).Magnitude
	local hauteur = depart.Y - sol + regard.Y / math.max(plat, 0.05) * loin
	return math.atan2(hauteur - OEIL, math.max(distance, 1))
end

-- Regard qui vise une partie (robot IA).
function Combat.site(zone: string, distance: number, taille: number?): number
	local hauteur = (taille or 1) * if zone == "Vitre" then 9.8 elseif zone == "Tete" then 7.6 elseif zone == "Corps" then 5 else 1.5
	return math.atan2(hauteur - OEIL, math.max(distance, 1))
end

-- La garde est-elle levée au-dessus de la tête ?
function Combat.gardeHaute(site: number): boolean
	return site > Combat.SiteHaut
end

-- La garde tient-elle ? `regard` : direction à plat ; `attaque` : sens du coup, longueur 1. Elle arrête
-- tout ce qui vient de la moitié avant ; levée (`haute`), elle arrête en plus ce qui tombe du ciel.
function Combat.pare(regard: Vector3, attaque: Vector3, haute: boolean?): boolean
	local plat = Vector3.new(attaque.X, 0, attaque.Z)
	return (plat.Magnitude > 0.35 and regard:Dot(plat) < 0) or (haute == true and attaque.Y < -0.4)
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
