--!strict
-- Émotes. Celles des robots sont des poses calculées ici, à partir du temps depuis leur début : AnimationController les joue, et le même
-- calcul sert aux tests. Celles des joueurs à pied sont celles de Roblox (script Animate de chaque personnage) : aucun identifiant ici.
-- Les pattes 1 et 2 sont celles de devant, à droite et à gauche. Les places sont vues du centre du robot (avant : -Z).

local V, A = Vector3.new, CFrame.Angles
local TOUR = 2 * math.pi

export type Emote = { Cle: string, Nom: string, Icone: string, Duree: number? } -- sans durée : tant qu'il ne fait rien d'autre
export type Bras = { Place: Vector3, Part: number, Bascule: number }
export type Pose = {
	Penche: Vector3,
	Baisse: number,
	Tete: CFrame,
	Bras: { [number]: Bras },
	Ouverture: number, -- mâchoires des pinces levées
	Bond: number, -- hauteur du saut
	Pivote: number, -- tour sur lui-même
	Salut: number, -- 1 : le pilote lève le bras et fait signe ; 0 : ses mains sont sur les manches
	Chocs: number, -- combien de fois il a frappé le sol depuis le début
}

local Emotes = {}

Emotes.Robots = {
	{ Cle = "Salut", Nom = "Salut", Icone = "Main", Duree = 3 },
	{ Cle = "Danse", Nom = "Danse", Icone = "Musique" },
	{ Cle = "Victoire", Nom = "Victoire", Icone = "Coupe" },
	{ Cle = "Toupie", Nom = "Toupie", Icone = "Tour", Duree = 2.4 },
	{ Cle = "Pompes", Nom = "Pompes", Icone = "Haltere" },
	{ Cle = "Muscles", Nom = "Muscles", Icone = "Poing", Duree = 4.2 },
	{ Cle = "Colere", Nom = "Colère", Icone = "Colere", Duree = 2.8 },
	{ Cle = "Dodo", Nom = "Dodo", Icone = "Dodo" },
} :: { Emote }

-- `Cle` : nom que connaît le script Animate de Roblox ; « sit » : s'asseoir par terre.
Emotes.Joueurs = {
	{ Cle = "wave", Nom = "Coucou", Icone = "Main" },
	{ Cle = "cheer", Nom = "Hourra", Icone = "Coupe" },
	{ Cle = "laugh", Nom = "Rire", Icone = "Emote" },
	{ Cle = "point", Nom = "Montrer", Icone = "Montrer" },
	{ Cle = "dance", Nom = "Danse 1", Icone = "Musique" },
	{ Cle = "dance2", Nom = "Danse 2", Icone = "Musique" },
	{ Cle = "dance3", Nom = "Danse 3", Icone = "Musique" },
	{ Cle = "sit", Nom = "S'asseoir", Icone = "Assis" },
} :: { Emote }

Emotes.Repos = 0.6 -- secondes entre deux demandes
Emotes.Immobile = 3 -- studs par seconde : plus vite, il se déplace et l'émote s'arrête

local parCle: { [string]: Emote } = {}
for _, e in Emotes.Robots do
	parCle[e.Cle] = e
end

