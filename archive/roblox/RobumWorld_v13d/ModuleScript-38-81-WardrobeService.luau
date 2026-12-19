--!strict
--[[
	WardrobeService — 교복·머리띠 입히기 + 가게 마네킹.

	입히는 방식: 플레이어 원래 HumanoidDescription(접속 시 1번 받아 둠)을 복사해서
	  - 교복: Shirt/Pants를 바꾸고, 겹쳐 입는 레이어드 옷(셔츠·재킷·바지 등)은 벗긴다 (안 벗기면 교복을 덮음)
	  - 머리띠: HatAccessory를 머리띠 하나로 바꾼다 (머리카락 액세서리는 그대로)
	  → Humanoid:ApplyDescription (서버 전용, 느림 → 쿨타임)
	리스폰하면 CharacterAppearanceLoaded 뒤에 다시 입힌다.

	마네킹: Dome이 만든 "MannequinSpot"(Attribute Park_Mannequin = "Wardrobe" | "Headband") 자리에
	  Players:CreateHumanoidModelFromDescription으로 R15 모형을 세운다 (하얀 마네킹 피부).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Log = require(ReplicatedStorage.Core.Shared.Log)
local Config = require(ReplicatedStorage.Game.Config)
local Looks = require(ReplicatedStorage.Game.Looks)
local Commerce = require(game:GetService("ServerScriptService").Game.Shop.Commerce)

local WardrobeService = {}

local TAG = "Wardrobe"

type Outfit = { Uniform: string, Headband: string }

local originals: { [Player]: HumanoidDescription } = {}
local lastApply: { [Player]: number } = {}

local LAYERED_CLOTHES = {
	[Enum.AccessoryType.Shirt] = true,
	[Enum.AccessoryType.TShirt] = true,
	[Enum.AccessoryType.Jacket] = true,
	[Enum.AccessoryType.Sweater] = true,
	[Enum.AccessoryType.Pants] = true,
	[Enum.AccessoryType.Shorts] = true,
	[Enum.AccessoryType.DressSkirt] = true,
}

local function original(player: Player): HumanoidDescription?
	local cached = originals[player]
	if cached then
		return cached
	end
	local ok, desc = pcall(function()
		return Players:GetHumanoidDescriptionFromUserId(math.max(player.UserId, 1))
	end)
	if ok and desc then
		originals[player] = desc
		return desc
	end
	-- 실패하면 지금 입은 모습을 원본으로
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		local applied = humanoid:GetAppliedDescription()
		originals[player] = applied
		return applied
	end
	return nil
end

-- 원본 설명 + 옷 = 새 설명
local function build(base: HumanoidDescription, outfit: Outfit): HumanoidDescription
	local desc = base:Clone()
	local uniform = Looks.GetUniform(outfit.Uniform)
	if uniform then
		desc.Shirt = uniform.Shirt
		desc.Pants = uniform.Pants
		desc.GraphicTShirt = 0
		-- v11: 어떤 아바타 몸이든 교복이 보이게 — 몸통·팔·다리를 기본 몸으로 바꾼다.
		--      (특수 메시 몸·실사형 몸(SurfaceAppearance)은 셔츠·바지 텍스처가 안 보임. 머리·얼굴·머리카락·비율은 그대로)
		desc.Torso = 0
		desc.LeftArm = 0
		desc.RightArm = 0
		desc.LeftLeg = 0
		desc.RightLeg = 0
		local keep = {}
		for _, acc in desc:GetAccessories(true) do
			-- 겹쳐 입는 옷·딱딱한 옷 액세서리 모두 벗김 (교복을 덮음)
			if not LAYERED_CLOTHES[acc.AccessoryType] then
				table.insert(keep, acc)
			end
		end
		desc:SetAccessories(keep, true)
	end
	local headband = Looks.GetHeadband(outfit.Headband)
	if headband then
		desc.HatAccessory = tostring(headband.Asset)
	end
	return desc
end

local function apply(player: Player, outfit: Outfit): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	local base = original(player)
	if not base then
		return false
	end
	local desc = build(base, outfit)
	local ok, err = pcall(function()
		humanoid:ApplyDescriptionAsync(desc)
	end)
	if not ok then
		Log.Warn(TAG, "ApplyDescription failed uid=%d: %s", player.UserId, tostring(err))
	end
	return ok
end

function WardrobeService.CanApply(player: Player): boolean
	local last = lastApply[player]
	return last == nil or os.clock() - last >= Config.Game.Wardrobe.Cooldown
end

-- 반환: 성공 여부. data.Outfit은 성공했을 때만 바뀐다
function WardrobeService.Wear(player: Player, data: { [string]: any }, kind: string, id: string): boolean
	local current: Outfit = data.Outfit
	local nextOutfit: Outfit = { Uniform = current.Uniform, Headband = current.Headband }
	if kind == "Uniform" then
		local u = Looks.GetUniform(id)
		if id ~= "" and not u then
			return false
		end
		if u and u.Premium and not Commerce.Owns(player, "PremiumUniforms") then
			return false
		end
		nextOutfit.Uniform = id
	elseif kind == "Headband" then
		if id ~= "" and not Looks.GetHeadband(id) then
			return false
		end
		nextOutfit.Headband = id
	else
		return false
	end
	lastApply[player] = os.clock()
	if apply(player, nextOutfit) then
		data.Outfit = nextOutfit
		return true
	end
	-- 실패하면 이전 옷으로 되돌림 (반쯤 입혀진 상태 방지)
	apply(player, current)
	return false
end

-- 특별 교복 무료 입어보기 (보유 효과: 한번 입어본 옷은 더 갖고 싶어진다 — docs/16).
-- 저장된 옷(data.Outfit)은 바꾸지 않고 겉모습만 TrialSeconds 동안, 교복마다 접속당 1번. 끝나면 원래 옷으로.
-- 반환: "ok" | "used"(이미 입어봄) | "fail"
local trialsUsed: { [Player]: { [string]: boolean } } = {}
local trialToken: { [Player]: number } = {}

function WardrobeService.Trial(player: Player, data: { [string]: any }, id: string): string
	local u = Looks.GetUniform(id)
	if not u or not u.Premium then
		return "fail"
	end
	local used = trialsUsed[player]
	if not used then
		used = {}
		trialsUsed[player] = used
	end
	if used[id] then
		return "used"
	end
	lastApply[player] = os.clock()
	local current: Outfit = data.Outfit
	if not apply(player, { Uniform = id, Headband = current.Headband }) then
		return "fail"
	end
	used[id] = true
	local token = (trialToken[player] or 0) + 1
	trialToken[player] = token
	local seconds = Config.Game.Shop.TrialSeconds
	player:SetAttribute("Park_Trial", id)
	player:SetAttribute("Park_TrialEnd", os.time() + seconds)
	task.delay(seconds, function()
		if trialToken[player] ~= token or not player.Parent then
			return
		end
		player:SetAttribute("Park_Trial", nil)
		player:SetAttribute("Park_TrialEnd", nil)
		-- 그사이 샀으면 그대로 입힘(저장까지), 아니면 원래 옷
		if Commerce.Owns(player, "PremiumUniforms") then
			data.Outfit = { Uniform = id, Headband = data.Outfit.Headband }
		end
		apply(player, data.Outfit)
	end)
	return "ok"
end

-- 다른 옷을 입거나 초기화하면 입어보기 끝
local function endTrial(player: Player)
	if player:GetAttribute("Park_Trial") then
		trialToken[player] = (trialToken[player] or 0) + 1
		player:SetAttribute("Park_Trial", nil)
		player:SetAttribute("Park_TrialEnd", nil)
	end
end
WardrobeService.EndTrial = endTrial

function WardrobeService.Reset(player: Player, data: { [string]: any }): boolean
	lastApply[player] = os.clock()
	data.Outfit = { Uniform = "", Headband = "" }
	return apply(player, data.Outfit)
end

-- 리스폰마다 저장된 옷 다시 입히기
function WardrobeService.Track(player: Player, getData: () -> { [string]: any }?)
	local function onAppearance(_character: Model)
		local data = getData()
		if not data then
			return
		end
		local outfit: Outfit = data.Outfit
		if outfit.Uniform ~= "" or outfit.Headband ~= "" then
			task.wait(0.2)
			apply(player, outfit)
		end
	end
	player.CharacterAppearanceLoaded:Connect(onAppearance)
	if player.Character and player:HasAppearanceLoaded() then
		task.spawn(onAppearance, player.Character)
	end
end

------------------------------------------------------------------------
-- 마네킹
------------------------------------------------------------------------

local MANNEQUIN_SKIN = Color3.fromRGB(236, 232, 226)

local function mannequinDesc(uniform: Looks.Uniform?, headband: Looks.Headband?): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.HeadColor = MANNEQUIN_SKIN
	d.TorsoColor = MANNEQUIN_SKIN
	d.LeftArmColor = MANNEQUIN_SKIN
	d.RightArmColor = MANNEQUIN_SKIN
	d.LeftLegColor = MANNEQUIN_SKIN
	d.RightLegColor = MANNEQUIN_SKIN
	d.Face = 0
	if uniform then
		d.Shirt = uniform.Shirt
		d.Pants = uniform.Pants
	end
	if headband then
		d.HatAccessory = tostring(headband.Asset)
	end
	return d
end

local function placeMannequin(spot: BasePart, uniform: Looks.Uniform?, headband: Looks.Headband?, label: string)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(mannequinDesc(uniform, headband), Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		Log.Warn(TAG, "Mannequin failed: %s", tostring(model))
		return
	end
	model.Name = "Mannequin_" .. label
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.PlatformStand = true
	end
	local animate = model:FindFirstChild("Animate")
	if animate then
		animate:Destroy()
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	-- 발이 spot 아래 바닥(spot.Y - 3)에 닿게
	local floorY = spot.Position.Y - 3
	local cf, size = model:GetBoundingBox()
	local pivot = model:GetPivot()
	local bottomOffset = (cf.Position.Y - size.Y / 2) - pivot.Position.Y
	model:PivotTo(CFrame.new(spot.Position.X, floorY - bottomOffset + 0.6, spot.Position.Z) * spot.CFrame.Rotation)
	model.Parent = spot.Parent
	-- 받침대
	local stand = Instance.new("Part")
	stand.Name = "MannequinStand"
	stand.Anchored = true
	stand.Shape = Enum.PartType.Cylinder
	stand.Size = Vector3.new(0.6, 3, 3)
	stand.CFrame = CFrame.new(spot.Position.X, floorY + 0.3, spot.Position.Z) * CFrame.Angles(0, 0, math.rad(90))
	stand.Color = Color3.fromRGB(226, 186, 96)
	stand.Material = Enum.Material.Metal
	stand.Parent = spot.Parent
end

function WardrobeService.BuildMannequins(mapRoot: Instance)
	task.spawn(function()
		local hbIndex = 0
		for _, d in mapRoot:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "MannequinSpot" then
				local kind = d:GetAttribute("Park_Mannequin")
				local index = d:GetAttribute("Park_Index")
				if type(index) == "number" then
					if kind == "Wardrobe" then
						local u = Looks.Uniforms[((index - 1) % #Looks.Uniforms) + 1]
						placeMannequin(d, u, nil, u.Id)
					elseif kind == "Headband" then
						hbIndex += 1
						local h = Looks.Headbands[((hbIndex - 1) % #Looks.Headbands) + 1]
						local u = Looks.Uniforms[((hbIndex + 4) % #Looks.Uniforms) + 1]
						placeMannequin(d, u, h, h.Id)
					end
				end
			end
		end
	end)
end

function WardrobeService.Init()
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(original, player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		originals[player] = nil
		lastApply[player] = nil
	end)
end

return WardrobeService
