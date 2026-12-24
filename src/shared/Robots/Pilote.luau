--!strict
-- Le pilote dans son robot : où il s'assoit, où sont les manches et le repose-pieds (mesurés sur le poste de pilotage de
-- tools/modeles/modifs.py), et comment son corps suit ce qu'il fait. Aussi les règles du pilote sorti d'un robot détruit : retour,
-- prise par une pince, lancer. Calcul pur, testé hors de Roblox ; repère du corps du robot (avant : -Z).

local Posture = require(script.Parent.Parent.Film.Posture)
local ModifsFiche = require(script.Parent.ModifsFiche)

local PAS_DE_VOL = 0.05 -- secondes entre deux points du trajet de quelqu'un qu'on lance

local Pilote = {
	Siege = CFrame.new(0, 5.875, 4.8), -- milieu de l'assise, contre le dossier
	Assis = Vector3.new(0, 3.6, 4.4), -- le milieu de son corps dans son siège, vu de la racine du robot
	Manche = (ModifsFiche.Axes :: any).PosteManche :: Vector3, -- pied du manche droit
	Poignee = Vector3.new(0, 0.62, 0.06), -- paume, depuis le pied du manche
	Pieds = Vector3.new(0.42, -0.97, -1.98), -- semelle droite sur le repose-pieds, vue du siège
	Course = Vector2.new(0.34, 0.42), -- radians, manche poussé à fond de côté et vers l'avant

	-- À pied, il n'a un robot neuf qu'une fois tué par le robot qui l'a fait sortir. Si personne ne peut le tuer (la zone l'a détruit, ou
	-- son chasseur n'a plus de robot), il l'a au bout de `Retour` secondes. Une seule vie : `Limite` secondes pour monter dans une carcasse.
	Retour = 8,
	Limite = 30,
	Mort = 3.4, -- secondes à terre, une fois tué : on voit son corps tomber
	Taille = 2.8, -- studs : un tir ou une lame qui passe aussi près de lui le touche
	Sortie = { Haut = 4.5, Vitesse = Vector3.new(0, 62, 15) }, -- éjecté par-dessus le dossier, vu du robot
	Prise = {
		Duree = 10, -- secondes tenu au plus
		Efforts = 9, -- appuis pour se dégager
		Cadence = 0.07, -- secondes entre deux appuis qui comptent
		Repit = 2, -- secondes sans pouvoir être repris
		Portee = 10.5, -- jusqu'où la pince tendue attrape quelqu'un, devant elle
		Large = 3.6, -- et de chaque côté
		Bras = 5.2, -- longueur du bras qui le tient
	},
	Lancer = 78, -- studs par seconde
	-- Tout dans le robot de son chasseur le tue : ses pattes s'il lui marche dessus à cette vitesse, si près de son centre ; et le sol ou le
	-- mur contre lequel il l'a lancé, dès cette vitesse.
	Pietine = { Vitesse = 5, Rayon = 5, Bas = -6, Haut = 4 },
	Fracasse = 45,
}

-- Ce que fait le pilote. Manches de -1 à 1 : X à droite, Y vers l'avant. `Lacet`, `Site` : regard, vus du corps du robot.
export type Geste = { MancheG: Vector2, MancheD: Vector2, Lacet: number, Site: number, Penche: number, Roule: number, Salut: number, Temps: number? }

function Pilote.manche(pousse: Vector2): CFrame
	return CFrame.Angles(-Pilote.Course.Y * pousse.Y, 0, -Pilote.Course.X * pousse.X)
end

-- Une pince tendue vers `lacet` attrape-t-elle quelqu'un qui se tient à `ecart` du centre du robot ? Plus la note est basse, mieux il est
-- placé ; nil : trop loin. `portee`, `large` : pour un pilote dans son siège.
function Pilote.saisissable(ecart: Vector3, lacet: number, portee: number?, large: number?): number?
	local avant = Vector3.new(-math.sin(lacet), 0, -math.cos(lacet))
	local devant = ecart:Dot(avant)
	local cote = math.abs(ecart.X * avant.Z - ecart.Z * avant.X)
	-- « not (a <= b) » refuse aussi les places NaN.
	if not (devant >= 1.5 and devant <= (portee or Pilote.Prise.Portee) and cote <= (large or Pilote.Prise.Large) and ecart.Y > -6 and ecart.Y < 7) then
		return nil
	end
	return math.abs(devant - 6.5) + cote
end

-- Distance de cette place au trajet `de` -> `vers`.
function Pilote.ecart(place: Vector3, de: Vector3, vers: Vector3): number
	local trajet = vers - de
	local part = if trajet.Magnitude > 1e-3 then math.clamp((place - de):Dot(trajet) / trajet:Dot(trajet), 0, 1) else 0
	return (place - de - trajet * part).Magnitude
end

-- Ce robot lui marche-t-il dessus ? `ecart` : du centre du robot à lui ; `avance` : déplacement du robot par seconde.
function Pilote.pietine(ecart: Vector3, avance: Vector3): boolean
	local p = Pilote.Pietine
	return avance.Magnitude >= p.Vitesse and (ecart * Vector3.new(1, 0, 1)).Magnitude < p.Rayon and ecart.Y > p.Bas and ecart.Y < p.Haut
end

