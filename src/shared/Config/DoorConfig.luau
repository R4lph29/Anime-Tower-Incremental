--!strict
-- Porte du premier etage de la zone 1 (la porte du registre des Quais). Prix en
-- argent, une seule fois par joueur. Les deux nombres se reglent dans
-- QuaisTuning (Doors.registre et Stairs.roomSteps.registre) : le script Studio
-- et les regles du serveur lisent les memes.
-- selene: allow(incorrect_standard_library_use)
local QuaisTuning = require("./QuaisTuning")

local DoorConfig = {}
DoorConfig.Price = QuaisTuning.Doors.registre
DoorConfig.StepsNeeded = QuaisTuning.Stairs.roomSteps.registre -- marches a acheter avant de pouvoir payer la porte
return DoorConfig
