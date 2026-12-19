-- ASHEN FRONTIER | 클라이언트 UI + 검 입력 | Roblox Luau
-- StarterPlayer > StarterPlayerScripts에 넣는 LocalScript
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("AshenFrontierRemotes")
local combat = remotes:WaitForChild("Combat")
local notices = remotes:WaitForChild("Notice")
local stats = player:WaitForChild("leaderstats")
local level=stats:WaitForChild("Level")
local gold=stats:WaitForChild("Gold")
local xp=stats:WaitForChild("XP")
local gui=Instance.new("ScreenGui")
gui.Name="AshenFrontierHUD"
gui.ResetOnSpawn=false
gui.IgnoreGuiInset=false
gui.DisplayOrder=10
gui.Parent=player:WaitForChild("PlayerGui")

local C={
 background=Color3.fromRGB(17,21,26), surface=Color3.fromRGB(30,35,41),
 accent=Color3.fromRGB(221,168,94), pale=Color3.fromRGB(238,228,208),
 muted=Color3.fromRGB(173,174,176), green=Color3.fromRGB(103,185,138),
 red=Color3.fromRGB(187,76,66), blue=Color3.fromRGB(111,158,207),
}
local function round(obj,r)
 local c=Instance.new("UICorner") c.CornerRadius=UDim.new(0,r or 2) c.Parent=obj
end
local function stroke(obj,colour,trans)
 local s=Instance.new("UIStroke") s.Thickness=1 s.Color=colour or C.accent s.Transparency=trans or 0.65 s.Parent=obj
end
local function frame(parent,name,position,size,trans)
 local f=Instance.new("Frame") f.Name=name f.Position=position f.Size=size f.BorderSizePixel=0
 f.BackgroundColor3=C.background f.BackgroundTransparency=trans or 0.12 f.Parent=parent
 round(f,2) stroke(f,C.accent,0.74)
 return f
end
local function label(parent,name,text,position,size,font,color,align,scale)
 local t=Instance.new("TextLabel") t.Name=name t.Text=text t.Position=position t.Size=size
 t.BackgroundTransparency=1 t.TextColor3=color or C.pale
 t.Font=font or Enum.Font.Gotham t.TextSize=scale or 16
 t.TextXAlignment=align or Enum.TextXAlignment.Left
 t.TextYAlignment=Enum.TextYAlignment.Center
 t.TextTruncate=Enum.TextTruncate.AtEnd t.Parent=parent
 return t
end
local function bar(parent,y,color)
 local back=Instance.new("Frame")
 back.Size=UDim2.new(1,-34,0,9) back.Position=UDim2.new(0,17,0,y)
 back.BackgroundColor3=Color3.fromRGB(58,58,63) back.BorderSizePixel=0 back.Parent=parent
 round(back,8)
 local fill=Instance.new("Frame")
 fill.Size=UDim2.fromScale(1,1) fill.BackgroundColor3=color fill.BorderSizePixel=0 fill.Parent=back
 round(fill,8)
 return fill
end

local statsPanel=frame(gui,"CharacterHUD",UDim2.fromOffset(18,18),UDim2.fromOffset(285,193),0.07)
label(statsPanel,"name","ASHEN FRONTIER",UDim2.fromOffset(17,8),UDim2.new(1,-34,0,29),Enum.Font.Antique,C.accent,Enum.TextXAlignment.Left,19)
local lvlLabel=label(statsPanel,"level","LV. 1   ·   유랑 검사",UDim2.fromOffset(17,41),UDim2.new(1,-34,0,22),Enum.Font.GothamBold,C.pale,nil,15)
local hpLabel=label(statsPanel,"hp","체력 100 / 100",UDim2.fromOffset(17,66),UDim2.new(1,-34,0,16),Enum.Font.Gotham,C.muted,nil,13)
local hpFill=bar(statsPanel,87,C.red)
local xpLabel=label(statsPanel,"xp","경험치 0 / 50",UDim2.fromOffset(17,103),UDim2.new(1,-34,0,16),Enum.Font.Gotham,C.muted,nil,13)
local xpFill=bar(statsPanel,123,C.blue)
local goldLabel=label(statsPanel,"gold","◆ 50 G",UDim2.fromOffset(17,139),UDim2.new(1,-34,0,18),Enum.Font.GothamBold,C.accent,nil,15)

