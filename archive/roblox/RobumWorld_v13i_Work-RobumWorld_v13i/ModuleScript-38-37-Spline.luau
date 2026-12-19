--!strict
--[[
	Spline — 제어점을 지나는 매끈한 닫힌 곡선 (Catmull-Rom) + 길이 기준 샘플링 + 회전 최소화 프레임.

	Spline.new(points, closed?, step?) → spline
	spline.Length               전체 길이 (스터드)
	spline:At(s) → CFrame       길이 s 지점의 위치·방향 (LookVector = 진행 방향, UpVector = 레일 위쪽)
	                            루프(세로 회전)에서도 뒤집히지 않도록 "회전 최소화 프레임"으로 위쪽을 이어 간다.
	spline:Y(s) → number        높이 (속도 계산용)

	서버(레일 짓기)와 클라이언트(차량 움직이기)가 같은 점·같은 함수로 같은 곡선을 만든다.
]]

local Spline = {}
Spline.__index = Spline

export type Spline = typeof(setmetatable(
	{} :: {
		Length: number,
		Step: number,
		Pos: { Vector3 },
		Frames: { CFrame },
		Dist: { number },
		Closed: boolean,
	},
	Spline
))

local function catmull(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2, t3 = t * t, t * t * t
	return 0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (3 * p1 - p0 - 3 * p2 + p3) * t3)
end

-- 회전 최소화 프레임 (double reflection, Wang et al. 2008)
local function nextUp(x0: Vector3, t0: Vector3, r0: Vector3, x1: Vector3, t1: Vector3): Vector3
	local v1 = x1 - x0
	local c1 = v1:Dot(v1)
	if c1 < 1e-9 then
		return r0
	end
	local rL = r0 - (2 / c1) * v1:Dot(r0) * v1
	local tL = t0 - (2 / c1) * v1:Dot(t0) * v1
	local v2 = t1 - tL
	local c2 = v2:Dot(v2)
	if c2 < 1e-9 then
		return rL
	end
	return rL - (2 / c2) * v2:Dot(rL) * v2
end

function Spline.new(points: { Vector3 }, closed: boolean?, step: number?): Spline
	local isClosed = closed ~= false
	local n = #points
	local function p(i: number): Vector3
		if isClosed then
			return points[((i - 1) % n) + 1]
		end
		return points[math.clamp(i, 1, n)]
	end
	-- 촘촘한 원시 점 → 길이 누적
	local raw: { Vector3 } = {}
	local segs = if isClosed then n else n - 1
	for i = 1, segs do
		for k = 0, 19 do
			table.insert(raw, catmull(p(i - 1), p(i), p(i + 1), p(i + 2), k / 20))
		end
	end
	table.insert(raw, if isClosed then raw[1] else points[n])
	local cum = { 0 }
	for i = 2, #raw do
		cum[i] = cum[i - 1] + (raw[i] - raw[i - 1]).Magnitude
	end
	local length = cum[#raw]
	-- 일정 간격(step)으로 다시 샘플
	local h = step or 1
	local count = math.max(2, math.floor(length / h))
	h = length / count
	local pos: { Vector3 } = {}
	local j = 1
	for k = 0, count do
		local s = k * h
		while j < #raw - 1 and cum[j + 1] < s do
			j += 1
		end
		local span = cum[j + 1] - cum[j]
		local t = if span > 1e-6 then (s - cum[j]) / span else 0
		pos[k + 1] = raw[j]:Lerp(raw[j + 1], math.clamp(t, 0, 1))
	end
	-- 접선
	local tan: { Vector3 } = {}
	for k = 1, #pos do
		local a = pos[math.max(1, k - 1)]
		local b = pos[math.min(#pos, k + 1)]
		if isClosed and (k == 1 or k == #pos) then
			a = pos[#pos - 1]
			b = pos[2]
		end
		local d = b - a
		tan[k] = if d.Magnitude > 1e-6 then d.Unit else Vector3.zAxis
	end
	-- 위쪽: 첫 점은 세계 위쪽에서 시작, RMF로 이어 가기
	local ups: { Vector3 } = {}
	local t1 = tan[1]
	local up0 = (Vector3.yAxis - t1 * t1:Dot(Vector3.yAxis))
	ups[1] = if up0.Magnitude > 1e-3 then up0.Unit else Vector3.xAxis
	for k = 2, #pos do
		ups[k] = nextUp(pos[k - 1], tan[k - 1], ups[k - 1], pos[k], tan[k]).Unit
	end
	-- 닫힌 곡선: 한 바퀴 돌고 생긴 비틀림을 전체에 고르게 나눠 되돌림
	if isClosed then
		local last = ups[#ups]
		local first = ups[1]
		local axis = tan[1]
		local a = math.atan2(axis:Dot(last:Cross(first)), last:Dot(first))
		for k = 1, #ups do
			local f = (k - 1) / (#ups - 1)
			ups[k] = CFrame.fromAxisAngle(tan[k], a * f):VectorToWorldSpace(ups[k])
		end
	end
	local frames: { CFrame } = {}
	local dist: { number } = {}
	for k = 1, #pos do
		local look = tan[k]
		local up = ups[k]
		local right = look:Cross(up).Unit
		up = right:Cross(look).Unit
		frames[k] = CFrame.fromMatrix(pos[k], right, up, -look)
		dist[k] = (k - 1) * h
	end
	local self = setmetatable({
		Length = length,
		Step = h,
		Pos = pos,
		Frames = frames,
		Dist = dist,
		Closed = isClosed,
	}, Spline)
	return self
end

function Spline.At(self: Spline, s: number): CFrame
	local len = self.Length
	if self.Closed then
		s = s % len
	else
		s = math.clamp(s, 0, len)
	end
	local f = s / self.Step
	local i = math.floor(f)
	local t = f - i
	local a = self.Frames[math.min(i + 1, #self.Frames)]
	local b = self.Frames[math.min(i + 2, #self.Frames)]
	return a:Lerp(b, t)
end

function Spline.Y(self: Spline, s: number): number
	return self:At(s).Position.Y
end

return Spline
