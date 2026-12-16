if not CLIENT then return end

local PHONE = ix.phones

surface.CreateFont("ixPhoneEditor", { font = "Tahoma", size = 13, weight = 500, antialias = true })
surface.CreateFont("ixPhoneEditorBold", { font = "Tahoma", size = 13, weight = 700, antialias = true })
surface.CreateFont("ixPhoneEditorTitle", { font = "Tahoma", size = 15, weight = 700, antialias = true })

local PANEL = {}

local PAD = 8
local CTRL_H = 26
local GAP = 6

local function Theme()
	return PHONE.Themes.colour
end

local function SendPages(pages)
	net.Start("ixPhonePagesSave")
		net.WriteTable(pages)
	net.SendToServer()
end

local function SendAdmin(action, fill)
	net.Start("ixPhoneAdmin")
		net.WriteString(action)

		if fill then fill() end

	net.SendToServer()
end

local function CleanID(text)
	return tostring(text or ""):Trim():lower():gsub("[^%w%-]", "_"):gsub("^_+", ""):gsub("_+$", "")
end

local function StyleButton(button)
	local theme = Theme()

	button:SetFont("ixPhoneEditorBold")
	button.Paint = function(btn, w, h)
		surface.SetDrawColor(theme.hi)
		surface.DrawRect(0, 0, w, h)
		btn:SetTextColor(theme.hiInk)
	end

	return button
end

local function StyleEntry(entry)
	local theme = Theme()

	entry:SetFont("ixPhoneEditor")
	entry.Paint = function(ent)
		surface.SetDrawColor(theme.hiInk)
		surface.DrawRect(0, 0, ent:GetWide(), ent:GetTall())
		surface.SetDrawColor(theme.dim)
		surface.DrawOutlinedRect(0, 0, ent:GetWide(), ent:GetTall())
		ent:DrawTextEntryText(theme.ink, theme.hi, theme.ink)
	end

	return entry
end

local function StyleLabel(label, bright)
	local theme = Theme()

	label:SetFont(bright and "ixPhoneEditorBold" or "ixPhoneEditor")
	label:SetTextColor(theme.ink)
	return label
end

local function StyleListPanel(list)
	local theme = Theme()

	list.Paint = function(pnl, w, h)
		surface.SetDrawColor(theme.hiInk)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(theme.dim)
		surface.DrawOutlinedRect(0, 0, w, h)
	end

	return list
end