local staminaFill=bar(statsPanel,178,C.green)
label(statsPanel,"stamina","STAMINA",UDim2.fromOffset(17,159),UDim2.fromOffset(180,16),Enum.Font.Gotham,C.muted,nil,10)
player:GetAttributeChangedSignal("Stamina"):Connect(function() staminaFill.Size=UDim2.fromScale((player:GetAttribute("Stamina") or 100)/100,1) end)

local zonePanel=frame(gui,"ZoneBanner",UDim2.new(0.5,-150,0,18),UDim2.fromOffset(300,66),0.2)
local zoneTitle=label(zonePanel,"Zone","잔불의 피난처",UDim2.fromOffset(10,8),UDim2.new(1,-20,0,28),Enum.Font.GothamBlack,C.pale,Enum.TextXAlignment.Center,19)
local zoneSubtitle=label(zonePanel,"ZoneDescription","잊힌 왕국의 국경지대",UDim2.fromOffset(10,37),UDim2.new(1,-20,0,17),Enum.Font.Gotham,C.accent,Enum.TextXAlignment.Center,13)

local questPanel=frame(gui,"QuestHUD",UDim2.new(1,-324,0,18),UDim2.fromOffset(306,130),0.12)
label(questPanel,"QuestTitle","◈  진행 중인 의뢰",UDim2.fromOffset(15,9),UDim2.new(1,-30,0,28),Enum.Font.GothamBold,C.accent,nil,16)
local questMain=label(questPanel,"QuestMain","첫 의뢰: 잔불의 기사을 찾아가자",UDim2.fromOffset(15,42),UDim2.new(1,-30,0,30),Enum.Font.GothamBold,C.pale,nil,14)
local questDetail=label(questPanel,"QuestDetail","마을 광장 · 잔불의 기사 에르웬과 대화 (E)",UDim2.fromOffset(15,78),UDim2.new(1,-30,0,36),Enum.Font.Gotham,C.muted,nil,13)
questDetail.TextWrapped=true

local controls=frame(gui,"Controls",UDim2.new(0.5,-230,1,-58),UDim2.fromOffset(460,40),0.26)
label(controls,"Info","[1] 검 장착       [클릭] 공격       [E] 대화    [Q] 회피    [Shift] 달리기",UDim2.fromOffset(12,3),UDim2.new(1,-24,1,-6),Enum.Font.Gotham,C.pale,Enum.TextXAlignment.Center,13)

local toast=frame(gui,"Notification",UDim2.new(0.5,-230,0,101),UDim2.fromOffset(460,54),0.08)
toast.Visible=false
local toastText=label(toast,"Message","",UDim2.fromOffset(14,6),UDim2.new(1,-28,1,-12),Enum.Font.GothamBold,C.pale,Enum.TextXAlignment.Center,15)
toastText.TextWrapped=true
local toastSerial=0
local function notify(text,kind)
 if kind=="dodge" then return end
 toastSerial+=1
 local serial=toastSerial
 toastText.Text=text
 toastText.TextColor3=kind=="good" and C.green or kind=="bad" and C.red or kind=="quest" and C.accent or C.pale
 toast.Visible=true
 task.delay(4,function()if toastSerial==serial then toast.Visible=false end end)
end
notices.OnClientEvent:Connect(notify)

local humanoid=nil
local healthConn=nil
local lastAttack=0
local sprinting=false
local function getHumanoid()
 local char=player.Character
 return char and char:FindFirstChildOfClass("Humanoid")
end
local function updateHP()
 if not humanoid then return end
 local max=math.max(1,humanoid.MaxHealth)
 local cur=math.max(0,humanoid.Health)
 hpLabel.Text=string.format("체력 %d / %d",math.floor(cur+0.5),math.floor(max+0.5))
 TweenService:Create(hpFill,TweenInfo.new(0.17),{Size=UDim2.fromScale(math.clamp(cur/max,0,1),1)}):Play()
end
local function characterChanged(c)
 if healthConn then healthConn:Disconnect() healthConn=nil end
 humanoid=c:WaitForChild("Humanoid",8)
 if humanoid then
  -- Movement speed is controlled by the server.
  healthConn=humanoid.HealthChanged:Connect(updateHP)
  humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(updateHP)
  updateHP()
 end
