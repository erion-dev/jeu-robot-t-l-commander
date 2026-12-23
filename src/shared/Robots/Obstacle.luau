--!strict
-- Avancer sans jamais entrer dans un mur, même pendant un élan : on regarde devant avant de bouger, et on garde seulement la part
-- du mouvement qui longe le mur. Sert aux robots (Conduite) et au joueur à pied (MarcheController).

local Obstacle = {}

local MARGE = 0.3 -- studs gardés entre la boîte et le mur

-- Tout ce qui arrête un corps : les cartes et leurs barrières invisibles.
function Obstacle.filtre(): RaycastParams
	local r = RaycastParams.new()
	r.FilterType = Enum.RaycastFilterType.Include
	r.FilterDescendantsInstances = { workspace:WaitForChild("Arene"), workspace:WaitForChild("Barrieres") }
	return r
end

-- Studs libres devant cette boîte dans la direction `vers` (longueur 1), et le mur touché.
function Obstacle.libre(cadre: CFrame, taille: Vector3, vers: Vector3, distance: number, filtre: RaycastParams): (number, Vector3?)
	local touche = workspace:Blockcast(cadre, taille, vers * (distance + MARGE), filtre)
	if not touche then
		return distance, nil
	end
	local plat = touche.Normal * Vector3.new(1, 0, 1)
	-- Un dessus ou une pente douce ne barre pas la route.
	if plat.Magnitude < 0.5 or plat:Dot(vers) >= 0 then
		return distance, nil
	end
	return math.max(touche.Distance - MARGE, 0), plat.Unit
end

-- Vitesse à plat qui n'entre dans aucun mur pendant `dt`. Deux regards : le second pour les coins. Rend vrai si un mur a gêné.
function Obstacle.glisser(cadre: CFrame, taille: Vector3, vitesse: Vector3, dt: number, filtre: RaycastParams): (Vector3, boolean)
	local v = vitesse
	local gene = false
	local temps = math.max(dt, 1 / 60) * 1.5
	for _ = 1, 2 do
		local allure = v.Magnitude
		if allure < 0.05 then
			return v, gene
		end
		local vers = v / allure
		local libre, mur = Obstacle.libre(cadre, taille, vers, allure * temps, filtre)
		if not mur then
			return v, gene
		end
		gene = true
		local rentre = -v:Dot(mur) -- part qui va vers le mur
		local permis = libre * -vers:Dot(mur) / temps
		if rentre > permis then
			v += mur * (rentre - permis)
		end
	end
	-- Un coin : le second mur renvoie peut-être vers le premier.
	local allure = v.Magnitude
	if allure > 0.05 then
		local libre, mur = Obstacle.libre(cadre, taille, v / allure, allure * temps, filtre)
		if mur then
			v *= math.clamp(libre / (allure * temps), 0, 1)
		end
	end
	return v, gene
end

return Obstacle