function PANEL:Init()
	local theme = Theme()

	self:SetTitle("")
	self:SetSize(760, 560)
	self:Center()
	self:MakePopup()
	self:ShowCloseButton(false)
	self:SetDraggable(true)
	self:DockPadding(0, 0, 0, 0)

	self.working = table.Copy(PHONE.Pages or {})
	self.selectedPage = "home"
	self.selectedLine = 1
	self.pageList = {}
	self:RebuildPageList()

	self.Paint = function(pnl, w, h)
		surface.SetDrawColor(theme.bg)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(theme.dim)
		surface.DrawOutlinedRect(0, 0, w, h)
	end

	local topBar = self:Add("Panel")
	topBar:Dock(TOP)
	topBar:SetTall(40)
	topBar:DockMargin(0, 0, 0, GAP)
	topBar:DockPadding(10, 0, 10, 0)
	topBar.Paint = function(_, w, h)
		surface.SetDrawColor(theme.hi)
		surface.DrawRect(0, 0, w, h)
		draw.SimpleText("Phone Editor", "ixPhoneEditorTitle", 10, h * 0.5, theme.hiInk, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		surface.SetDrawColor(theme.dim)
		surface.DrawRect(0, h - 1, w, 1)
	end

	local closeBtn = StyleButton(topBar:Add("DButton"))
	closeBtn:Dock(RIGHT)
	closeBtn:SetText("Close")
	closeBtn:SetWide(80)
	closeBtn:DockMargin(0, 7, 0, 7)
	closeBtn.DoClick = function()
		self:Remove()
	end

	self.sheet = self:Add("DPropertySheet")
	self.sheet:Dock(FILL)
	self.sheet:DockMargin(PAD, 0, PAD, PAD)
	self.sheet:SetPadding(8)
	self.sheet:SetFadeTime(0)

	self:BuildPagesTab()
	self:BuildTextsTab()
	self:BuildNetTab()
	self:StyleSheet()
end

function PANEL:PerformLayout(w, h)
	self.BaseClass.PerformLayout(self, w, h)

	if self.zLaidOut then return end
	if not IsValid(self.pageListPanel) or self.pageListPanel:GetWide() < 50 then return end

	self.zLaidOut = true

	timer.Simple(0, function()
		if IsValid(self) then
			self:RefreshPagesTab()
		end
	end)
end

function PANEL:StyleSheet()
	local theme = Theme()

	self.sheet.Paint = function(pnl, w, h)
		local contentY = 24
		local activeTab = self.sheet:GetActiveTab()

		if IsValid(activeTab) and IsValid(activeTab:GetPanel()) then
			local _, py = activeTab:GetPanel():GetPos()
			contentY = py
		end

		surface.SetDrawColor(theme.bg)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(theme.dim)
		surface.DrawRect(0, contentY, w, 1)
		surface.DrawRect(0, contentY, 1, h - contentY)
		surface.DrawRect(w - 1, contentY, 1, h - contentY)
		surface.DrawRect(0, h - 1, w, 1)
	end

	if IsValid(self.sheet.tabScroller) then
		self.sheet.tabScroller.Paint = function() end
	end

	for _, item in ipairs(self.sheet:GetItems()) do
		local tab = item.Tab
		if not IsValid(tab) then continue end

		tab:SetFont("ixPhoneEditorBold")
		tab.Paint = function(btn, bw, bh)
			local active = btn:IsActive()

			if active then
				surface.SetDrawColor(theme.hi)
				surface.DrawRect(0, 0, bw, bh)
				surface.SetDrawColor(theme.dim)
				surface.DrawRect(0, 0, 1, bh)
				surface.DrawRect(bw - 1, 0, 1, bh)
				surface.DrawRect(0, 0, bw, 1)
				btn:SetTextColor(theme.hiInk)
			else
				surface.SetDrawColor(theme.hiInk)
				surface.DrawRect(0, 0, bw, bh)
				surface.SetDrawColor(theme.dim)
				surface.DrawOutlinedRect(0, 0, bw, bh)
				btn:SetTextColor(theme.ink)
			end
		end
	end
end

function PANEL:RebuildPageList()
	self.pageList = {}

	for id in pairs(self.working) do
		self.pageList[#self.pageList + 1] = id
	end

	table.sort(self.pageList, function(a, b)
		if a == "home" then return true end
		if b == "home" then return false end
		return a < b
	end)

	if not self.working[self.selectedPage] then
		self.selectedPage = self.pageList[1] or "home"
	end
end

function PANEL:ActivePage()
	return self.working[self.selectedPage]
end

function PANEL:BuildPagesTab()
	local page = vgui.Create("Panel")

	local leftCol = page:Add("Panel")
	leftCol:Dock(LEFT)
	leftCol:SetWide(240)
	leftCol:DockMargin(0, 0, PAD, 0)

	local listTitle = StyleLabel(leftCol:Add("DLabel"), true)
	listTitle:Dock(TOP)
	listTitle:SetText("Pages")
	listTitle:DockMargin(0, 0, 0, 4)

	self.pageListPanel = StyleListPanel(leftCol:Add("Panel"))
	self.pageListPanel:Dock(FILL)

	local pageBtnBar = leftCol:Add("Panel")
	pageBtnBar:Dock(BOTTOM)
	pageBtnBar:SetTall(CTRL_H)
	pageBtnBar:DockMargin(0, GAP, 0, 0)

	self.deletePageButton = StyleButton(pageBtnBar:Add("DButton"))
	self.deletePageButton:Dock(LEFT)
	self.deletePageButton:SetText("Delete")
	self.deletePageButton:SetWide(70)
	self.deletePageButton:DockMargin(GAP, 0, 0, 0)
	self.deletePageButton.DoClick = function()
		local id = self.selectedPage

		if id == "home" or not id or not self.working[id] then return end

		Derma_Query("Delete page '" .. id .. "'?", "Phone Editor", "Delete", function()
			self.working[id] = nil
			self.selectedPage = "home"
			self.selectedLine = 1
			self:RebuildPageList()
			self:RefreshPagesTab()
		end, "Cancel")
	end

	local resetBtn = StyleButton(pageBtnBar:Add("DButton"))
	resetBtn:Dock(RIGHT)
	resetBtn:SetText("Reset")
	resetBtn:SetWide(70)
	resetBtn.DoClick = function()
		Derma_Query("Replace all pages with the defaults?", "Phone Editor", "Reset", function()
			self.working = table.Copy(PHONE.DefaultPages)
			self.selectedPage = "home"
			self.selectedLine = 1
			self:RebuildPageList()
			self:RefreshPagesTab()
		end, "Cancel")
	end

	local rightCol = page:Add("Panel")
	rightCol:Dock(FILL)

	local bodyTitle = StyleLabel(rightCol:Add("DLabel"), true)
	bodyTitle:Dock(TOP)
	bodyTitle:SetText("Body")
	bodyTitle:DockMargin(0, 0, 0, 4)

	self.bodyListPanel = StyleListPanel(rightCol:Add("Panel"))
	self.bodyListPanel:Dock(FILL)

	local editRow = rightCol:Add("Panel")
	editRow:Dock(BOTTOM)
	editRow:SetTall(CTRL_H + 18)
	editRow:DockMargin(0, GAP, 0, 0)

	local textLbl = StyleLabel(editRow:Add("DLabel"))
	textLbl:Dock(LEFT)
	textLbl:SetText("Text")
	textLbl:SizeToContents()
	textLbl:DockMargin(0, 0, GAP, 0)

	self.lineTextEntry = StyleEntry(editRow:Add("DTextEntry"))
	self.lineTextEntry:Dock(LEFT)
	self.lineTextEntry:SetWide(240)
	self.lineTextEntry:SetTall(CTRL_H)

	local linkLbl = StyleLabel(editRow:Add("DLabel"))
	linkLbl:Dock(LEFT)
	linkLbl:SetText("Link")
	linkLbl:SizeToContents()
	linkLbl:DockMargin(GAP, 0, GAP, 0)

	self.lineLinkEntry = StyleEntry(editRow:Add("DTextEntry"))
	self.lineLinkEntry:Dock(LEFT)
	self.lineLinkEntry:SetWide(110)
	self.lineLinkEntry:SetTall(CTRL_H)

	local addBtn = StyleButton(editRow:Add("DButton"))
	addBtn:Dock(LEFT)
	addBtn:SetText("Add")
	addBtn:SetWide(60)
	addBtn:DockMargin(GAP, 0, 0, 0)
	addBtn.DoClick = function()
		local pg = self:ActivePage()
		if not pg then return end

		local text = self.lineTextEntry:GetText():Trim()
		local link = CleanID(self.lineLinkEntry:GetText())
		if text == "" then return end

		table.insert(pg.body, math.Clamp(self.selectedLine, 1, #pg.body + 1), link ~= "" and { link = link, text = text } or text)
		self.selectedLine = math.Clamp(self.selectedLine, 1, #pg.body)
		self:RefreshPagesTab()
	end

	local removeBtn = StyleButton(editRow:Add("DButton"))
	removeBtn:Dock(LEFT)
	removeBtn:SetText("Remove")
	removeBtn:SetWide(80)
	removeBtn:DockMargin(GAP, 0, 0, 0)
	removeBtn.DoClick = function()
		self:DeleteLine(self.selectedLine)
	end

	self.lineTextEntry.OnFocusChanged = function(ent, gained)
		if not gained then self:CommitLine() end
	end

	self.lineLinkEntry.OnFocusChanged = function(ent, gained)
		if not gained then self:CommitLine() end
	end

	self.lineTextEntry.OnEnter = function()
		self:CommitLine()
	end

	self.lineLinkEntry.OnEnter = function()
		self:CommitLine()
	end

	self:FinishPagesTab(rightCol)
	self:RefreshPagesTab()
	self.sheet:AddSheet("Pages", page)
end


function PANEL:FinishPagesTab(rightCol)
	local metaRow = rightCol:Add("Panel")
	metaRow:Dock(BOTTOM)
	metaRow:SetTall(CTRL_H)
	metaRow:DockMargin(0, GAP, 0, 0)

	local idLbl = StyleLabel(metaRow:Add("DLabel"))
	idLbl:Dock(LEFT)
	idLbl:SetText("Page ID")
	idLbl:SizeToContents()
	idLbl:DockMargin(0, 0, GAP, 0)

	self.pageIDEntry = StyleEntry(metaRow:Add("DTextEntry"))
	self.pageIDEntry:Dock(LEFT)
	self.pageIDEntry:SetWide(150)
	self.pageIDEntry:SetTall(CTRL_H)
	self.pageIDEntry:SetText(self.selectedPage or "")

	local titleLbl = StyleLabel(metaRow:Add("DLabel"))
	titleLbl:Dock(LEFT)
	titleLbl:SetText("Title")
	titleLbl:SizeToContents()
	titleLbl:DockMargin(GAP, 0, GAP, 0)

	self.pageTitleEntry = StyleEntry(metaRow:Add("DTextEntry"))
	self.pageTitleEntry:Dock(LEFT)
	self.pageTitleEntry:SetWide(200)
	self.pageTitleEntry:SetTall(CTRL_H)

	local saveBtn = StyleButton(metaRow:Add("DButton"))
	saveBtn:Dock(RIGHT)
	saveBtn:SetText("Save Pages")
	saveBtn:SetWide(120)
	saveBtn.DoClick = function()
		self:ApplyPageMeta()
		SendPages(table.Copy(self.working))
	end

	self.pageIDEntry.OnFocusChanged = function(ent, gained)
		if not gained then self:ApplyPageMeta() end
	end

	self.pageIDEntry.OnEnter = function()
		self:ApplyPageMeta()
	end

	self.pageTitleEntry.OnFocusChanged = function(ent, gained)
		if gained then return end

		local pg = self:ActivePage()
		if not pg then return end

		local title = self.pageTitleEntry:GetText():Trim()
		if title ~= "" then pg.title = title end
	end

	self.pageTitleEntry.OnEnter = function()
		local pg = self:ActivePage()
		if not pg then return end

		local title = self.pageTitleEntry:GetText():Trim()
		if title ~= "" then pg.title = title end
	end
end

function PANEL:ApplyPageMeta()
	local page = self:ActivePage()
	local newID = CleanID(self.pageIDEntry:GetText())

	if page and newID ~= "" and newID ~= self.selectedPage then
		if newID == "board" or self.working[newID] then return end

		self.working[newID] = page
		self.working[self.selectedPage] = nil

		for _, other in pairs(self.working) do
			for _, line in ipairs(other.body or {}) do
				if istable(line) and line.link == self.selectedPage then
					line.link = newID
				end
			end
		end

		self.selectedPage = newID
		self:RebuildPageList()
		self:RefreshPagesTab()
	end

	page = self:ActivePage()
	if not page then return end

	local title = self.pageTitleEntry:GetText():Trim()
	if title ~= "" then page.title = title end
end

function PANEL:CommitLine()
	local page = self:ActivePage()
	if not page then return end

	local text = self.lineTextEntry:GetText():Trim()
	local link = CleanID(self.lineLinkEntry:GetText())
	if text == "" then return end

	page.body[self.selectedLine] = link ~= "" and { link = link, text = text } or text

	local rowButton = self.bodyRows and self.bodyRows[self.selectedLine]

	if IsValid(rowButton) then
		local line = page.body[self.selectedLine]
		rowButton.lineText = istable(line) and ("> " .. line.text .. " -> " .. line.link) or tostring(line)
	end
end

function PANEL:DeleteLine(index)
	local page = self:ActivePage()
	if not page then return end
	if not page.body[index] then return end

	table.remove(page.body, index)
	self.selectedLine = math.Clamp(index, 1, math.max(#page.body, 1))
	self:LoadLine(self.selectedLine)
	self:RefreshPagesTab()
end

function PANEL:MoveLine(index, dir)
	local page = self:ActivePage()
	if not page then return end

	local target = index + dir
	if target < 1 or target > #page.body then return end

	page.body[index], page.body[target] = page.body[target], page.body[index]
	self.selectedLine = target
	self:LoadLine(target)
	self:RefreshPagesTab()
end

function PANEL:LoadLine(index)
	local page = self:ActivePage()
	if not page then return end

	local line = page.body[index]

	if istable(line) then
		self.lineTextEntry:SetText(line.text or "")
		self.lineLinkEntry:SetText(line.link or "")
	else
		self.lineTextEntry:SetText(tostring(line or ""))
		self.lineLinkEntry:SetText("")
	end
end

function PANEL:NewPage()
	local n = 1
	local id = "page" .. n

	while self.working[id] do
		n = n + 1
		id = "page" .. n
	end

	self.working[id] = { title = id, body = { { link = "home", text = "Back" } } }
	self.selectedPage = id
	self.selectedLine = 1
	self:RebuildPageList()
	self:RefreshPagesTab()

	if IsValid(self.pageIDEntry) then
		self.pageIDEntry:RequestFocus()
		self.pageIDEntry:SelectAll()
	end
end

function PANEL:RefreshBodyList()
	local theme = Theme()

	if not IsValid(self.bodyListPanel) then return end

	for _, child in ipairs(self.bodyListPanel:GetChildren()) do child:Remove() end

	local page = self:ActivePage()
	if not page then return end

	local listW = self.bodyListPanel:GetWide()
	if listW < 50 then return end

	self.bodyRows = {}
	local rowH = 24

	local newLineButton = vgui.Create("DButton", self.bodyListPanel)
	newLineButton:SetText("+  New line")
	newLineButton:SetFont("ixPhoneEditorBold")
	newLineButton:SetSize(listW - 12, rowH)
	newLineButton:SetPos(6, 6)
	newLineButton.Paint = function(btn, bw, bh)
		surface.SetDrawColor(theme.hi)
		surface.DrawRect(0, 0, bw, bh)
		btn:SetTextColor(theme.hiInk)
		btn:SetContentAlignment(4)
	end
	newLineButton.DoClick = function()
		local pg = self:ActivePage()
		if not pg then return end

		table.insert(pg.body, 1, "")
		self.selectedLine = 1
		self:RefreshPagesTab()
		self.lineTextEntry:RequestFocus()
		self.lineTextEntry:SelectAll()
	end

	for i, line in ipairs(page.body) do
		local selected = i == self.selectedLine
		local y = 6 + rowH + 4 + (i - 1) * (rowH + 4)
		local labelText = istable(line) and ("> " .. line.text .. " -> " .. line.link) or tostring(line)

		local row = vgui.Create("DButton", self.bodyListPanel)
		row:SetText("")
		row.lineText = labelText
		row:SetSize(listW - 12, rowH)
		row:SetPos(6, y)
		row.Paint = function(btn, bw, bh)
			surface.SetDrawColor(selected and theme.hi or theme.hiInk)
			surface.DrawRect(0, 0, bw, bh)
			draw.SimpleText(btn.lineText or "", "ixPhoneEditor", 8, 5, selected and theme.hiInk or theme.ink, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		end
		self.bodyRows[i] = row
		row.DoClick = function()
			self.selectedLine = i
			self:LoadLine(i)
			self:RefreshPagesTab()
		end

		local deleteButton = vgui.Create("DButton", self.bodyListPanel)
		deleteButton:SetText("x")
		deleteButton:SetFont("ixPhoneEditorBold")
		deleteButton:SetSize(24, rowH - 4)
		deleteButton:SetPos(listW - 90, y + 2)
		deleteButton.Paint = function(btn, bw, bh)
			surface.SetDrawColor(selected and theme.hiInk or theme.hi)
			surface.DrawRect(0, 0, bw, bh)
			btn:SetTextColor(selected and theme.hi or theme.hiInk)
		end
		deleteButton.DoClick = function()
			self:DeleteLine(i)
		end

		local upButton = vgui.Create("DButton", self.bodyListPanel)
		upButton:SetText("^")
		upButton:SetFont("ixPhoneEditorBold")
		upButton:SetSize(24, rowH - 4)
		upButton:SetPos(listW - 62, y + 2)
		upButton.Paint = function(btn, bw, bh)
			surface.SetDrawColor(selected and theme.hiInk or theme.hi)
			surface.DrawRect(0, 0, bw, bh)
			btn:SetTextColor(selected and theme.hi or theme.hiInk)
		end
		upButton.DoClick = function()
			self:MoveLine(i, -1)
		end

		local downButton = vgui.Create("DButton", self.bodyListPanel)
		downButton:SetText("v")
		downButton:SetFont("ixPhoneEditorBold")
		downButton:SetSize(24, rowH - 4)
		downButton:SetPos(listW - 34, y + 2)
		downButton.Paint = function(btn, bw, bh)
			surface.SetDrawColor(selected and theme.hiInk or theme.hi)
			surface.DrawRect(0, 0, bw, bh)
			btn:SetTextColor(selected and theme.hi or theme.hiInk)
		end
		downButton.DoClick = function()
			self:MoveLine(i, 1)
		end
	end
end

function PANEL:RefreshPagesTab()
	local theme = Theme()

	if not IsValid(self.pageListPanel) then return end

	for _, child in ipairs(self.pageListPanel:GetChildren()) do child:Remove() end

	local listW = self.pageListPanel:GetWide()
	if listW < 50 then return end

	local rowH = 24

	local newPageButton = vgui.Create("DButton", self.pageListPanel)
	newPageButton:SetText("+  New page")
	newPageButton:SetFont("ixPhoneEditorBold")
	newPageButton:SetSize(listW - 12, rowH)
	newPageButton:SetPos(6, 6)
	newPageButton.Paint = function(btn, bw, bh)
		surface.SetDrawColor(theme.hi)
		surface.DrawRect(0, 0, bw, bh)
		btn:SetTextColor(theme.hiInk)
		btn:SetContentAlignment(4)
	end
	newPageButton.DoClick = function()
		self:NewPage()
	end

	for i, id in ipairs(self.pageList) do
		local selected = id == self.selectedPage
		local button = vgui.Create("DButton", self.pageListPanel)
		button:SetText(id)
		button:SetFont("ixPhoneEditor")
		button:SetSize(listW - 12, rowH)
		button:SetPos(6, 6 + rowH + 4 + (i - 1) * (rowH + 4))
		button.Paint = function(btn, bw, bh)
			surface.SetDrawColor(selected and theme.hi or theme.hiInk)
			surface.DrawRect(0, 0, bw, bh)
			btn:SetTextColor(selected and theme.hiInk or theme.ink)
			btn:SetContentAlignment(4)
		end
		button.DoClick = function()
			self:ApplyPageMeta()
			self.selectedPage = id
			self.selectedLine = 1
			self:LoadLine(1)
			self:RefreshPagesTab()
		end
	end

	if IsValid(self.pageIDEntry) then self.pageIDEntry:SetText(self.selectedPage or "") end
	if IsValid(self.pageTitleEntry) then self.pageTitleEntry:SetText(self:ActivePage() and self:ActivePage().title or "") end
	if IsValid(self.deletePageButton) then self.deletePageButton:SetEnabled(self.selectedPage ~= "home") end

	self:LoadLine(self.selectedLine)
	self:RefreshBodyList()
end



function PANEL:BuildTextsTab()
	local page = vgui.Create("Panel")

	local lbl1 = StyleLabel(page:Add("DLabel"), true)
	lbl1:Dock(TOP)
	lbl1:SetText("New SIM")
	lbl1:DockMargin(0, 0, 0, 4)

	self.welcomeSimEntry = StyleEntry(page:Add("DTextEntry"))
	self.welcomeSimEntry:Dock(TOP)
	self.welcomeSimEntry:SetTall(CTRL_H)
	self.welcomeSimEntry:SetText(ix.config.Get("phoneWelcomeSim", ""))
	self.welcomeSimEntry:DockMargin(0, 0, 0, GAP)

	local lbl2 = StyleLabel(page:Add("DLabel"), true)
	lbl2:Dock(TOP)
	lbl2:SetText("Number changed")
	lbl2:DockMargin(0, 6, 0, 4)

	self.welcomeNumberEntry = StyleEntry(page:Add("DTextEntry"))
	self.welcomeNumberEntry:Dock(TOP)
	self.welcomeNumberEntry:SetTall(CTRL_H)
	self.welcomeNumberEntry:SetText(ix.config.Get("phoneWelcomeNumber", ""))

	local btnRow = page:Add("Panel")
	btnRow:Dock(TOP)
	btnRow:SetTall(CTRL_H)
	btnRow:DockMargin(0, GAP, 0, 0)

	local function SaveWelcome(entry, key)
		SendAdmin("set_text", function()
			net.WriteString(key)
			net.WriteString(entry:GetText())
		end)
	end

	self.welcomeSimEntry.OnFocusChanged = function(ent, gained)
		if not gained then SaveWelcome(ent, "phoneWelcomeSim") end
	end

	self.welcomeSimEntry.OnEnter = function(ent)
		SaveWelcome(ent, "phoneWelcomeSim")
	end

	self.welcomeNumberEntry.OnFocusChanged = function(ent, gained)
		if not gained then SaveWelcome(ent, "phoneWelcomeNumber") end
	end

	self.welcomeNumberEntry.OnEnter = function(ent)
		SaveWelcome(ent, "phoneWelcomeNumber")
	end

	local clearBtn = StyleButton(btnRow:Add("DButton"))
	clearBtn:Dock(LEFT)
	clearBtn:SetText("Clear Messages")
	clearBtn:SetWide(160)
	clearBtn:DockMargin(GAP, 0, 0, 0)
	clearBtn.DoClick = function()
		Derma_Query("Delete every phone message?", "Phone Editor", "Delete", function()
			SendAdmin("clear_messages")
		end, "Cancel")
	end

	self.sheet:AddSheet("Messages", page)
end

function PANEL:BuildNetTab()
	local theme = Theme()
	local page = vgui.Create("Panel")

	local lbl1 = StyleLabel(page:Add("DLabel"), true)
	lbl1:Dock(TOP)
	lbl1:SetText("Net name")
	lbl1:DockMargin(0, 0, 0, 4)

	local nameRow = page:Add("Panel")
	nameRow:Dock(TOP)
	nameRow:SetTall(CTRL_H)
	nameRow:DockMargin(0, 0, 0, GAP)

	self.netNameEntry = StyleEntry(nameRow:Add("DTextEntry"))
	self.netNameEntry:Dock(FILL)
	self.netNameEntry:SetTall(CTRL_H)
	self.netNameEntry:SetText(PHONE.NetName())

	local checkRow = page:Add("Panel")
	checkRow:Dock(TOP)
	checkRow:SetTall(CTRL_H)
	checkRow:DockMargin(0, 0, 0, GAP)

	self.netEnabledBox = checkRow:Add("DCheckBox")
	self.netEnabledBox:Dock(LEFT)
	self.netEnabledBox:SetSize(18, 18)
	self.netEnabledBox:DockMargin(0, 4, 0, 4)
	self.netEnabledBox:SetChecked(PHONE.NetEnabled())
	self.netEnabledBox.Paint = function(btn, bw, bh)
		surface.SetDrawColor(theme.hiInk)
		surface.DrawRect(0, 0, bw, bh)
		surface.SetDrawColor(theme.dim)
		surface.DrawOutlinedRect(0, 0, bw, bh)

		if btn:GetChecked() then
			surface.SetDrawColor(theme.hi)
			surface.DrawRect(3, 3, bw - 6, bh - 6)
		end
	end

	local checkLbl = StyleLabel(checkRow:Add("DLabel"))
	checkLbl:Dock(LEFT)
	checkLbl:SetText("Enabled")
	checkLbl:SizeToContents()
	checkLbl:DockMargin(GAP, 4, 0, 0)

	local function SaveNetName()
		local text = self.netNameEntry:GetText():Trim()
		if text == "" then return end

		SendAdmin("set_text", function()
			net.WriteString("phoneNetName")
			net.WriteString(text)
		end)
	end

	self.netNameEntry.OnFocusChanged = function(ent, gained)
		if not gained then SaveNetName() end
	end

	self.netNameEntry.OnEnter = function()
		SaveNetName()
	end

	self.netEnabledBox.OnChange = function(btn)
		SendAdmin("set", function()
			net.WriteString("phoneNetEnabled")
			net.WriteFloat(btn:GetChecked() and 1 or 0)
		end)
	end

	local boardLbl = StyleLabel(page:Add("DLabel"), true)
	boardLbl:Dock(TOP)
	boardLbl:SetText("Board")
	boardLbl:DockMargin(0, 16, 0, 4)

	local clearBoardBtn = StyleButton(page:Add("DButton"))
	clearBoardBtn:Dock(TOP)
	clearBoardBtn:SetTall(CTRL_H)
	clearBoardBtn:SetWide(140)
	clearBoardBtn:SetText("Clear Board")
	clearBoardBtn.DoClick = function()
		Derma_Query("Remove every notice?", "Phone Editor", "Clear", function()
			SendAdmin("clear_board")
		end, "Cancel")
	end

	self.sheet:AddSheet("Net", page)
end

vgui.Register("ixPhoneEditor", PANEL, "DFrame")

function PHONE.OpenEditor()
	local client = LocalPlayer()

	if not IsValid(client) or not client:IsSuperAdmin() then return end
	if IsValid(ix.gui.phoneEditor) then ix.gui.phoneEditor:Remove() end

	ix.gui.phoneEditor = vgui.Create("ixPhoneEditor")
end

net.Receive("ixPhoneEditorOpen", function()
	PHONE.OpenEditor()
end)

