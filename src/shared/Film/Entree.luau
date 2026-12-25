--!strict
-- Scénario de l'entrée du robot, chaque fois qu'un joueur arrive dans une arène : il tombe du ciel, s'écrase à sa place de départ,
-- se rallume, claque des pinces, puis la caméra passe dans son dos et on joue. EntreeController le montre, sur l'écran de son pilote
-- seulement. Calcul pur, testé hors de Roblox dans toutes les arènes (dev/tests/entree.test.luau).
--
--   avant 0  la chute, vue du sol
--   0 s      l'impact ; il reste ramassé, tout s'éteint
--   0,75 s   gros plan : il se rallume, se redresse, claque des pinces ; son nom
--   2,3 s    sans coupure, la caméra tourne autour de lui et finit exactement où elle sera en jeu
-- Les instants plus bas comptent depuis l'impact.

local Ouverture = require(script.Parent.Ouverture)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles

local Entree = {}

local RACINE = 4.2 -- hauteur de la racine du robot
local HAUTEUR = 30 -- d'où il tombe, à ciel ouvert
local SOUS_PLAFOND = 9 -- place qu'il lui faut sous un plafond
local CHUTE, CHUTE_EAU = 1.3, 2.1 -- secondes ; sous l'eau et sur la Lune, il descend plus lentement
local PORTRAIT, TOUR, FIN = 0.75, 2.3, 3.8
Entree.Titre, Entree.TitreFin = 1.05, 2.6
local BLANC, FROID = Color3.fromRGB(255, 236, 214), Color3.fromRGB(150, 190, 255)
export type Lampe = { Place: Vector3, Vers: Vector3?, Angle: number?, Couleur: Color3, Portee: number, Force: number }
Entree.Libre = 3.2 -- le serveur rend le robot à son pilote : le temps que la réponse revienne, la scène est finie
-- La caméra passe d'un côté ou de l'autre, au besoin plus haut, par-dessus les caisses. Le premier essai où rien ne la gêne, sinon le
-- meilleur. Côté d'où l'on voit la chute, côté du gros plan et du tour (1 : à droite du robot), hauteur en plus.
local ESSAIS = { { 1, -1, 0 }, { -1, 1, 0 }, { 1, 1, 0 }, { -1, -1, 0 }, { 1, -1, 5 }, { -1, 1, 5 }, { 1, 1, 5 }, { -1, -1, 5 } }
local PAS = 0.1 -- secondes entre deux mesures de la place libre
local GLISSE = 0.55 -- la caméra se rapproche ou s'éloigne au plus de cette part de sa distance, par seconde
local MARGE = 0.97

export type Robot = {
	Cadre: CFrame, -- racine
	Vitesse: Vector3,
	Vol: boolean,
	Penche: Vector3,
	Baisse: number,
	Tete: CFrame,
	Bras: { [number]: Ouverture.Geste },
	Ouverture: number,
	Lumiere: number,
	Canon: number,
	Charge: number,
	Lacet: number, -- où pointe le canon, vu de son cap
	Site: number,
}
export type Image = { Camera: CFrame, Champ: number, Net: number, Flou: number, Robot: Robot, Bandes: number, Plan: number, Lumiere: number }
export type Scene = {
	Depart: CFrame, -- racine du robot, à sa place
	Haut: number,
	Chute: number, -- secondes avant l'impact
	Duree: number,
	Fin: CFrame, -- la vue de jeu
	Recul: number, -- du point qu'elle regarde
	Champ: number,
	Sol: number, -- de quel côté on voit la chute
	Cote: number, -- de quel côté sont le gros plan et le tour
	Hausse: number, -- de combien elle monte en tournant
	Serre: { number }, -- tous les `PAS` : part de sa distance que la caméra garde, pour ne jamais passer derrière un mur
}
-- Distance libre depuis un point, dans une direction (longueur comprise) ; la longueur entière s'il n'y a rien.
export type Sonde = (Vector3, Vector3) -> number

local function part(t: number, a: number, b: number): number
	return math.clamp((t - a) / (b - a), 0, 1)
end
local function doux(t: number, a: number, b: number): number
	local x = part(t, a, b)
	return x * x * (3 - 2 * x)
end
-- Dépasse un peu, puis revient.
local function ressort(t: number, a: number, b: number): number
	local x = part(t, a, b) - 1
	return 1 + x * x * (2.7 * x + 1.7)
end
-- Monte puis redescend.
local function bosse(t: number, a: number, b: number): number
	return math.sin(math.pi * part(t, a, b))
end
local function mele(a: number, b: number, x: number): number
	return a + (b - a) * x
end
local function viser(de: Vector3, vers: Vector3): CFrame
	local f = (vers - de).Unit
	local r = f:Cross(V(0, 1, 0)).Unit
	return CFrame.fromMatrix(de, r, r:Cross(f), -f)
