--!strict
--[[
	Remotes — RemoteEvent 이름 목록 + 생성/조회.

	서버: Remotes.Event(name) 을 부르면 ReplicatedStorage/Remotes 폴더에 RemoteEvent를 만든다.
	클라이언트: 같은 함수를 부르면 서버가 만든 RemoteEvent가 생길 때까지 기다린다 (최대 15초).

	게임 전용 리모트는 이름 앞에 게임 접두사를 붙인다. 예: "Kitchen_PickUp"
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = {}

local FOLDER_NAME = "Remotes"
local CLIENT_WAIT_SECONDS = 15

Remotes.Names = {
	State = "Core_State", -- 서버 → 클라: 내 상태 전체 (코인, 인벤토리 등)
	RequestState = "Core_RequestState", -- 클라 → 서버: 상태 다시 보내줘
	Notify = "Core_Notify", -- 서버 → 클라: 알림 (Strings 키, 인자)
	ShopBuy = "Core_ShopBuy", -- 클라 → 서버: itemId
	ShopEquip = "Core_ShopEquip", -- 클라 → 서버: itemId (장착/해제 토글)
	DailyClaim = "Core_DailyClaim", -- 클라 → 서버: 일일 보상 받기
	Leaderboard = "Core_Leaderboard", -- 서버 → 클라: 주간 상위 목록
}

local function getFolder(): Instance
	if RunService:IsServer() then
		local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
		if existing then
			return existing
		end
		local folder = Instance.new("Folder")
		folder.Name = FOLDER_NAME
		folder.Parent = ReplicatedStorage
		return folder
	end
	local folder = ReplicatedStorage:WaitForChild(FOLDER_NAME, CLIENT_WAIT_SECONDS)
	if not folder then
		error("[Remotes] ReplicatedStorage.Remotes not found. Is the server script running? Check the server Output.")
	end
	return folder
end

function Remotes.Event(name: string): RemoteEvent
	local folder = getFolder()
	local existing = folder:FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if RunService:IsServer() then
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		return remote
	end
	local waited = folder:WaitForChild(name, CLIENT_WAIT_SECONDS)
	if waited and waited:IsA("RemoteEvent") then
		return waited
	end
	error(string.format("[Remotes] RemoteEvent '%s' not found. Did the server create it?", name))
end

return Remotes
