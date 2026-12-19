--!strict
-- v13h: Kit.Part에서 지정한 구조물 충돌은 유지한다. 장식에 일괄 충돌을 다시 켜면 간판과 조명이 길을 막는다.
local Solidify = {}
local anchors: {[string]: boolean} = {
	MicSpot = true, SnackCounter = true, Glow = true, StarGlow = true,
	PhotoAnchor = true, PromptAnchor = true, TopicAnchor = true,
}
function Solidify.Run(root: Instance): number
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency == 1 and anchors[d.Name] then
			if d.CanCollide then n += 1 end
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return n
end
return Solidify
