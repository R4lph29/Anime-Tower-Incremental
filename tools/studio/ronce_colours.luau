-- Second Play review 2026-12-04 (rule 76), Edit mode only: Capitaine Ronce's
-- template ReplicatedStorage.QuaisProps.CapitaineRonce (Open Cloud asset
-- 112242730077643, imported from work/ronce/Ronce_Zone01_Attacks.glb) came in
-- with every MeshPart default grey: the import keeps the textures of the 4
-- textured materials but drops the plain baseColorFactor of the 13 others.
-- Each MeshPart is named after its glTF mesh (Roblox names an imported
-- MeshPart after the mesh data), and each glTF mesh has one primitive with one
-- material: MESH maps the name to the material, MAT holds the material's
-- colour (baseColorFactor, linear, converted to sRGB 0-255) or the name of
-- its texture (Ronce_<x>_pattern.png). Textured parts get TEX[<name>] as
-- TextureID and the texture's mean colour as Color (seen only if the texture
-- fails). Tables generated from the GLB's JSON (materials, meshes) on
-- 2026-12-04. First Color / TextureID kept in R76_* attributes; MODE
-- "restore" puts them back. Never saves.
local MODE = "apply" -- "apply" or "restore"
local MAT = {{52,54,74},"Ronce_boot_pattern",{197,154,88},{20,21,30},"Ronce_trousers_pattern",{185,84,77},{150,64,60},"Ronce_skin_pat_pattern",{128,174,145},"Ronce_coat_pattern",{100,99,140},{153,149,194},{32,35,55},{28,18,28},{239,232,207},{21,19,29},{244,231,203}}
local MESH = {
  ["Ronce_Leg_L_BootCuff"]=1,
  ["Ronce_Leg_L_BootFoot"]=2,
  ["Ronce_Leg_L_BootShaft"]=2,
  ["Ronce_Leg_L_BootToe"]=1,
  ["Ronce_Leg_L_Buckle"]=3,
  ["Ronce_Leg_L_Sole"]=4,
  ["Ronce_Leg_L_Trouser"]=5,
  ["Ronce_Leg_R_BootCuff"]=1,
  ["Ronce_Leg_R_BootFoot"]=2,
  ["Ronce_Leg_R_BootShaft"]=2,
  ["Ronce_Leg_R_BootToe"]=1,
  ["Ronce_Leg_R_Buckle"]=3,
  ["Ronce_Leg_R_Sole"]=4,
  ["Ronce_Leg_R_Trouser"]=5,
  ["Ronce_Pelvis"]=5,
  ["Ronce_Sash"]=6,
  ["Ronce_Sash_Fold"]=7,
  ["Ronce_Sash_Knot"]=6,
  ["Ronce_Sash_Tail_A"]=6,
  ["Ronce_Sash_Tail_B"]=7,
  ["Ronce_Abs"]=8,
  ["Ronce_Arm_L_Cuff"]=9,
  ["Ronce_Arm_L_CuffBand"]=3,
  ["Ronce_Arm_L_Shoulder"]=10,
  ["Ronce_Arm_L_Sleeve"]=10,
  ["Ronce_Arm_L_FingerGap_1"]=11,
  ["Ronce_Arm_L_FingerGap_2"]=11,
  ["Ronce_Arm_L_FingerGap_3"]=11,
  ["Ronce_Arm_L_Fingers"]=12,
  ["Ronce_Arm_L_Fist"]=12,
  ["Ronce_Arm_L_Forearm"]=8,
  ["Ronce_Arm_L_KnuckleLine"]=11,
  ["Ronce_Arm_L_Thumb"]=12,
  ["Ronce_Arm_R_Cuff"]=9,
  ["Ronce_Arm_R_CuffBand"]=3,
  ["Ronce_Arm_R_Shoulder"]=10,
  ["Ronce_Arm_R_Sleeve"]=10,
  ["Ronce_Arm_R_FingerGap_1"]=11,
  ["Ronce_Arm_R_FingerGap_2"]=11,
  ["Ronce_Arm_R_FingerGap_3"]=11,
  ["Ronce_Arm_R_Fingers"]=12,
  ["Ronce_Arm_R_Fist"]=12,
  ["Ronce_Arm_R_Forearm"]=8,
  ["Ronce_Arm_R_KnuckleLine"]=11,
  ["Ronce_Arm_R_Thumb"]=12,
  ["Ronce_Chest"]=11,
  ["Ronce_Coat_Back"]=10,
  ["Ronce_Coat_CollarBack"]=10,
  ["Ronce_Coat_CollarLining"]=9,
  ["Ronce_Coat_Emblem_Bar"]=3,
  ["Ronce_Coat_Emblem_Gem"]=6,
  ["Ronce_Coat_Emblem_Plate"]=3,
  ["Ronce_Coat_L_Button_1"]=3,
  ["Ronce_Coat_L_Button_2"]=3,
  ["Ronce_Coat_L_Front"]=10,
  ["Ronce_Coat_L_Lapel"]=9,
  ["Ronce_Coat_L_LapelTop"]=9,
  ["Ronce_Coat_L_Skirt"]=10,
  ["Ronce_Coat_L_SkirtLining"]=9,
  ["Ronce_Coat_L_Tail"]=10,
  ["Ronce_Coat_L_TailLining"]=9,
  ["Ronce_Coat_L_TailTip"]=10,
  ["Ronce_Coat_L_Yoke"]=10,
  ["Ronce_Coat_R_Button_1"]=3,
  ["Ronce_Coat_R_Button_2"]=3,
  ["Ronce_Coat_R_Front"]=10,
  ["Ronce_Coat_R_Lapel"]=9,
  ["Ronce_Coat_R_LapelTop"]=9,
  ["Ronce_Coat_R_Skirt"]=10,
  ["Ronce_Coat_R_SkirtLining"]=9,
  ["Ronce_Coat_R_Tail"]=10,
  ["Ronce_Coat_R_TailLining"]=9,
  ["Ronce_Coat_R_TailTip"]=10,
  ["Ronce_Coat_R_Yoke"]=10,
  ["Ronce_Coat_YokeBack"]=10,
  ["Ronce_DorsalFin"]=12,
  ["Ronce_Hair_Back"]=13,
  ["Ronce_Hair_Cap"]=13,
  ["Ronce_Hair_Lock_C_B"]=13,
  ["Ronce_Hair_Lock_C_A"]=13,
  ["Ronce_Hair_Lock_L1_B"]=13,
  ["Ronce_Hair_Lock_L1_A"]=13,
  ["Ronce_Hair_Lock_L2_B"]=13,
  ["Ronce_Hair_Lock_L2_A"]=13,
  ["Ronce_Hair_Lock_L3_B"]=13,
  ["Ronce_Hair_Lock_L3_A"]=13,
  ["Ronce_Hair_Lock_L4_B"]=13,
  ["Ronce_Hair_Lock_L4_A"]=13,
  ["Ronce_Hair_Lock_R1_B"]=13,
  ["Ronce_Hair_Lock_R1_A"]=13,
  ["Ronce_Hair_Lock_R2_B"]=13,
  ["Ronce_Hair_Lock_R2_A"]=13,
  ["Ronce_Hair_Lock_R3_B"]=13,
  ["Ronce_Hair_Lock_R3_A"]=13,
  ["Ronce_Hair_Lock_R4_B"]=13,
  ["Ronce_Hair_Lock_R4_A"]=13,
  ["Ronce_Hair_Peak"]=13,
  ["Ronce_Head_Cheeks"]=12,
  ["Ronce_Head_Chin"]=12,
  ["Ronce_Head_Cranium"]=12,
  ["Ronce_Head_GrinCorner_L"]=14,
  ["Ronce_Head_GrinCorner_R"]=14,
  ["Ronce_Head_Jaw"]=8,
  ["Ronce_Head_L_Brow"]=12,
  ["Ronce_Head_L_Eye"]=15,
  ["Ronce_Head_L_FinEar"]=12,
  ["Ronce_Head_L_FinEarInner"]=11,
  ["Ronce_Head_L_HairTemple"]=13,
  ["Ronce_Head_L_Lid"]=11,
  ["Ronce_Head_L_Pupil"]=16,
  ["Ronce_Head_L_Socket"]=11,
  ["Ronce_Head_MouthCavity"]=14,
  ["Ronce_Head_Muzzle"]=12,
  ["Ronce_Head_NoseRoot"]=12,
  ["Ronce_Head_R_Brow"]=12,
  ["Ronce_Head_R_Eye"]=15,
  ["Ronce_Head_R_FinEar"]=12,
  ["Ronce_Head_R_FinEarInner"]=11,
  ["Ronce_Head_R_HairTemple"]=13,
  ["Ronce_Head_R_Lid"]=11,
  ["Ronce_Head_R_Pupil"]=16,
  ["Ronce_Head_R_Socket"]=11,
  ["Ronce_Nose_Saw_1L1"]=11,
  ["Ronce_Nose_Saw_1L2"]=11,
  ["Ronce_Nose_Saw_1R1"]=11,
  ["Ronce_Nose_Saw_1R2"]=11,
  ["Ronce_Nose_Saw_2L1"]=11,
  ["Ronce_Nose_Saw_2L2"]=11,
  ["Ronce_Nose_Saw_2R1"]=11,
  ["Ronce_Nose_Saw_2R2"]=11,
  ["Ronce_Nose_Saw_3L1"]=11,
  ["Ronce_Nose_Saw_3L2"]=11,
  ["Ronce_Nose_Saw_3R1"]=11,
  ["Ronce_Nose_Saw_3R2"]=11,
  ["Ronce_Nose_Saw_4L1"]=11,
  ["Ronce_Nose_Saw_4L2"]=11,
  ["Ronce_Nose_Saw_4R1"]=11,
  ["Ronce_Nose_Saw_4R2"]=11,
  ["Ronce_Nose_Step_1"]=12,
  ["Ronce_Nose_Step_2"]=12,
  ["Ronce_Nose_Step_3"]=12,
  ["Ronce_Nose_Step_4"]=12,
  ["Ronce_Tooth_Lo_1"]=17,
  ["Ronce_Tooth_Lo_2"]=17,
  ["Ronce_Tooth_Lo_3"]=17,
  ["Ronce_Tooth_Lo_4"]=17,
  ["Ronce_Tooth_Lo_5"]=17,
  ["Ronce_Tooth_Lo_6"]=17,
  ["Ronce_Tooth_LoSide_L1"]=17,
  ["Ronce_Tooth_LoSide_L2"]=17,
  ["Ronce_Tooth_LoSide_L3"]=17,
  ["Ronce_Tooth_LoSide_L4"]=17,
  ["Ronce_Tooth_LoSide_R1"]=17,
  ["Ronce_Tooth_LoSide_R2"]=17,
  ["Ronce_Tooth_LoSide_R3"]=17,
  ["Ronce_Tooth_LoSide_R4"]=17,
  ["Ronce_Tooth_Up_1"]=17,
  ["Ronce_Tooth_Up_2"]=17,
  ["Ronce_Tooth_Up_3"]=17,
  ["Ronce_Tooth_Up_4"]=17,
  ["Ronce_Tooth_Up_5"]=17,
  ["Ronce_Tooth_Up_6"]=17,
  ["Ronce_Tooth_Up_7"]=17,
  ["Ronce_Tooth_UpSide_L1"]=17,
  ["Ronce_Tooth_UpSide_L2"]=17,
  ["Ronce_Tooth_UpSide_L3"]=17,
  ["Ronce_Tooth_UpSide_R1"]=17,
  ["Ronce_Tooth_UpSide_R2"]=17,
  ["Ronce_Tooth_UpSide_R3"]=17,
  ["Ronce_Neck"]=11,
  ["Ronce_Pecs"]=12,
  ["Ronce_Sternum"]=11,
  ["Ronce_Yoke"]=12,
}
-- the textures: the 4 uploaded with the model by the Open Cloud import
-- (same images, Ronce_<x>_pattern.png); replace an id here to swap one
local TEX = {
	Ronce_boot_pattern = "rbxassetid://90011057877865",
	Ronce_trousers_pattern = "rbxassetid://107179955127399",
	Ronce_skin_pat_pattern = "rbxassetid://124381297060043",
	Ronce_coat_pattern = "rbxassetid://115744416962783",
}
-- the mean colour of each texture (sRGB), for Color
local TEXMEAN = {
	Ronce_boot_pattern = { 38, 40, 56 },
	Ronce_trousers_pattern = { 56, 57, 72 },
	Ronce_skin_pat_pattern = { 153, 148, 193 },
	Ronce_coat_pattern = { 35, 60, 80 },
}

