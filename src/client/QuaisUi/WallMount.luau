--!strict
-- Finds a board or sign part the world builds under Workspace.Quais (by name,
-- at any depth), also when it shows up later (streaming, the world rebuilt),
-- so a SurfaceGui can be drawn on it. Not a controller.
local Workspace = game:GetService("Workspace")

local WallMount = {}

local WAIT = 60 -- seconds the Quais folder is waited for

--- Calls `onFound(part)` with the first BasePart under Workspace.Quais named
--- one of `names`, now or when it appears, and again if a new part of such a
--- name appears later (the world rebuilt). Returns a function that stops it.
function WallMount.watch(names: { string }, onFound: (part: BasePart) -> ()): () -> ()
	local wanted: { [string]: boolean } = {}
	for _, name in names do
		wanted[name] = true
	end
	local stopped = false
	local connection: RBXScriptConnection? = nil

	local function check(item: Instance)
		if not stopped and item:IsA("BasePart") and wanted[item.Name] then
			onFound(item)
		end
	end

	task.spawn(function()
		local folder = Workspace:WaitForChild("Quais", WAIT)
		if folder == nil or stopped then
			return
		end
		connection = folder.DescendantAdded:Connect(check)
		for _, item in folder:GetDescendants() do
			check(item)
		end
	end)

	return function()
		stopped = true
		if connection then
			connection:Disconnect()
		end
	end
end

--- The BasePart under Workspace.Quais named `name`, if it is there now.
function WallMount.find(name: string): BasePart?
	local folder = Workspace:FindFirstChild("Quais")
	local part = if folder then folder:FindFirstChild(name, true) else nil
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

return WallMount
