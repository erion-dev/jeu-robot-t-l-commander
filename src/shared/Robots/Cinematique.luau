--!strict
--!native
-- Géométrie d'une patte à deux os : où mettre la cuisse, le tibia et la pince pour que le pied
-- touche un point. Calcul pur, testé hors de Roblox.
-- Repère d'un segment : articulation à l'origine, X vers le pied, Y en haut.

export type Mesures = {
	HancheVersGenou: Vector2,
	GenouVersCheville: Vector2,
	HauteurPince: number,
}
export type Pose = { Cuisse: CFrame, Tibia: CFrame, Pince: CFrame, Atteint: boolean }

local Cinematique = {}

-- corps : repère du robot dans le monde. pied : point du sol visé. ouverture : bascule de la pince.
function Cinematique.patte(corps: CFrame, hanche: Vector3, m: Mesures, pied: Vector3, ouverture: number): Pose
	local a, b = m.HancheVersGenou.Magnitude, m.GenouVersCheville.Magnitude
	local cible = corps:PointToObjectSpace(pied + Vector3.new(0, m.HauteurPince, 0)) - hanche
	local lacet = math.atan2(-cible.Z, cible.X)
	local r = math.sqrt(cible.X * cible.X + cible.Z * cible.Z)
	local brute = math.sqrt(r * r + cible.Y * cible.Y)
	local d = math.clamp(brute, math.abs(b - a) + 0.05, a + b - 0.02)

	local vise = math.atan2(cible.Y, r)
	local angleCuisse = vise + math.acos(math.clamp((a * a + d * d - b * b) / (2 * a * d), -1, 1))
	local gx, gy = a * math.cos(angleCuisse), a * math.sin(angleCuisse)
	local cx, cy = d * math.cos(vise), d * math.sin(vise)
	local angleTibia = math.atan2(cy - gy, cx - gx)

	local plan = corps * CFrame.new(hanche) * CFrame.Angles(0, lacet, 0)
	local reposCuisse = math.atan2(m.HancheVersGenou.Y, m.HancheVersGenou.X)
	local reposTibia = math.atan2(m.GenouVersCheville.Y, m.GenouVersCheville.X)
	return {
		Cuisse = plan * CFrame.Angles(0, 0, angleCuisse - reposCuisse),
		Tibia = plan * CFrame.new(gx, gy, 0) * CFrame.Angles(0, 0, angleTibia - reposTibia),
		Pince = plan * CFrame.new(cx, cy, 0) * CFrame.Angles(0, 0, ouverture),
		Atteint = math.abs(brute - d) < 1e-3,
	}
end

-- Place d'une mâchoire dans le repère de la pince. `cote` : -1 (Int) ou 1 (Ext) ; `angle` : 0 fermée.
function Cinematique.machoire(charniere: Vector2, cote: number, angle: number): CFrame
	local pivot = CFrame.new(charniere.X * cote, charniere.Y, 0)
	return pivot * CFrame.Angles(0, 0, angle * cote) * pivot:Inverse()
end

return Cinematique
