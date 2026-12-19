--!strict
--[[
	ReportUi — 오류 신고 창 (v11, 2026-12-05). 오른쪽 🐞 버튼.
	종류(버그·갇힘·기타) 고르고 내용 쓰고 보내기 → Net.Request "Report" → 서버가 DataStore에 저장.
	최근 클라이언트 오류(LogService) 몇 줄과 기기 종류를 자동으로 함께 보낸다 (내용에는 개인정보를 쓰지 말라고 안내).
]]

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Text = require(ReplicatedStorage.Core.Shared.Text)
local Store = require(script.Parent.Store)
local Ui = require(script.Parent.Ui)

local ReportUi = {}

local gui: ScreenGui? = nil
local recentErrors: { string } = {}
local kind = "Bug"

local function device(): string
	if UserInputService.VREnabled then
		return "VR"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		return "Console"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Mobile"
	end
	return "PC"
end

function ReportUi.IsOpen(): boolean
	return gui ~= nil and (gui :: ScreenGui).Enabled
end

function ReportUi.Close()
	if gui then
		(gui :: ScreenGui).Enabled = false
	end
end

function ReportUi.Toggle()
	if gui then
		(gui :: ScreenGui).Enabled = not (gui :: ScreenGui).Enabled
	end
end

function ReportUi.Start()
	LogService.MessageOut:Connect(function(message: string, messageType: Enum.MessageType)
		if messageType == Enum.MessageType.MessageError then
			table.insert(recentErrors, string.sub(message, 1, 200))
			if #recentErrors > 8 then
				table.remove(recentErrors, 1)
			end
		end
	end)

	local screen = Ui.ScreenGui("ParkReport", 22)
	screen.Enabled = false
	gui = screen
	local _, body = Ui.Window(screen, Text.Format("Report_Title"), UDim2.fromOffset(560, 430), function()
		screen.Enabled = false
	end)
	Ui.Text(body, Text.Format("Report_Help"), UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 0), {
		Color = Ui.Colors.InkDim,
		Align = Enum.TextXAlignment.Left,
	})

	-- 종류 고르기
	local kinds = { "Bug", "Stuck", "Other" }
	local chips: { [string]: TextButton } = {}
	local function paint()
		for k, b in chips do
			b.BackgroundColor3 = if k == kind then Ui.Colors.Pink else Ui.Colors.Panel2
			local label = b:FindFirstChildOfClass("TextLabel")
			if label then
				label.TextColor3 = if k == kind then Ui.Colors.White else Ui.Colors.Ink
			end
		end
	end
	for i, k in kinds do
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(150, 36)
		b.Position = UDim2.fromOffset((i - 1) * 162, 48)
		b.Text = ""
		b.AutoButtonColor = false
		b.Parent = body
		Ui.Corner(b, 0.5, 0)
		Ui.Stroke(b, Ui.Colors.PinkLight, 2)
		Ui.Text(b, Text.Format("Report_Kind_" .. k), UDim2.fromScale(0.86, 0.6), UDim2.fromScale(0.07, 0.2), {
			Font = Ui.FontBold,
		})
		b.MouseButton1Click:Connect(function()
			kind = k
			paint()
		end)
		chips[k] = b
	end
	paint()

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 170)
	box.Position = UDim2.fromOffset(0, 96)
	box.BackgroundColor3 = Ui.Colors.Panel2
	box.PlaceholderText = Text.Format("Report_Placeholder")
	box.PlaceholderColor3 = Ui.Colors.InkDim
	box.Text = ""
	box.MultiLine = true
	box.TextWrapped = true
	box.ClearTextOnFocus = false
	box.Font = Ui.Font
	box.TextSize = 18
	box.TextColor3 = Ui.Colors.Ink
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	box.Parent = body
	Ui.Corner(box, 0, 12)
	Ui.Stroke(box, Ui.Colors.LavenderLight, 2)
	Ui.Padding(box, 10)
	local counter = Ui.Text(body, "0 / 500", UDim2.fromOffset(120, 20), UDim2.new(1, -120, 0, 270), {
		Color = Ui.Colors.InkDim,
		Align = Enum.TextXAlignment.Right,
	})
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local len = utf8.len(box.Text) or #box.Text
		if len > 500 then
			local cut = utf8.offset(box.Text, 501)
			if cut then
				box.Text = string.sub(box.Text, 1, cut - 1)
			end
			len = 500
		end
		counter.Text = string.format("%d / 500", len)
	end)

	Ui.Button(
		body,
		Text.Format("Report_Send"),
		UDim2.fromOffset(200, 48),
		UDim2.new(0.5, -100, 1, -50),
		Ui.Colors.Pink,
		Ui.Colors.Lavender,
		function()
			Store.Send("Report", kind, box.Text, { Device = device(), Errors = recentErrors })
			box.Text = ""
			screen.Enabled = false
		end
	)
end

return ReportUi
