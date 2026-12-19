--!strict
-- v13h: Studio 플레이 시작 후 서버 명령창에서 실행한다. 부품을 변경하지 않고 통행 방해 후보만 출력한다.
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
	inspect("노래방 입구 " .. i, Vector3.new((i-3)*24,-92.6,-84),Vector3.new(4,5,11))
end
inspect("스타 크루저 입구",Vector3.new(-1,-68,-158.8),Vector3.new(19,5,1.4))
for _,z in {-34,34} do
	inspect("링크 문",Vector3.new(0,-92,z),Vector3.new(10,5,2))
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
for _, key in {"Song1","Song2","SingStop","Karaoke","Snack","Echo","Orbit"} do
	print(key, keys[key] or 0)
end
print("충돌·주문 점검 후보 수", warnings)