end
player.CharacterAdded:Connect(characterChanged)
if player.Character then task.spawn(characterChanged,player.Character) end

local function updateStats()
 lvlLabel.Text=string.format("LV. %d   ·   %s",level.Value,level.Value>=5 and "잿빛 기사" or "유랑 검사")
 local cap=math.max(50,level.Value*50)
 xpLabel.Text=string.format("경험치 %d / %d",xp.Value,cap)
 TweenService:Create(xpFill,TweenInfo.new(.23),{Size=UDim2.fromScale(math.clamp(xp.Value/cap,0,1),1)}):Play()
 goldLabel.Text=string.format("◆ %d G",gold.Value)
end
for _,val in ipairs({gold,level,xp}) do val:GetPropertyChangedSignal("Value"):Connect(updateStats) end
updateStats()
local function updateQuest()
 local state=player:GetAttribute("QuestState") or 0
 local kills=player:GetAttribute("QuestKills") or 0
 if state==0 then
  questMain.Text="제1장 · 꺼져가는 불씨"
  questDetail.Text="광장의 잔불의 기사 에르웬에게 대화 (E)"
 elseif state==1 then
  questMain.Text=string.format("망령 처치 · %d / 5",kills)
  questDetail.Text=kills>=5 and "완료! 에르웬에게 돌아가 보상 받기" or "동쪽 다리를 건너 망령 야영지로 이동"
 else
  questMain.Text=player:GetAttribute("BossDefeated") and "제2장 · 서약의 끝" or "제2장 · 서약을 잃은 기사"
  questDetail.Text=player:GetAttribute("BossDefeated") and "폐허에 다시 불씨가 피어올랐다. 탐험을 계속하자." or "검 강화 (100G) → 동쪽 끝 폐허의 기사 처치"
 end
end
player:GetAttributeChangedSignal("QuestState"):Connect(updateQuest)
player:GetAttributeChangedSignal("QuestKills"):Connect(updateQuest)
player:GetAttributeChangedSignal("BossDefeated"):Connect(updateQuest)
updateQuest()

local bound=setmetatable({}, {__mode="k"})
local function bindTool(obj)
 if not obj:IsA("Tool") or bound[obj] then return end
 if obj.Name~="낡은 장검" and obj.Name~="철제 장검" then return end
 bound[obj]=true
 obj.Activated:Connect(function()
  if obj.Parent~=player.Character then return end
  local now=os.clock()
  if now-lastAttack<0.52 then return end
  lastAttack=now
  if (player:GetAttribute("Stamina") or 100)<15 then return end
  combat:FireServer("Attack")
  local handle=obj:FindFirstChild("Handle")
  local trail=handle and handle:FindFirstChild("BladeTrail")
  if trail then trail.Enabled=true task.delay(.19,function()if trail.Parent then trail.Enabled=false end end) end
  -- quick client visual sword swing
  local original=obj.Grip
  obj.Grip=original*CFrame.Angles(math.rad(48),0,math.rad(-28))
  task.delay(0.16,function()if obj.Parent then obj.Grip=original end end)
 end)
end
local backpack=player:WaitForChild("Backpack")
backpack.ChildAdded:Connect(bindTool)
for _,obj in ipairs(backpack:GetChildren()) do bindTool(obj) end
local function observeCharacter(c)
 c.ChildAdded:Connect(bindTool)
 for _,obj in ipairs(c:GetChildren()) do bindTool(obj) end
end
player.CharacterAdded:Connect(observeCharacter)
if player.Character then observeCharacter(player.Character) end

UserInputService.InputBegan:Connect(function(input,gpe)
 if gpe then return end
 if input.KeyCode==Enum.KeyCode.Q then combat:FireServer("Dodge") end
 if input.KeyCode==Enum.KeyCode.LeftShift or input.KeyCode==Enum.KeyCode.RightShift then
  sprinting=true
  local h=getHumanoid()
  combat:FireServer("Sprint")
 end
end)
UserInputService.InputEnded:Connect(function(input)
 if input.KeyCode==Enum.KeyCode.LeftShift or input.KeyCode==Enum.KeyCode.RightShift then
  sprinting=false
  local h=getHumanoid()
  combat:FireServer("Walk")
 end
end)

