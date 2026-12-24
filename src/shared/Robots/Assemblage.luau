--!strict
-- Remet les pièces du modèle importé (GLB envoyé sur Roblox) dans le repère de leur segment.
-- L'importateur de Roblox peut changer l'échelle, l'origine et tourner le tout par quarts de tour :
-- on compare avec les positions connues de la fiche. Calcul pur, testé hors de Roblox.

export type Piece = { Nom: string, Segment: string, Centre: Vector3, Taille: Vector3, Envoi: Vector3 }
export type Importee = { CFrame: CFrame, Size: Vector3 }

local Assemblage = {}

local ECART = 1.2 -- studs au plus entre une pièce mal nommée et sa place, une fois le modèle à l'échelle

-- Le modèle entier : échelle, quart de tour et centres, d'après ces pièces-là. `trouvees` : nom → pièce importée.
local function reperer(fiche: { Piece }, trouvees: { [string]: Importee }): (number, CFrame, Vector3, Vector3, number)
	local n = #fiche
	local centreFiche, centreImport = Vector3.zero, Vector3.zero
	for _, piece in fiche do
		centreFiche += piece.Envoi / n
		centreImport += trouvees[piece.Nom].CFrame.Position / n
	end
	local etendueFiche, etendueImport = 0, 0
	for _, piece in fiche do
		etendueFiche += (piece.Envoi - centreFiche).Magnitude
		etendueImport += (trouvees[piece.Nom].CFrame.Position - centreImport).Magnitude
	end
	local echelle = etendueFiche / etendueImport
	local meilleur, erreur = CFrame.identity, math.huge
	for quart = 0, 3 do
		local tour = CFrame.Angles(0, quart * math.pi / 2, 0)
		local somme = 0
		for _, piece in fiche do
			local place = tour * ((trouvees[piece.Nom].CFrame.Position - centreImport) * echelle) + centreFiche
			somme += (place - piece.Envoi).Magnitude / n
		end
		if somme < erreur then
			meilleur, erreur = tour, somme
		end
	end
	return echelle, meilleur, centreFiche, centreImport, erreur
end

-- Retrouve chaque pièce de la fiche parmi celles du modèle importé : par son nom, sinon (nom changé ou en double) par sa place, d'après les
-- autres. Rend nom → numéro dans `parts` ; une pièce introuvable n'y est pas.
function Assemblage.apparier(fiche: { Piece }, parts: { { Nom: string, CFrame: CFrame, Size: Vector3 } }): { [string]: number }
	local parNom: { [string]: { number } } = {}
	for i, p in parts do
		parNom[p.Nom] = parNom[p.Nom] or {}
		table.insert(parNom[p.Nom], i)
	end
	local trouves: { [string]: number }, pris: { [number]: boolean } = {}, {}
	local sures: { Piece }, doutes: { Piece } = {}, {}
	local importees: { [string]: Importee } = {}
	for _, piece in fiche do
		local la = parNom[piece.Nom]
		if la and #la == 1 then
			trouves[piece.Nom], pris[la[1]] = la[1], true
			importees[piece.Nom] = parts[la[1]]
			table.insert(sures, piece)
		else
			table.insert(doutes, piece)
		end
	end
	if #doutes == 0 or #sures < 3 then
		return trouves
	end
	local echelle, tour, centreFiche, centreImport = reperer(sures, importees)
	for _, piece in doutes do
		local choix: number?, record = nil, ECART
		for i, p in parts do
			local d = (tour * ((p.CFrame.Position - centreImport) * echelle) + centreFiche - piece.Envoi).Magnitude
			if not pris[i] and d < record then
				choix, record = i, d
			end
		end
		if choix then
			trouves[piece.Nom], pris[choix] = choix, true
		end
	end
	return trouves
end

-- Renvoie, pour chaque nom, le repère et la taille de la pièce dans son segment, et l'erreur moyenne
-- de placement en studs (proche de 0 si le modèle importé est bien celui de la fiche).
function Assemblage.normaliser(fiche: { Piece }, importees: { [string]: Importee }): ({ [string]: Importee }, number)
	for _, piece in fiche do
		assert(importees[piece.Nom], `pièce absente du modèle importé : {piece.Nom}`)
	end
	local echelle, meilleur, _, _, erreur = reperer(fiche, importees)
	local resultat = {}
	for _, piece in fiche do
		local importee = importees[piece.Nom]
		resultat[piece.Nom] = {
			CFrame = CFrame.new(piece.Centre) * meilleur * importee.CFrame.Rotation,
			Size = importee.Size * echelle,
		}
	end
	return resultat, erreur
end

return Assemblage
