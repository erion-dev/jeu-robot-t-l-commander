--!strict
-- Dessin du viseur, sans rien de Roblox : `tracer` donne les traits, les ronds et les cercles à poser autour du centre (en points d'écran, y vers
-- le bas). `Reticule` les montre, le test les vérifie. Ici aussi : le code à partager, le viseur au hasard et la lecture d'un lien d'image.

local Preferences = require(script.Parent.Preferences)

local Viseur = {}

-- `VX`, `VY` : de quel côté la pièce part quand le viseur s'écarte. Un `Cercle` est vide, un `Rond` est plein. `Large` : longueur ou diamètre.
export type Piece = { Genre: "Barre" | "Rond" | "Cercle", X: number, Y: number, Large: number, Haut: number, Angle: number, VX: number, VY: number, Point: boolean }
export type Trace = { Pieces: { Piece }, Rayon: number, Image: number? }

local IMAGE = 48 -- côté d'une image à la taille 100

-- Formes où la longueur des branches compte, et celles qui ont déjà un point au milieu.
Viseur.Branches = { Croix = true, CroixPoint = true, Te = true, Diagonale = true, Lunette = true, Crochets = true, Fleches = true, Chevron = true } :: { [string]: boolean }
Viseur.Pointees = { Rond = true, CroixPoint = true, Point = true } :: { [string]: boolean }

