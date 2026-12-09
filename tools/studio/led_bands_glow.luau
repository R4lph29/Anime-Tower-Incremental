--!strict
-- Studio script, Edit mode: owner's request of 2026-12-08, "a little more light
-- from the blue wall bands, on the stairs and on the walls, not a stronger neon".
-- Adds one soft SurfaceLight ("LedGlow") to every landing ring band of the tower
-- (Workspace.Piece carree.Tour_DecorPass.LandingRings, the "*_Line_*" parts),
-- facing the shaft. No shadows. Replayable: removes its own lights first.
local BRIGHTNESS = 3
local RANGE = 18
local rings = workspace["Piece carree"].Tour_DecorPass.LandingRings
local center = Vector3.new(4987.9, 0, -87.2) -- the middle of the shaft
local count = 0
for _, band in rings:GetChildren() do
	if band:IsA("BasePart") and string.find(band.Name, "_Line_", 1, true) then
		for _, old in band:GetChildren() do
			if old.Name == "LedGlow" then
				old:Destroy()
			end
		end
		local to = (Vector3.new(center.X - band.Position.X, 0, center.Z - band.Position.Z)).Unit
		local cf = band.CFrame
		local best, bestDot = Enum.NormalId.Front, -2
		for _, axis in
			{
				{ Enum.NormalId.Right, cf.RightVector },
				{ Enum.NormalId.Left, -cf.RightVector },
				{ Enum.NormalId.Front, cf.LookVector },
				{ Enum.NormalId.Back, -cf.LookVector },
			} :: { { any } }
		do
			local d = (axis[2] :: Vector3):Dot(to)
			if d > bestDot then
				best, bestDot = axis[1] :: Enum.NormalId, d
			end
		end
		local light = Instance.new("SurfaceLight")
		light.Name = "LedGlow"
		light.Face = best
		light.Color = Color3.fromHex("#4FE3D6")
		light.Brightness = BRIGHTNESS
		light.Range = RANGE
		light.Angle = 170
		light.Shadows = false
		light.Parent = band
		count += 1
	end
end
print(`{count} LED bands lit`)
