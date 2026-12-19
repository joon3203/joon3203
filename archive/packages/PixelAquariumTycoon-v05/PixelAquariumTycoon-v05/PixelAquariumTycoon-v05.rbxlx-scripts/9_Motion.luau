-- Shared deterministic eight-pose pixel deformation; animation is cosmetic only.
local M={Frames=8,Fps=8}
local wave={0,1,1,0,0,-1,-1,0}
function M.offset(behavior,x,y,frame)
 local f=frame%8+1;local w=wave[f]
 if behavior=='graze' then
  if y>=11 then return ((math.floor(x/3)+frame)%2),0 end
  if x>=25 and y<8 then return 0,w end
  return 0,0
 end
 if x<8 then
  local strength=behavior=='school' and 1 or (behavior=='territorial' and 2 or 1.5)
  return 0,math.floor(w*strength*(8-x)/8+.5)
 end
 if y<5 or y>11 then return 0,w end
 return 0,0
end
return M
