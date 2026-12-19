--!strict
--[[
	Store — 서버가 보낸 내 프로필(Net.Profile)을 들고 있고, 바뀌면 알려 준다.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Core.Shared.Remotes)
local Net = require(ReplicatedStorage.Game.Net)

export type Profile = {
	Outfit: { Uniform: string, Headband: string },
	ShowFlag: boolean,
	Status: string,
	StatusPreset: string,
	Album: { any }?,
}

local Store = {}

local profile: Profile = {
	Outfit = { Uniform = "", Headband = "" },
	ShowFlag = true,
	Status = "",
	StatusPreset = "",
}
local listeners: { (Profile) -> () } = {}
local request: RemoteEvent? = nil

function Store.Start()
	Remotes.Event(Net.Profile).OnClientEvent:Connect(function(p: any)
		if type(p) ~= "table" then
			return
		end
		profile = p
		for _, fn in listeners do
			task.spawn(fn, profile)
		end
	end)
	request = Remotes.Event(Net.Request)
end

function Store.Get(): Profile
	return profile
end

function Store.OnChanged(fn: (Profile) -> ())
	table.insert(listeners, fn)
end

function Store.Send(action: string, ...: any)
	if request then
		request:FireServer(action, ...)
	end
end

return Store
