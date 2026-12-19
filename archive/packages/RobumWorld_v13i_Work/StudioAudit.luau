--!strict
-- v13i: Studio 플레이 시작 후 서버 명령창에서 실행한다. 부품을 변경하지 않고 통행 방해 후보만 출력한다.
local root = workspace:WaitForChild("ParkMap", 15)
assert(root, "맵 생성 후 실행하세요")
local params = OverlapParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = {root}
params.RespectCanCollide = true
local warnings = 0
local function flag(label: string, part: Instance)
	warnings += 1
	if warnings <= 50 then warn(label, part:GetFullName()) end
end
local function inspect(label: string, center: Vector3, size: Vector3)
	for _, hit in workspace:GetPartBoundsInBox(CFrame.new(center), size, params) do
		flag(label, hit)
	end
end
for i = 1, 5 do
	inspect("노래방 입구 " .. i, Vector3.new((i-3)*24,-132.6,-84),Vector3.new(4,5,11))
end
inspect("스타 크루저 입구",Vector3.new(-1,-98,-158.8),Vector3.new(19,5,1.4))
for _,z in {-34,34} do
	inspect("링크 문",Vector3.new(0,-132,z),Vector3.new(10,5,2))
end
-- v13i: 미로 전체 정답 동선을 4스터드 폭으로 훑는다.
local route = { 0, 11, 22, 23, 12, 1, 2, 13, 24, 35, 46, 45, 56, 55, 66, 67, 68, 79, 80, 81, 70, 69, 58, 47, 36, 25, 26, 15, 16, 5, 6, 7, 8, 9, 20, 31, 42, 53, 52, 63, 64, 75, 74, 85, 86, 87, 76, 65, 54, 43, 32, 21, 10 }
local last: Vector3? = nil
for _, id in route do
	local p = Vector3.new(118+12*(id%11),-98.5,98.25+12.5*math.floor(id/11))
	if last then
		local delta = p-last
		inspect("무덤 동선 "..id,(last+p)/2,Vector3.new(math.abs(delta.X)+4,5.6,math.abs(delta.Z)+4))
	end
	last = p
end
inspect("무덤 입구",Vector3.new(118,-98.5,92),Vector3.new(5,5.6,12))
inspect("무덤 출구",Vector3.new(238,-98.5,92),Vector3.new(5,5.6,12))
-- 상부 외벽의 빠진 면을 네 방향으로 표본 검사한다.
local paramsRay = RaycastParams.new()
paramsRay.FilterType = Enum.RaycastFilterType.Include
paramsRay.FilterDescendantsInstances = {root}
paramsRay.RespectCanCollide = true
for _, h in {34,66,99,107} do
	for side = -1,1,2 do
		for z = -196,196,4 do
			if not workspace:Raycast(Vector3.new(side*276,h,z),Vector3.new(side*10,0,0),paramsRay) then flag("동서 벽 누락 "..side.." / "..h.." / "..z,root) end
		end
		for x = -276,276,4 do
			if not workspace:Raycast(Vector3.new(x,h,side*196),Vector3.new(0,0,side*10),paramsRay) then flag("남북 벽 누락 "..x.." / "..h.." / "..side,root) end
		end
	end
end
local keys: {[string]: number} = {}
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") then
		if d.Transparency >= 0.98 and d.CanCollide and d.Name ~= "LandingBlock" then flag("투명 충돌 후보", d) end
		if d.Name == "SnackCounter" and not d:FindFirstChildOfClass("ProximityPrompt") then flag("주문 불가",d) end
	elseif d:IsA("ProximityPrompt") then
		local kind = d:GetAttribute("Park_Prompt")
		if type(kind) == "string" then keys[kind] = (keys[kind] or 0) + 1 end
	end
end
for _, key in {"Song1","Song2","Song3","Song4","Song5","Song6","SingStop","DanceStart","Chords","IceLap","Relic","Escape","Karaoke","Snack","Echo","Orbit"} do
	print(key, keys[key] or 0)
end
print("충돌·주문 점검 후보 수", warnings)