-- Cette émote de robot existe-t-elle ? (le texte vient d'un joueur)
function Emotes.robot(cle: any): Emote?
	return if type(cle) == "string" then parCle[cle] else nil
end

local function doux(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function onde(t: number, parSeconde: number): number
	return math.sin(t * parSeconde * TOUR)
end

type Fiche = { Penche: Vector3?, Baisse: number?, Tete: CFrame?, Droite: Vector3?, Gauche: Vector3?, Ouverture: number?, Bond: number?, Pivote: number?, Salut: number?, Bascule: number?, Chocs: number? }
local jouer: { [string]: (number) -> Fiche } = {}

function jouer.Salut(t)
	return {
		Droite = V(5.7 + 1.1 * onde(t, 1.4), 5 - 0.25 * math.abs(onde(t, 1.4)), -3),
		Ouverture = 0.45 + 0.4 * onde(t, 2.8),
		Penche = V(-0.09, 0, 0.05),
		Tete = A(0.1, -0.25, 0.1 * onde(t, 0.7)),
		Salut = 1,
		Bascule = 0.4,
	}
end

function jouer.Danse(t)
	-- Deux temps par seconde : il fléchit à chaque temps, se balance et lève une pince puis l'autre.
	local cote = onde(t, 0.5)
	return {
		Baisse = 0.75 * math.abs(onde(t, 1)),
		Penche = V(0.2 * cote, 0, 0.05 * onde(t, 1)),
		Tete = A(0.12 * onde(t, 2), 0.3 * cote, -0.15 * cote),
		Droite = V(5.6 + 0.5 * cote, 3.8 + 1.5 * cote, -3.4),
		Gauche = V(-5.6 + 0.5 * cote, 3.8 - 1.5 * cote, -3.4),
		Ouverture = 0.5 + 0.45 * onde(t, 2),
		Pivote = 0.4 * onde(t, 0.25),
		Bascule = 0.7,
	}
end

function jouer.Victoire(t)
	local saut = math.abs(onde(t, 0.75))
	return {
		Bond = 1.5 * saut,
		Baisse = 0.9 * (1 - saut) ^ 3,
		Droite = V(4.8, 4.6 + 0.9 * saut, -3.6),
		Gauche = V(-4.8, 4.6 + 0.9 * saut, -3.6),
		Ouverture = 0.5 + 0.45 * onde(t, 3),
		Tete = A(0.28, 0.25 * onde(t, 0.375), 0),
		Penche = V(0, 0, 0.06),
		Salut = 1,
		Chocs = math.floor(t * 1.5),
		Bascule = 0.5,
	}
end

function jouer.Toupie(t)
	local x = doux((t - 0.25) / 1.6)
	return {
		Pivote = 2 * TOUR * x,
		Bond = 1.7 * math.sin(math.pi * math.clamp((t - 0.25) / 1.6, 0, 1)),
		Baisse = 1.2 * math.sin(math.pi * math.clamp(t / 0.35, 0, 1)) + 1.4 * math.sin(math.pi * math.clamp((t - 1.8) / 0.5, 0, 1)),
		Droite = V(6.6, 2.8, -3.2),
		Gauche = V(-6.6, 2.8, -3.2),
		Ouverture = 0.9,
		Bascule = 1.4,
		Chocs = if t > 1.85 then 1 else 0,
	}
end

function jouer.Pompes(t)
	local bas = 0.5 - 0.5 * math.cos(t * 0.8 * TOUR)
	return { Baisse = 2 * bas - 0.25, Penche = V(0, 0, -0.06), Tete = A(0.16 - 0.1 * bas, 0, 0) }
end

function jouer.Muscles(t)
	-- Il serre d'un côté, puis des deux.
	local un, deux = doux(t / 0.5) * (1 - doux((t - 1.6) / 0.4)), doux((t - 1.8) / 0.5)
	local tremble = 0.05 * onde(t, 9)
	return {
		Droite = V(6.2 - 1.9 * math.max(un, deux) + tremble, 3.6 + 1.7 * math.max(un, deux), -3),
		Gauche = V(-6.2 + 1.9 * deux - tremble, 3.6 + 1.7 * deux, -3),
		Ouverture = 0.9 - 0.75 * math.max(un, deux),
		Tete = A(0.12, -0.5 * un + 0.35 * deux * onde(t, 0.6), 0),
		Penche = V(0.12 * un, 0, 0.08 * deux),
		Baisse = -0.25 * math.max(un, deux),
		Bascule = 0.4,
	}
end

function jouer.Colere(t)
	-- Il martèle le sol et secoue la tête.
	local coup = onde(t, 1.8)
	return {
		Droite = V(3.6, 3.2 * math.max(coup, -0.93) - 0.2, -5.6),
		Gauche = V(-3.6, 3.2 * math.max(-coup, -0.93) - 0.2, -5.6),
		Ouverture = 0.12,
		Tete = A(-0.12, 0.35 * onde(t, 2.2), 0),
		Penche = V(0.07 * coup, 0, -0.12),
		Baisse = 0.5 + 0.35 * math.abs(coup),
		Bascule = 0.9,
		Chocs = math.floor(t * 3.6 + 0.62), -- quand une pince est au plus bas
	}
end

function jouer.Dodo(t)
	return { Baisse = 1.75 + 0.16 * onde(t, 0.3), Tete = A(-0.38 + 0.03 * onde(t, 0.3), 0, 0.14), Penche = V(0.05, 0, -0.05) }
end

-- Pose de cette émote, `t` secondes après son début. Elle commence et finit en douceur ; nil : elle est finie, ou elle n'existe pas.
function Emotes.pose(cle: string, t: number): Pose?
	local e = parCle[cle]
	if not e or not (t >= 0) or (e.Duree and t >= e.Duree) then
		return nil
	end
	local f = jouer[cle](t)
	local part = doux(t / 0.35) * (if e.Duree then doux((e.Duree - t) / 0.35) else 1)
	local bras: { [number]: Bras } = {}
	for i, place in { [1] = f.Droite, [2] = f.Gauche } do
		bras[i] = { Place = place, Part = part, Bascule = f.Bascule or 0.5 }
	end
	return {
		Penche = (f.Penche or Vector3.zero) * part,
		Baisse = (f.Baisse or 0) * part,
		Tete = CFrame.identity:Lerp(f.Tete or CFrame.identity, part),
		Bras = bras,
		Ouverture = f.Ouverture or 0,
		Bond = (f.Bond or 0) * part,
		Pivote = f.Pivote or 0,
		Salut = (f.Salut or 0) * part,
		Chocs = f.Chocs or 0,
	}
end

return Emotes
