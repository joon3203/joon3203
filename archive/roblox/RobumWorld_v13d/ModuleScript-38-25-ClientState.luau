--!strict
--[[
	ClientState — 서버가 보내준 내 상태(코인, 인벤토리, 장착, 패스, 일일 보상 등)를 보관한다.
	클라이언트는 이 값을 "표시"에만 쓴다. 진짜 값은 항상 서버에 있다.

	ClientState.Start()
	ClientState.OnChanged(function(state) ... UI 갱신 ... end)
]]

local Remotes = require(script.Parent.Parent.Shared.Remotes)

export type State = { [string]: any }

local ClientState = {}

local current: State? = nil
local listeners: { (State) -> () } = {}

function ClientState.Start()
	Remotes.Event(Remotes.Names.State).OnClientEvent:Connect(function(state: any)
		if typeof(state) ~= "table" then
			return
		end
		current = state
		for _, listener in listeners do
			task.spawn(listener, state)
		end
	end)
	-- 리스너를 연결하기 전에 보낸 상태를 놓쳤을 수도 있으니 한 번 요청한다
	Remotes.Event(Remotes.Names.RequestState):FireServer()
end

function ClientState.Get(): State?
	return current
end

-- 등록 즉시 현재 상태로 한 번 호출된다 (이미 받은 상태가 있다면)
function ClientState.OnChanged(listener: (State) -> ())
	table.insert(listeners, listener)
	local state = current
	if state then
		task.spawn(listener, state)
	end
end

return ClientState
