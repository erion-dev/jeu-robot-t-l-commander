--!strict
-- Remet les pièces du modèle importé (GLB envoyé sur Roblox) dans le repère de leur segment.
-- L'importateur de Roblox peut changer l'échelle, l'origine et tourner le tout par quarts de tour :
-- on compare avec les positions connues de la fiche. Calcul pur, testé hors de Roblox.

export type Piece = { Nom: string, Segment: string, Centre: Vector3, Taille: Vector3, Envoi: Vector3 }
export type Importee = { CFrame: CFrame, Size: Vector3 }

local Assemblage = {}

-- Renvoie, pour chaque nom, le repère et la taille de la pièce dans son segment, et l'erreur moyenne
-- de placement en studs (proche de 0 si le modèle importé est bien celui de la fiche).
function Assemblage.normaliser(fiche: { Piece }, importees: { [string]: Importee }): ({ [string]: Importee }, number)
	local n = #fiche
	local centreFiche, centreImport = Vector3.zero, Vector3.zero
	for _, piece in fiche do
		local importee = importees[piece.Nom]
		assert(importee, `pièce absente du modèle importé : {piece.Nom}`)
		centreFiche += piece.Envoi / n
		centreImport += importee.CFrame.Position / n
	end
	local etendueFiche, etendueImport = 0, 0
	for _, piece in fiche do
		etendueFiche += (piece.Envoi - centreFiche).Magnitude
		etendueImport += (importees[piece.Nom].CFrame.Position - centreImport).Magnitude
	end
	local echelle = etendueFiche / etendueImport

	local meilleur, erreur = CFrame.identity, math.huge
	for quart = 0, 3 do
		local tour = CFrame.Angles(0, quart * math.pi / 2, 0)
		local somme = 0
		for _, piece in fiche do
			local place = tour * ((importees[piece.Nom].CFrame.Position - centreImport) * echelle) + centreFiche
			somme += (place - piece.Envoi).Magnitude / n
		end
		if somme < erreur then
			meilleur, erreur = tour, somme
		end
	end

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