-- `forme` : autre que celle des réglages (vignettes du menu), jamais une image. `echelle` : part de la taille.
function Viseur.tracer(v: Preferences.Valeurs, forme: string?, echelle: number?): Trace
	local image = v.ViseurAvecImage and forme == nil
	local k = if image then 1 else v.ViseurTaille / 100 * (echelle or 1)
	local cote = IMAGE * v.ViseurImageTaille / 100
	local trait = math.max(v.ViseurTrait * math.max(k, 0.6), 1)
	local ecart, long = v.ViseurEcart * k, v.ViseurLongueur * k
	local anneau = (8 + v.ViseurEcart) * k -- rayon des formes rondes et fermées
	local tour = math.rad(v.ViseurRotation)
	local cos, sin = math.cos(tour), math.sin(tour)
	local pieces: { Piece } = {}
	local rayon = 0

	local function poser(genre: any, x: number, y: number, large: number, haut: number, angle: number, vx: number, vy: number, point: boolean?)
		table.insert(pieces, {
			Genre = genre, X = x * cos - y * sin, Y = x * sin + y * cos, Large = large, Haut = haut, Angle = (angle + v.ViseurRotation) % 180,
			VX = vx * cos - vy * sin, VY = vx * sin + vy * cos, Point = point == true,
		})
		local bout = if genre == "Barre" then math.sqrt((large / 2) ^ 2 + (haut / 2) ^ 2) elseif genre == "Cercle" then large / 2 + trait else large / 2
		rayon = math.max(rayon, math.sqrt(x * x + y * y) + bout)
	end
	-- Trait d'un point à un autre ; il part vers l'extérieur.
	local function trace(x1: number, y1: number, x2: number, y2: number, vx: number?, vy: number?)
		local x, y, dx, dy = (x1 + x2) / 2, (y1 + y2) / 2, x2 - x1, y2 - y1
		local loin = math.max(math.sqrt(x * x + y * y), 1e-6)
		poser("Barre", x, y, math.sqrt(dx * dx + dy * dy), trait, math.deg(math.atan2(dy, dx)), vx or x / loin, vy or y / loin)
	end
	-- Une branche dans la direction `degres` (0 : à droite, 90 : en bas).
	local function branche(degres: number, depart: number, fin: number)
		local c, s = math.cos(math.rad(degres)), math.sin(math.rad(degres))
		trace(c * depart, s * depart, c * fin, s * fin, c, s)
	end
	local function polygone(cotes: number, grand: number, debut: number)
		-- Un peu plus long que le côté : les coins se rejoignent. Un angle aigu dépasserait : presque rien de plus.
		local plus = trait / 2 * (if cotes < 4 then 0.3 else math.tan(math.pi / cotes)) / (2 * grand * math.sin(math.pi / cotes))
		for i = 1, cotes do
			local a, b = math.rad(debut + (i - 1) * 360 / cotes), math.rad(debut + i * 360 / cotes)
			local x1, y1, x2, y2 = math.cos(a) * grand, math.sin(a) * grand, math.cos(b) * grand, math.sin(b) * grand
			trace(x1 - (x2 - x1) * plus, y1 - (y2 - y1) * plus, x2 + (x2 - x1) * plus, y2 + (y2 - y1) * plus)
		end
	end
	local function cercle(diametre: number)
		poser("Cercle", 0, 0, diametre, diametre, 0, 0, 0)
	end

	local choix = forme or v.ViseurForme
	local point = 0 -- celui de la forme
	if image then
		rayon = cote / 2
	elseif choix == "Rond" then
		cercle(anneau * 2)
		point = math.max(5 * k, trait)
	elseif choix == "Cercle" then
		cercle(anneau * 2)
	elseif choix == "Point" then
		point = math.max((3 + v.ViseurTrait * 1.5) * k, 2)
	elseif choix == "Chevron" then
		-- La pointe est exactement là où ça tire.
		local bras = (v.ViseurLongueur + 6) * k
		for _, s in { -1, 1 } do
			poser("Barre", s * bras / 3, bras / 3, bras, trait, s * 45, s, 0)
		end
	elseif choix == "Lunette" then
		cercle(anneau * 2)
		for i = 0, 3 do
			branche(i * 90, anneau, anneau + trait + long * 0.7)
		end
	elseif choix == "Radar" then
		-- Quatre arcs, faits de petits traits.
		local r, demi = anneau * 1.15, math.rad(5.8)
		for i = 0, 3 do
			local milieu = math.rad(45 + i * 90)
			for j = -2, 2 do
				local a = milieu + math.rad(j * 11)
				trace(math.cos(a - demi) * r, math.sin(a - demi) * r, math.cos(a + demi) * r, math.sin(a + demi) * r, math.cos(milieu), math.sin(milieu))
			end
		end
	elseif choix == "Hexagone" then
		polygone(6, anneau * 1.1, 30)
	elseif choix == "Losange" then
		polygone(4, anneau * 1.15, 0)
	elseif choix == "Triangle" then
		polygone(3, anneau * 1.25, -90)
	elseif choix == "Crochets" then
		for _, a in { -1, 1 } do
			for _, b in { -1, 1 } do
				local x, y, d = a * anneau, b * anneau, math.sqrt(0.5)
				trace(x + a * trait / 2, y, x - a * math.min(long * 0.8, anneau * 0.9), y, a * d, b * d)
				trace(x, y + b * trait / 2, x, y - b * math.min(long * 0.8, anneau * 0.9), a * d, b * d)
			end
		end
	elseif choix == "Fleches" then
		-- Quatre pointes tournées vers le centre.
		for i = 0, 3 do
			local a = math.rad(i * 90)
			local c, s = math.cos(a), math.sin(a)
			local pointe, bras = ecart + 2 * k, long * 0.6
			for _, cote in { -1, 1 } do
				trace(c * pointe, s * pointe, c * (pointe + bras) - s * bras * cote, s * (pointe + bras) + c * bras * cote, c, s)
			end
		end
	else
		local debut = if choix == "Diagonale" then 45 else 0
		for i = 0, if choix == "Te" then 2 else 3 do
			branche(debut + i * 90, ecart, ecart + long)
		end
		point = if choix == "CroixPoint" then math.max(trait * 1.3, 2) else 0
	end
	if v.ViseurPoint > 0 and forme == nil then
		point = math.max(v.ViseurPoint * k, 1)
	end
	if point > 0 then
		poser("Rond", 0, 0, point, point, 0, 0, 0, true)
	end
	return { Pieces = pieces, Rayon = rayon + v.ViseurContour, Image = if image then cote else nil }
end

-- ---- Code à partager : « MR1.2.1... ». Toujours ajouter à la fin : un vieux code reste lisible.
local DEBUT = "MR1"
local ORDRE = {
	"ViseurForme", "ViseurCouleur", "ViseurPointCouleur", "ViseurTaille", "ViseurLongueur", "ViseurTrait", "ViseurEcart", "ViseurPoint", "ViseurContour",
	"ViseurOpacite", "ViseurRotation", "ViseurTourne", "ViseurBouge", "ViseurTeinte", "ViseurVif", "ViseurClair", "ViseurAvecImage", "ViseurImage",
	"ViseurImageCouleur", "ViseurGris", "ViseurTouche", "ViseurToucheTaille", "ViseurImageTaille",
}
Viseur.Cles = ORDRE

local function rangCouleur(nom: string): number
	for i, c in Preferences.Couleurs do
		if c.Nom == nom then
			return i
		end
	end
	return 0