end

-- Hauteur au-dessus du sol, `t` compté depuis l'impact. Il hésite en l'air, turbos allumés, puis pique.
local function hauteur(s: Scene, t: number): number
	local x = part(t, -s.Chute, 0)
	return s.Haut * (1 - x ^ (if s.Chute > CHUTE then 1.3 else 2.3))
end

local function robot(s: Scene, t: number): Robot
	local bras: { [number]: Ouverture.Geste } = {}
	local leve = ressort(t, 1.1, 1.65) * part(t, 1.1, 1.15) * (1 - doux(t, 2.7, 3.2))
	local claque = math.max(bosse(t, 1.72, 1.88), bosse(t, 1.94, 2.1))
	if leve > 0 then
		for i, sens in { 1, -1 } do
			bras[i] = { Place = V(sens * 6.2, 4.4 + math.sin(t * 2.4 + i) * 0.14, -3.6), Part = math.min(leve, 1), Bascule = 0.5 }
		end
	end
	local ecrase = part(t, 0, 0.05) * (1 - ressort(t, 0.95, 1.6))
	-- Tout s'éteint sous le choc ; les lampes hésitent, puis tiennent.
	local lumiere = if t < 0.04 then 1 elseif t < 0.8 then 0.12 elseif t < 0.86 or (t > 0.95 and t < 1) then 0.9 elseif t < 1 then 0.2 else 1
	local avant = hauteur(s, t - 1 / 60)
	return {
		Cadre = s.Depart + V(0, hauteur(s, t), 0),
		Vitesse = V(0, (hauteur(s, t) - avant) * 60, 0),
		Vol = t < 0,
		Penche = V(0, 0, 0.2 * bosse(t, -s.Chute, 0) - 0.16 * bosse(t, -0.1, 0.5) + 0.12 * math.min(leve, 1)),
		Baisse = 2.1 * ecrase - 0.3 * math.min(leve, 1),
		Tete = A(mele(-0.4 * part(t, 0, 0.1), 0, doux(t, 0.95, 1.45)), 0, 0),
		Bras = bras,
		Ouverture = 0.95 - 0.85 * claque,
		Lumiere = lumiere,
		Canon = if t < 0.04 then 1 else part(t, 0.86, 1.5),
		Charge = 0.7 * doux(t, 1.3, 1.8) * (1 - doux(t, 2.1, 2.6)),
		Lacet = 0.45 * bosse(t, 1.2, 2.5),
		Site = mele(mele(0.02, -0.5, part(t, 0, 0.1)), 0.16, doux(t, 0.95, 1.5)) * (1 - doux(t, 2.8, 3.4)),
	}
end

local function camera(s: Scene, t: number): (CFrame, number, number, number, number)
	local sol = s.Depart * C(0, -RACINE, 0)
	local centre = sol.Position
	if t < PORTRAIT then
		-- Au ras du sol, un peu de côté : il arrive sur nous.
		local de = sol * V(s.Sol * 8, 1.7, -14.5)
		local monte = hauteur(s, t)
		return viser(de, centre + V(0, 4.6 + 0.94 * monte, 0)), mele(66, 58, part(t, -s.Chute, PORTRAIT)), (de - centre).Magnitude, 0, 1
	end
	-- Gros plan, puis le tour : angle autour du robot (0 : devant lui, π : dans son dos), distance et hauteur.
	local u = doux(t, TOUR, FIN)
	local fin = s.Depart:ToObjectSpace(s.Fin).Position + V(0, RACINE, 0)
	local angleFin = math.atan2(fin.X, -fin.Z) -- vu de face, vers sa droite
	if angleFin * s.Cote < 0 then
		angleFin += 2 * math.pi * s.Cote
	end
	local avance = 0.09 * part(t, PORTRAIT, TOUR)
	local angle = mele(s.Cote * (0.34 - avance), angleFin, u)
	local loin = mele(14.6 - 9 * avance, math.sqrt(fin.X ^ 2 + fin.Z ^ 2), u)
	local haut = mele(2.9 + 4 * avance, fin.Y, u) + 1.6 * math.sin(math.pi * u) + s.Hausse * doux(t, PORTRAIT, TOUR) * (1 - u)
	local de = sol * V(math.sin(angle) * loin, haut, -math.cos(angle) * loin)
	local vers = V(0, mele(5.2, 6, part(t, PORTRAIT, TOUR)), 0) + centre
	vers = vers:Lerp(s.Fin.Position + s.Fin.LookVector * s.Recul, u)
	return viser(de, vers), mele(mele(53, 50, part(t, PORTRAIT, TOUR)), s.Champ, u), loin, 0.3 * (1 - doux(t, TOUR, TOUR + 0.6)), 2
end