local sinceZone=0
RunService.RenderStepped:Connect(function(dt)
 sinceZone+=dt
 if sinceZone<0.65 then return end
 sinceZone=0
 local char=player.Character
 local r=char and char:FindFirstChild("HumanoidRootPart")
 if not r then return end
 local x=r.Position.X
 if x>163 then
  zoneTitle.Text="서약의 무덤" zoneSubtitle.Text="보스 · 서약을 잃은 기사" zoneSubtitle.TextColor3=C.red
 elseif x>92 then
  zoneTitle.Text="저주받은 묘역"
  zoneSubtitle.Text="위험 지역 · LV. 1~3"
  zoneSubtitle.TextColor3=C.red
 elseif x>57 then
  zoneTitle.Text="낡은 돌다리"
  zoneSubtitle.Text="경비대의 감시가 닿지 않는 곳"
  zoneSubtitle.TextColor3=C.accent
 elseif x < -85 then
  zoneTitle.Text="옛 왕국의 성채"
  zoneSubtitle.Text="폐허가 된 국경 요새"
  zoneSubtitle.TextColor3=C.accent
 elseif x>34 then
  zoneTitle.Text="동쪽 숲길"
  zoneSubtitle.Text="망령들을 조심하라"
  zoneSubtitle.TextColor3=C.accent
 else
  zoneTitle.Text="잔불의 피난처"
  zoneSubtitle.Text="안전 지역 · 국경 최후의 전초기지"
  zoneSubtitle.TextColor3=C.green
 end
end)
print("[Ashen Frontier] UI / 공격 입력 준비 완료")

-- Responsive placement; side panels stack on small screens.
local function layoutHUD()
 local cam=workspace.CurrentCamera if not cam then return end
 local narrow=cam.ViewportSize.X<900
 local scale=math.clamp(cam.ViewportSize.X/1100,.65,1)
 for _,panel in ipairs({statsPanel,questPanel,controls,toast,zonePanel}) do
  local u=panel:FindFirstChildOfClass("UIScale") or Instance.new("UIScale") u.Scale=scale u.Parent=panel
 end
 statsPanel.Position=UDim2.fromOffset(12,12)
 questPanel.AnchorPoint=Vector2.new(1,0) questPanel.Position=UDim2.new(1,-12,0,narrow and (205*scale+18) or 12)
 zonePanel.AnchorPoint=Vector2.new(.5,0) zonePanel.Position=UDim2.new(.5,0,0,12)
 zonePanel.Visible=not narrow
 controls.AnchorPoint=Vector2.new(.5,1) controls.Position=UDim2.new(.5,0,1,-10)
 toast.AnchorPoint=Vector2.new(.5,0) toast.Position=UDim2.new(.5,0,0,narrow and 360*scale or 110)
end
layoutHUD()
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layoutHUD) end
UserInputService.WindowFocusReleased:Connect(function()combat:FireServer("Walk")end)
local CAS=game:GetService("ContextActionService")
CAS:BindAction("AshenDodge",function(_,state)
 if state==Enum.UserInputState.Begin then combat:FireServer("Dodge") end
 return Enum.ContextActionResult.Sink
end,true,Enum.KeyCode.ButtonB)
CAS:SetTitle("AshenDodge","회피") CAS:SetPosition("AshenDodge",UDim2.new(1,-170,1,-150))
-- Boss health appears only near the arena.
local bossPanel=frame(gui,"Boss",UDim2.new(.5,-200,1,-135),UDim2.fromOffset(400,58),.18)
label(bossPanel,"Name","서약을 잃은 기사",UDim2.fromOffset(17,3),UDim2.new(1,-34,0,28),Enum.Font.GothamBold,C.pale,Enum.TextXAlignment.Center,17)
local bossFill=bar(bossPanel,39,C.red)
task.spawn(function()
 while gui.Parent do
  task.wait(.15)
  local w=workspace:FindFirstChild("AshenFrontierWorld")
  local boss=w and w:FindFirstChild("서약을 잃은 기사")
  local r=player.Character and player.Character:FindFirstChild("HumanoidRootPart")
  bossPanel.Visible=boss~=nil and r~=nil and (boss.PrimaryPart.Position-r.Position).Magnitude<45
  if boss then bossFill.Size=UDim2.fromScale((boss:GetAttribute("HP") or 0)/math.max(1,boss:GetAttribute("MaxHP") or 1),1) end
 end
end)