local model = game.ReplicatedStorage.QuaisProps.CapitaineRonce
local log = { mode = MODE, colour = 0, textured = 0, unknown = {} }
for _, p in model:GetDescendants() do
	if p:IsA("MeshPart") then
		if MODE == "restore" then
			if p:GetAttribute("R76_Color") ~= nil then
				p.Color = p:GetAttribute("R76_Color")
				p.TextureID = p:GetAttribute("R76_Tex")
				p:SetAttribute("R76_Color", nil)
				p:SetAttribute("R76_Tex", nil)
			end
		else
			local m = MESH[p.Name]
			if m == nil then
				table.insert(log.unknown, p.Name)
			else
				if p:GetAttribute("R76_Color") == nil then
					p:SetAttribute("R76_Color", p.Color)
					p:SetAttribute("R76_Tex", p.TextureID)
				end
				local mat = MAT[m]
				if type(mat) == "string" then
					p.TextureID = TEX[mat]
					local c = TEXMEAN[mat]
					p.Color = Color3.fromRGB(c[1], c[2], c[3])
					log.textured += 1
				else
					p.Color = Color3.fromRGB(mat[1], mat[2], mat[3])
					log.colour += 1
				end
			end
		end
	end
end
return ("%s: %d plain colours, %d textured, unknown: %s"):format(log.mode, log.colour, log.textured, table.concat(log.unknown, ","))