-- D'où l'on mesure la place de la caméra : le cœur du robot, puis le point que regarde la vue de jeu.
local function pivot(s: Scene, t: number): Vector3
	return (s.Depart.Position + V(0, 1, 0)):Lerp(s.Fin.Position + s.Fin.LookVector * s.Recul, doux(t, TOUR, FIN))
end

-- `t` : secondes depuis le début de la scène.
function Entree.image(s: Scene, t: number): Image
	local ici = t - s.Chute
	local cadre, champ, net, flou, plan = camera(s, ici)
	-- Un mur la gêne : elle se rapproche, sans changer ce qu'elle regarde.
	local serre = 1
	if #s.Serre > 1 then -- vide : `preparer` mesure encore la place
		local x = math.clamp(t / PAS, 0, #s.Serre - 1)
		local i = math.min(math.floor(x), #s.Serre - 2)
		serre = mele(mele(s.Serre[i + 1], s.Serre[i + 2], x - i), 1, doux(ici, FIN - 0.5, FIN)) -- la vue de jeu, elle, a sa place
	end
	if serre < 1 then
		local centre = pivot(s, ici)
		cadre = cadre.Rotation + centre:Lerp(cadre.Position, serre)
		net *= serre
	end
	local lumiere = if ici < 0 then 0.35 else (0.35 + 0.65 * doux(ici, 0.8, 1.2)) * (1 - doux(ici, TOUR, FIN - 0.3))
	return { Camera = cadre, Champ = champ, Net = net, Flou = flou, Robot = robot(s, ici), Bandes = 1 - doux(ici, 3, FIN - 0.1), Plan = plan, Lumiere = lumiere }
end

-- Les projecteurs de la scène : un de face, du côté de la caméra, et un froid dans son dos, qui découpe sa silhouette. `Image.Lumiere`
-- dit leur force.
function Entree.lampes(s: Scene): { Lampe }
	local sol = s.Depart * C(0, -RACINE, 0)
	return {
		{ Place = sol * V(-8 * s.Cote, 11, -13), Vers = sol * V(0, 4.5, 0), Angle = 70, Couleur = BLANC, Portee = 34, Force = 4.5 },
		{ Place = sol * V(8 * s.Cote, 12, 10), Vers = sol * V(0, 5.5, 0), Angle = 75, Couleur = FROID, Portee = 32, Force = 5 },
	}
end

-- `depart` : racine du robot, à sa place. `fin`, `recul`, `champ` : la vue de jeu où la scène doit finir. `plafond` : au-dessus du sol.
function Entree.preparer(depart: CFrame, fin: CFrame, recul: number, champ: number, plafond: number?, eau: boolean?, sonde: Sonde): Scene
	local chute = if eau then CHUTE_EAU else CHUTE
	local choix: Scene? = nil
	local record = -1
	for _, essai in ESSAIS do
		local s: Scene = {
			Depart = depart,
			Haut = if plafond then math.min(HAUTEUR, plafond - SOUS_PLAFOND) else HAUTEUR,
			Chute = chute,
			Duree = chute + FIN,
			Fin = fin,
			Recul = recul,
			Champ = champ,
			Sol = essai[1],
			Cote = essai[2],
			Hausse = essai[3],
			Serre = {},
		}
		local places: { number } = {}
		local pire = 1
		for n = 0, math.ceil(s.Duree / PAS) do
			local t = math.min(n * PAS, s.Duree)
			local centre = pivot(s, t - chute)
			local trajet = Entree.image(s, t).Camera.Position - centre
			local libre = sonde(centre, trajet) / trajet.Magnitude
			places[n + 1] = if libre >= 0.999 or t >= s.Duree then 1 else libre * MARGE
			pire = math.min(pire, places[n + 1])
		end
		if pire > record + 0.02 then
			choix, record = s, pire
			-- Elle se rapproche avant l'obstacle et s'éloigne après, doucement.
			local serre: { number } = {}
			for a in places do
				serre[a] = 1
				for b, libre in places do
					serre[a] = math.min(serre[a], libre + math.max(math.abs(a - b) - 1, 0) * PAS * GLISSE)
				end
			end
			s.Serre = serre
		end
		if pire == 1 then
			break
		end
	end
	return choix :: Scene
end

-- Ce qui se déclenche une fois, dans l'ordre, compté depuis l'impact. EntreeController sait jouer chaque nom.
Entree.Evenements = {
	{ A = 0, Nom = "Impact" },
	{ A = 0.8, Nom = "Reveil" },
	{ A = 1, Nom = "Leve" },
	{ A = Entree.Titre, Nom = "Titre" },
	{ A = 1.3, Nom = "Charge" },
	{ A = 1.74, Nom = "Pince" },
	{ A = 1.96, Nom = "Pince" },
	{ A = Entree.Libre, Nom = "Libre" },
} :: { { A: number, Nom: string } }

return Entree
