
ix.claire = ix.claire or {}
//print("nvm")
-- ix.claire.alreadyInit = ix.claire.alreadyInit or false

-- local function DrawEquippableSetup()
--     local oldPaint = vgui.GetControlTable("ixItemIcon").Paint
-- 	vgui.GetControlTable("ixItemIcon").Paint = function(self, w, h)
-- 		-- Draw the default background
-- 		if oldPaint then oldPaint(self, w, h) end

-- 		-- Call the item's PreDraw if it exists
-- 		local itemTable = self:GetItemTable()
-- 		if itemTable and itemTable.PreDraw then
-- 			itemTable:PreDraw(self, itemTable, w, h)
-- 		end
-- 	end
-- end
-- if ix.claire.alreadyInit then
--     DrawEquippableSetup()
-- end
-- hook.Add("InitPostEntity", "ixEquipablePreDraw", function()
--     ix.claire.alreadyInit = true
-- 	DrawEquippableSetup()
-- end)