-- Où et quand touche-t-il quelque chose, lancé de là ? `rayon` : cherche un obstacle entre deux points. nil : rien pendant `duree` secondes.
-- Rend le temps de vol et sa vitesse juste après le choc.
function Pilote.vol(de: Vector3, vitesse: Vector3, pesanteur: number, duree: number, rayon: (Vector3, Vector3) -> Vector3?): (number?, Vector3)
	local ici, v, t = de, vitesse, 0
	while t < duree do
		local apres = v - Vector3.new(0, pesanteur * PAS_DE_VOL, 0)
		local pas = (v + apres) / 2 * PAS_DE_VOL
		local normale = rayon(ici, pas)
		if normale then
			return t, (v - normale * 2 * v:Dot(normale)) * 0.3 -- il rebondit mollement
		end
		ici, v, t = ici + pas, apres, t + PAS_DE_VOL
	end
	return nil, v
end

-- Où la pince tient quelqu'un, depuis le centre du robot : elle suit tout le regard, du sol jusqu'au-dessus de la tête. `arme` : le bras
-- part en arrière, prêt à lancer.
function Pilote.tenu(lacet: number, site: number, arme: boolean): Vector3
	local s = math.clamp(site, -0.75, 1.35)
	local avant = Vector3.new(-math.sin(lacet), 0, -math.cos(lacet))
	if arme then
		s = 1.45
	end
	-- Le bras tourne autour de sa hanche, un peu en avant du centre.
	return avant * (2.3 + Pilote.Prise.Bras * math.cos(s)) + Vector3.new(0, math.max(1.4 + Pilote.Prise.Bras * math.sin(s), -1.2), 0)
end

-- Son corps pend dans une pince, ou vole : tout ce qui n'est pas tenu traîne derrière le mouvement. `vitesse` : vue de son bassin, en studs
-- par seconde ; `effort` : 0 il se laisse faire, 1 il gesticule. Rend l'angle de chaque articulation (Posture.articuler).
function Pilote.pendre(r6: boolean, vitesse: Vector3, temps: number, effort: number): { [string]: CFrame }
	local v = if vitesse.Magnitude > 45 then vitesse.Unit * 45 else vitesse
	local arriere, cote, leve = v.Z * 0.028, -v.X * 0.028, math.clamp(-v.Y * 0.05, 0, 2.3)
	local function onde(rang: number, vite: number): number
		return math.sin(temps * vite + rang * 2.1) * effort
	end
	local angles: { [string]: CFrame } = {}
	for n, nom in { "Left", "Right" } do
		local sens = if n == 1 then -1 else 1
		local bras = CFrame.Angles(arriere * 1.2 + 0.7 * onde(n, 11), 0, cote * 1.2 + sens * (0.25 + leve + 0.5 * math.abs(onde(n, 9))))
		local jambe = CFrame.Angles(arriere * 0.9 + 0.6 * onde(n * 1.5, 12), 0, cote * 0.8 + sens * 0.1)
		if r6 then
			angles[`{nom} Arm`], angles[`{nom} Leg`] = bras, jambe
		else
			angles[`{nom}UpperArm`], angles[`{nom}UpperLeg`] = bras, jambe
			angles[`{nom}LowerArm`] = CFrame.Angles(0.35 + 0.35 * math.abs(onde(n + 1, 13)), 0, 0)
			angles[`{nom}LowerLeg`] = CFrame.Angles(-0.4 - 0.5 * math.abs(onde(n + 2, 12)), 0, 0)
			angles[`{nom}Foot`] = CFrame.Angles(-0.35, 0, 0)
		end
	end
	angles.UpperTorso = CFrame.Angles(arriere * 0.35, 0, cote * 0.35 + 0.12 * onde(5, 10))
	angles.Head = CFrame.Angles(math.clamp(-arriere * 0.5, -0.5, 0.5), 0.4 * onde(3, 7), math.clamp(-cote * 0.5, -0.5, 0.5))
	return angles
end

-- `corps` : corps du robot affiché. Rend la place de chaque morceau du personnage.
function Pilote.asseoir(g: Posture.Gabarit, corps: CFrame, x: Geste): { [string]: CFrame }
	local function paume(cote: number, pousse: Vector2): Vector3
		return corps * (CFrame.new(Pilote.Manche.X * cote, Pilote.Manche.Y, Pilote.Manche.Z) * Pilote.manche(pousse) * Pilote.Poignee)
	end
	local droite = paume(1, x.MancheD)
	if x.Salut > 0 then
		-- Il lève le bras droit et fait signe.
		local signe = corps * Vector3.new(1.9 + 0.35 * math.sin((x.Temps or 0) * 9), 9.6, 3)
		droite = droite:Lerp(signe, math.min(x.Salut, 1))
	end
	-- Un petit pilote s'avance sur le siège pour atteindre les manches.
	local petit = math.max(1 - Posture.echelle(g), 0)
	return Posture.asseoir(g, corps * Pilote.Siege * CFrame.new(0, 0, -petit * 1.3), {
		MainG = paume(-1, x.MancheG),
		MainD = droite,
		Pieds = Pilote.Pieds + Vector3.new(0, 0, petit * 1.3),
		Penche = x.Penche + petit * 0.5,
		Roule = x.Roule,
		Lacet = math.clamp(x.Lacet, -1.25, 1.25),
		Site = math.clamp(x.Site, -0.7, 0.7),
	})
end

return Pilote