end

function Viseur.code(v: Preferences.Valeurs): string
	local morceaux = { DEBUT }
	for _, cle in ORDRE do
		local x = (v :: any)[cle]
		if cle == "ViseurForme" then
			x = table.find(Preferences.Formes, x) or 1
		elseif cle == "ViseurCouleur" or cle == "ViseurPointCouleur" then
			x = rangCouleur(x)
		elseif type(x) == "boolean" then
			x = if x then 1 else 0
		end
		table.insert(morceaux, string.format("%d", x))
	end
	return table.concat(morceaux, ".")
end

-- Copie de `v` avec le viseur de ce code. Nil si ce n'en est pas un ; une valeur impossible reprend celle du départ.
function Viseur.lire(v: Preferences.Valeurs, texte: string): Preferences.Valeurs?
	local propre = texte:gsub("%s", "")
	if propre:sub(1, #DEBUT + 1):upper() ~= DEBUT .. "." or #propre > 300 then
		return nil
	end
	local nombres: { number } = {}
	for morceau in propre:sub(#DEBUT + 2):gmatch("[^%.]+") do
		local n = if morceau:match("^%-?%d+$") then tonumber(morceau) else nil
		if not n then
			return nil
		end
		table.insert(nombres, n)
	end
	if #nombres < 3 then
		return nil
	end
	local neuf: any = table.clone(v)
	for i, cle in ORDRE do
		local n = nombres[i]
		if cle == "ViseurForme" then
			neuf[cle] = Preferences.Formes[n]
		elseif cle == "ViseurCouleur" or cle == "ViseurPointCouleur" then
			local c = Preferences.Couleurs[n]
			neuf[cle] = if c then c.Nom else nil
		elseif n and Preferences.Bascules[cle] ~= nil then
			neuf[cle] = n == 1
		else
			neuf[cle] = n
		end
	end
	return Preferences.valider(neuf)
end

-- Le viseur de départ, sans toucher aux autres réglages.
function Viseur.depart(v: Preferences.Valeurs): Preferences.Valeurs
	local neuf: any = table.clone(v)
	for _, cle in ORDRE do
		neuf[cle] = nil
	end
	return Preferences.valider(neuf)
end

-- Un viseur au hasard, toujours lisible. `tirer(a, b)` : entier entre les deux.
function Viseur.hasard(v: Preferences.Valeurs, tirer: (number, number) -> number): Preferences.Valeurs
	local neuf: any = Viseur.depart(v)
	neuf.ViseurForme = Preferences.Formes[tirer(1, #Preferences.Formes)]
	repeat
		neuf.ViseurCouleur = Preferences.Couleurs[tirer(1, #Preferences.Couleurs)].Nom
	until neuf.ViseurCouleur ~= "Noir"
	neuf.ViseurTeinte, neuf.ViseurVif = tirer(0, 72) * 5, tirer(10, 20) * 5
	neuf.ViseurTaille = 80 + tirer(0, 12) * 5
	neuf.ViseurLongueur, neuf.ViseurTrait, neuf.ViseurEcart = tirer(4, 14), tirer(1, 4), tirer(1, 9)
	neuf.ViseurContour = tirer(0, 2)
	if tirer(1, 3) == 1 then
		neuf.ViseurPoint = tirer(2, 5)
		neuf.ViseurPointCouleur = Preferences.Couleurs[tirer(1, 7)].Nom
	end
	if tirer(1, 3) == 1 then
		neuf.ViseurTourne = tirer(-5, 5) * 10
	end
	neuf.ViseurBouge = tirer(0, 5) * 10
	return Preferences.valider(neuf)
end

-- Identifiant d'une image dans ce que le joueur a collé : le nombre seul, « rbxassetid://... » ou un lien du site de Roblox.
function Viseur.lireImage(texte: string): number?
	local propre = texte:gsub("%s", "")
	local trouve = propre:match("^%d+$") or propre:match("rbxassetid://(%d+)") or propre:match("[?&]id=(%d+)") or propre:match("[?&]assetId=(%d+)")
		or propre:match("/asset/(%d+)") or propre:match("/library/(%d+)") or propre:match("/catalog/(%d+)") or propre:match("/decals?/(%d+)")
		or propre:match("/(%d%d%d%d%d+)")
	local id = if trouve then tonumber(trouve) else nil
	return if id and id >= 1 and id < Preferences.ImageMax then id else nil
end

return Viseur
