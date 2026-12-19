--!strict
--[[
	Solidify — v12 (2026-12-09) 자잘한 장식도 전부 부딪히게.

	v11 Declutter(작은 장식 충돌 끄기)를 대신한다. 맵을 다 지은 뒤 한 번:
	  충돌이 꺼진 장식 부품(Kit.Deco 등)을 켠다 → 화분·가로등·표지판·의자·트리·전구 기둥 등을 통과하지 못함.
	제외 (켜면 오히려 문제가 생기는 것)
	  - 보이지 않는 부품 (투명도 ≥ 0.95: 대기줄 구역·프롬프트 자리 등), Seat
	  - 바닥에 깐 얇은 판 (세운 높이 < 0.35: 줄눈·카펫·라인·천장판) — 밟고 다니는 면이라 켤 필요 없고 덜컹거림만 생김
	  - 에스컬레이터 발판·빗살판 (경사면의 컨베이어 속도를 가림), 엘리베이터 칸 (ElevatorClient가 직접 관리)
	  - 물·불꽃·빛줄기 같은 효과용 이름
]]

local Solidify = {}

local SKIP_WORDS = {
	"Tread",
	"Comb",
	"EscArrow",
	"Water",
	"Flame",
	"Beam Light",
	"Glow",
	"Snowfall",
	"Ray",
	"Mist",
	"Spray",
	"Bubble",
	"FastSign", -- 패스트 레인 입구 머리 높이 간판
}

local function skipByName(name: string): boolean
	for _, w in SKIP_WORDS do
		if string.find(name, w, 1, true) then
			return true
		end
	end
	return false
end

local function inElevator(p: Instance, root: Instance): boolean
	local cur = p.Parent
	while cur and cur ~= root do
		if string.sub(cur.Name, 1, 8) == "Elevator" then
			return true
		end
		cur = cur.Parent
	end
	return false
end

function Solidify.Run(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if not d:IsA("BasePart") or d.CanCollide or d:IsA("Seat") or d:IsA("VehicleSeat") then
			continue
		end
		if d.Transparency >= 0.95 or d.Material == Enum.Material.ForceField then
			continue
		end
		local s = d.Size
		local cf = d.CFrame
		local up = math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z
		if up < 0.35 then
			continue
		end
		if skipByName(d.Name) or inElevator(d, root) then
			continue
		end
		d.CanCollide = true
		n += 1
	end
	return n
end

return Solidify
