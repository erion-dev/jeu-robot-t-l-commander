--[[
	Charge un module du jeu dans Lune avec les types Roblox (Instance, Vector3, CFrame,
	Color3, Enum...) comme dans Roblox. Seul require possible : par un chemin relatif
	(script.Parent.Nom, script.Parent.Parent.Dossier.Nom). Les chemins partent de la racine
	du dépôt (lancer les tests depuis la racine).
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local faux = require("./faux")

local globals = {
	Instance = roblox.Instance,
	Vector2 = roblox.Vector2,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	BrickColor = roblox.BrickColor,
	UDim = roblox.UDim,
	UDim2 = roblox.UDim2,
	NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence,
	Font = roblox.Font,
	Enum = roblox.Enum,
}

local loaded: { [string]: any } = {}

-- Dossier ou module du projet ; notre require charge à son tour le fichier `Chemin`.
local function noeud(chemin: string): any
	return setmetatable({ Chemin = chemin }, {
		__index = function(_, name)
			return noeud(if name == "Parent" then chemin:match("^(.*)/") or "." else `{chemin}/{name}`)
		end,
	})
end

local function load(path: string): any
	local env: { [string]: any } = table.clone(globals)
	env.script = { Parent = noeud(path:match("^(.*)/") or ".") }
	env.require = function(module: any): any
		local target = `{module.Chemin}.luau`
		if loaded[target] == nil then
			loaded[target] = load(target)
		end
		return loaded[target]
	end
	-- Un test peut imiter le monde de Roblox : voir faux.luau.
	env.workspace = setmetatable({}, {
		__index = function(_, nom)
			return faux.workspace[nom]
		end,
	})
	setmetatable(env, { __index = getfenv() })
	return luau.load(fs.readFile(path), { debugName = path, environment = env })()
end

return load
