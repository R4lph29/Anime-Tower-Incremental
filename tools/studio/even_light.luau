--!strict
-- Studio script, Edit mode (command bar, or the Studio MCP's execute_luau):
-- round 13, rule 41. Even, soft, warm light in every room of zone 1
-- (Zone_01_Arlong.Salles): every lamp at the same brightness and colour, the
-- same lamps lit on both sides of each room.
--   * every light: Brightness 1 (was 1.6, and 1.2 for the registre's two
--     lanterns; the crates' room has had 1 since tools/studio/crate_pier.luau:
--     softer on the walls the lamps hang on), Color (255, 207, 130), no
--     shadows. The ranges stay: one per room for its wall lamps (crates 22
--     with the pier's four lanterns, titles 26, arena 30, the others 25), 16
--     for the registre's lanterns;
--   * the den (E02): its three lit wall lamps were two on one side (local -x,
--     z -9.5 and 18.5) and one on the other (+x, z 4.5), the +x lamps at
--     -9.5 and 18.5 dark. The +x lamps at -9.5 and 18.5 get the light, the
--     one at 4.5 goes out (its glass still glows; the two hanging lamps light
--     the middle): two and two, face to face.
-- Checked after the run by mirroring every lit lamp across its room: all
-- match (the crates' pier lanterns mirror across the pier, 1.3 studs off the
-- room's middle, in line with the doorway).
-- Every light it changes keeps its first values in the attribute
-- R13LightOrig ("brightness,range,r,g,b,enabled"); the lights it adds carry
-- R13Gen. Replayable.

local ChangeHistoryService = game:GetService("ChangeHistoryService")

local BRIGHTNESS = 1
local COLOR = Color3.fromRGB(255, 207, 130)

local salles =
	workspace:WaitForChild("Piece carree"):WaitForChild("Zone_01_Arlong"):WaitForChild("Salles")

local recording = ChangeHistoryService:TryBeginRecording("even_light")

local function keep(l: Light)
	if l:GetAttribute("R13LightOrig") == nil and not l:GetAttribute("R13Gen") then
		local range = if l:IsA("PointLight")
				or l:IsA("SpotLight")
				or l:IsA("SurfaceLight")
			then l.Range
			else 0
		l:SetAttribute(
			"R13LightOrig",
			string.format(
				"%g,%g,%d,%d,%d,%s",
				l.Brightness,
				range,
				math.round(l.Color.R * 255),
				math.round(l.Color.G * 255),
				math.round(l.Color.B * 255),
				tostring(l.Enabled)
			)
		)
	end
end

-- the den: the +x wall lamps at local z -9.5 and 18.5 lit, the one at 4.5 out
local den = salles:FindFirstChild("E02 - Galerie des prises") :: Model?
if den then
	local frame = den:GetPivot()
	local function glassAt(x: number, z: number): BasePart?
		for _, p in den:GetDescendants() do
			if p:IsA("BasePart") and p.Name == "Verre ambré" then
				local l = frame:PointToObjectSpace(p.Position)
				if
					math.abs(l.X - x) < 0.6
					and math.abs(l.Z - z) < 0.6
					and math.abs(l.Y - 2.3) < 0.6
				then
					return p
				end
			end
		end
		return nil
	end
	local source = assert(glassAt(-24.5, -9.5), "the den's -x lamp at -9.5")
	local model = source:FindFirstChildOfClass("PointLight")
	for _, z in { -9.5, 18.5 } do
		local glass = assert(glassAt(24.5, z), `the den's +x lamp at {z}`)
		if not glass:FindFirstChildOfClass("PointLight") and model then
			local light = model:Clone()
			light:SetAttribute("R13LightOrig", nil)
			light:SetAttribute("R13Gen", true)
			light.Parent = glass
		end
	end
	local middle = glassAt(24.5, 4.5)
	local light = middle and middle:FindFirstChildOfClass("PointLight")
	if light then
		keep(light)
		light.Enabled = false
	end
end

local report: { string } = {}
for _, room in salles:GetChildren() do
	local lit, off = 0, 0
	local ranges: { [number]: boolean } = {}
	for _, l in room:GetDescendants() do
		if l:IsA("Light") then
			keep(l)
			l.Brightness = BRIGHTNESS
			l.Color = COLOR
			l.Shadows = false
			if l.Enabled then
				lit += 1
				if l:IsA("PointLight") or l:IsA("SpotLight") or l:IsA("SurfaceLight") then
					ranges[l.Range] = true
				end
			else
				off += 1
			end
		end
	end
	local r: { string } = {}
	for range in ranges do
		table.insert(r, tostring(range))
	end
	table.sort(r)
	table.insert(report, `{room.Name}: {lit} lit ({off} off), range {table.concat(r, "/")}`)
end
table.sort(report)

if recording then
	ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
end
print(`[even_light] brightness {BRIGHTNESS}: {table.concat(report, "; ")}`)
return table.concat(report, "; ")
