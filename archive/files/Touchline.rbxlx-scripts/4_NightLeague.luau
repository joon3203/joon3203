-- TOUCHLINE / Night League
local players={
 {"HAN","한도윤","KOR","F",89,84,42,95},
 {"OSEI","코피 오세이","GHA","F",96,80,49,92,32},
 {"LIMA","이우리 리마","BRA","F",86,79,41,90},
 {"DAHL","에밀 달","NOR","D",44,71,87,76},
 {"VEGA","닐 베가","ESP","M",73,88,78,69},
 {"REN","아오키 렌","JPN","M",85,96,68,88,28},
 {"OBI","치디 오비","NGA","D",48,67,83,89},
 {"ZAKI","아민 자키","MAR","M",76,84,69,82},
 {"FINN","리엄 핀","IRL","D",53,74,79,81},
 {"SARR","이사 사르","SEN","D",54,80,96,84,29},
 {"RIOS","니코 리오스","ARG","F",81,85,38,85},
 {"LIN","린웨이","CHN","M",65,81,82,77},
 {"RAO","아룬 라오","IND","G",35,72,81,64},
 {"VOS","티모 포스","NED","G",34,85,94,63,19},
 {"PENA","루카 페냐","COL","F",91,89,35,98,34},
 {"NOEL","마엘 노엘","FRA","D",58,76,81,83}}
local squad={1,3,11,5,8,12,4,7,9,16,13,2,6,10,14,15}
local shapes={{3,3,4,1},{2,4,4,1},{3,4,3,1}}
local roles={"F","M","D","G"}
local names={F="FW",M="MF",D="DF",G="GK"}
local styles={"전방 압박","점유율","역습"}
local rivals={"PORT CITY","ALBA 04","NORTH END","VIOLET SC","UNION 09","ROYAL BAY"}
local counters={"역습으로 압박 뒤 공간을 노려봐","전방 압박으로 패스 길을 막아봐","점유율을 높여 역습 기회를 줄여봐"}
local form,style,sel,cash,round,pts=1,1,1,35,1,0
local history,owned={},{}
for i,p in ipairs(players) do owned[i]=not p[9] end
local function rate(p,r)
 local a,b,c,d=p[5],p[6],p[7],p[8]
 local v=({F=.6*a+.15*b+.25*d,M=.12*a+.55*b+.18*c+.15*d,D=.68*c+.12*b+.2*d,G=.9*c+.1*b})[r]
 if p[4]~=r then v=v-((r=="G" or p[4]=="G") and 36 or 8) end
 return math.max(10,math.floor(v+.5))
end
local function stats()
 local n,t,s=0,{},0
 for j,count in ipairs(shapes[form]) do
  local z=0
  for _=1,count do
   n=n+1
   local v=rate(players[squad[n]],roles[j])
   z=z+v s=s+v
  end
  t[j]=z/count
 end
 return math.floor(s/11+.5),t
end
local function swap(i,j) squad[i],squad[j]=squad[j],squad[i] end
local function sign(i)
 local id=squad[i]
 if not owned[id] then
  if cash<players[id][9] then return false end
  cash=cash-players[id][9] owned[id]=true
 end
 swap(sel,i) return true
end
local function match()
 local _,v=stats()
 local opp=74+round*2
 local gap=(style-round)%3
 local edge=({[0]=0,[1]=-6,[2]=6})[gap]
 local attack=v[1]*.68+v[2]*.32+edge+(shapes[form][1]-3)*4
 local defense=v[3]*.52+v[4]*.28+v[2]*.2+edge+(shapes[form][3]-4)*4
 local a,b=0,0
 local events={}
 for i=1,10 do
  local ours=math.random()<math.clamp(.5+(v[2]-opp+edge)/95,.24,.76)
  local goal=math.random()<math.clamp(.26+(ours and attack-opp or opp-defense)/85,.06,.63)
  local who=ours and players[squad[math.random(shapes[form][1]+1)]][1] or rivals[round]
  if goal then if ours then a=a+1 else b=b+1 end end
  events[i]={i*9-math.random(0,6),who,goal,a,b,ours}
 end
 local score=a>b and 3 or a==b and 1 or 0
 local prize=9+score*3
 history[round]=a.." : "..b
 pts=pts+score cash=cash+prize round=round+1
 return events,prize
end
-- UI
local gui=script.Parent
local C=Color3.fromHex
local bg,panel,ink,muted,lime,rose="090F18","131F2D","F3F7FB","9DAFBE","CBFF49","FF917B"
local function box(root,x,y,w,h,color,r,kind)
 local o=Instance.new(kind or "Frame")
 o.BorderSizePixel=0 o.Size=UDim2.fromOffset(w,h) o.Position=UDim2.fromOffset(x,y)
 if color then o.BackgroundColor3=C(color) else o.BackgroundTransparency=1 end
 if r then local k=Instance.new("UICorner") k.CornerRadius=UDim.new(0,r) k.Parent=o end
 o.Parent=root return o
end
local function border(o,c,w)
 local b=Instance.new("UIStroke") b.Color=C(c) b.Thickness=w or 1 b.ApplyStrokeMode=Enum.ApplyStrokeMode.Border b.Parent=o
end
local function label(o,x,y,w,h,str,size,col,center)
 local l=box(o,x,y,w,h,nil,nil,"TextLabel")
 l.Text=tostring(str) l.TextColor3=C(col or ink) l.TextSize=size
 l.Font=size>=20 and Enum.Font.GothamBlack or Enum.Font.GothamBold
 l.TextXAlignment=center and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
 return l
end
local function button(o,x,y,w,h,str,f,active)
 local b=box(o,x,y,w,h,active and lime or "233447",9,"TextButton")
 b.Text=str b.TextSize=16 b.Font=Enum.Font.GothamBold b.TextColor3=C(active and bg or ink)
 b.Activated:Connect(f) return b
end
local screen=Instance.new("Frame")
screen.Size=UDim2.fromScale(1,1) screen.BorderSizePixel=0 screen.BackgroundColor3=C(bg) screen.Parent=gui
local canvas=box(screen,0,0,1280,760,bg)
canvas.AnchorPoint=Vector2.new(.5,.5) canvas.Position=UDim2.fromScale(.5,.5)
local scale=Instance.new("UIScale") scale.Parent=canvas
local page=box(canvas,0,0,1280,760,bg)
local function resize() scale.Scale=math.min(screen.AbsoluteSize.X/1280,screen.AbsoluteSize.Y/760) end
screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize) resize()
local atlas
local ok,err=pcall(function()
 local image=game:GetService("AssetService"):CreateEditableImage({Size=Vector2.new(1024,1024)})
 local enc=game:GetService("EncodingService")
 for i=0,63 do
  local raw=enc:Base64Decode(buffer.fromstring(script:WaitForChild("Row"..i).Value))
  image:WritePixelsBuffer(Vector2.new(0,i*16),Vector2.new(1024,16),raw)
 end
 atlas=Content.fromObject(image)
end)
if not ok then warn(err) end
local function face(o,id,x,y,w)
 if not atlas then label(o,x,y,w,w,players[id][3],19,muted,true) return end
 local p=box(o,x,y,w,w,nil,8,"ImageLabel")
 p.ImageContent=atlas p.ImageRectSize=Vector2.new(250,250)
 p.ImageRectOffset=Vector2.new((id-1)%4*256+3,math.floor((id-1)/4)*256+3)
end
local moving=false
local draw
local function fixture()
 moving=false
 local opponent=rivals[round]
 local events,prize=match()
 page:ClearAllChildren()
 local f=box(page,100,65,1080,630,panel,22)
 label(f,0,38,1080,30,"NIGHT LEAGUE     /     MATCHDAY  0"..(round-1),16,lime,true)
 label(f,50,102,300,80,"TYRVEL FC",32,ink,true)
 label(f,730,102,300,80,opponent,32,ink,true)
 local score=label(f,350,85,380,106,"0  :  0",78,lime,true)
 local bar=box(f,125,205,830,4,"354658")
 local prog=box(bar,0,0,0,4,lime)
 local logs={}
 for i,e in ipairs(events) do
  task.wait(.42)
  score.Text=e[4].."  :  "..e[5] prog.Size=UDim2.fromScale(e[1]/90,1)
  logs[i]=label(f,130+math.floor((i-1)/5)*435,247+(i-1)%5*43,410,38,string.format("%02d'    %-12s   ",e[1],e[2])..(e[3] and "골!" or "슈팅 차단"),18,e[3] and (e[6] and lime or rose) or muted)
 end
 prog.Size=UDim2.fromScale(1,1)
 label(f,0,470,1080,46,"경기 종료     /     승점 "..pts.."     /     영입 예산 +"..prize.." M",21,ink,true)
 button(f,350,532,380,60,"계속하기   →",function() draw() end,true)
end
draw=function()
 page:ClearAllChildren()
 local team,v=stats()
 label(page,25,10,270,55,"TOUCHLINE",34,lime)
 label(page,275,13,390,48,"TYRVEL FC    /    NIGHT LEAGUE",16,muted)
 label(page,762,13,510,48,"OVR   "..team.."        |        승점   "..pts.." / 18        |        예산   "..cash.." M",19,ink,true)
 local pitch=box(page,24,82,660,640,"103732",16)
 pitch.ClipsDescendants=true
 for i=1,5 do box(pitch,i*110-110,0,55,640,"123D37") end
 border(box(pitch,22,20,616,600,nil,4),"417068")
 box(pitch,22,320,616,1,"417068")
 border(box(pitch,247,237,166,166,nil,83),"417068")
 for _,y in ipairs({20,534}) do border(box(pitch,168,y,324,86),"417068") end
 local k=0
 local slot
 for j,count in ipairs(shapes[form]) do
  for z=1,count do
   k=k+1 local i=k local id=squad[i] local p=players[id] local r=roles[j]
   if sel==i then slot=r end
   local x=330+(z-(count+1)/2)*(count==4 and 144 or 176)
   local b=button(pitch,x-54,({24,177,330,483})[j],108,130,"",function() if moving then swap(sel,i) moving=false end sel=i draw() end,false)
   b.BackgroundColor3=C(i==sel and lime or bg)
   face(b,id,2,2,104)
   local badge=box(b,-10,6,38,43,p[4]==r and "213D45" or "973C39",6)
   label(badge,0,1,38,23,rate(p,r),20,ink,true)
   label(badge,0,24,38,16,names[r],12,ink,true)
   label(b,0,105,108,24,p[1],15,i==sel and bg or ink,true)
   if i==sel then border(b,lime,2) end
  end
 end
 button(pitch,467,565,168,43,moving and "자리 변경 취소" or "선발 자리 변경",function() moving=not moving draw() end,moving)
 local id=squad[sel] local p=players[id]
 local info=box(page,704,82,552,211,panel,14)
 face(info,id,12,12,187)
 label(info,218,11,315,24,string.format("%02d",sel).."    /    "..p[3].."    ·    "..names[p[4]].."    /    "..p[2],15,muted)
 label(info,216,36,310,51,p[1].."   "..rate(p,slot),36,lime)
 for i,n in ipairs({"결정력","패스","수비","속도"}) do
  local y=85+i*23-23
  label(info,218,y,72,23,n,14,muted)
  box(info,290,y+9,190,5,"314354",3)
  box(info,290,y+9,1.9*p[4+i],5,lime,3)
  label(info,495,y,50,23,p[4+i],16)
 end
 label(info,218,178,328,25,p[4]~=slot and "포지션 불일치  /  능력치 감소" or "적정 포지션  ·  "..names[slot],14,p[4]~=slot and rose or muted)
 label(page,708,300,548,36,"영입 · 교체    /    "..p[1].." 대신 투입할 선수 선택",16)
 for i=12,16 do
  local pid=squad[i] local a=players[pid]
  local price=owned[pid] and 0 or a[9]
  swap(sel,i) local diff=stats()-team swap(sel,i)
  local b=button(page,704+(i-12)*112,343,104,171,"",function() if sign(i) then moving=false draw() end end,false)
  face(b,pid,3,3,98)
  label(b,0,101,104,23,a[1].."  "..names[a[4]],14,ink,true)
  label(b,0,123,104,20,string.format("OVR  %+d",diff),14,diff<0 and rose or lime,true)
  label(b,0,144,104,21,price==0 and "교체" or "영입 "..price.." M",15,price>cash and rose or ink,true)
  if price>cash then b.AutoButtonColor=false end
 end
 for i,t in ipairs({"4-3-3","4-4-2","3-4-3"}) do
  local x=704+(i-1)*186
  button(page,x,527,180,36,t,function() form=i draw() end,form==i)
  button(page,x,569,180,36,styles[i],function() style=i draw() end,style==i)
 end
 if round<=6 then
  local s=(round-1)%3+1
  label(page,706,612,555,33,"R"..round.."    "..rivals[round].."    /    "..styles[s].."   ·   "..counters[s],15,muted)
  button(page,704,652,552,70,"경기 시작     /     VS   "..rivals[round].."     →",fixture,true)
 else
  label(page,706,612,555,33,"시즌 종료   ·   "..pts.."점    /    "..table.concat(history,"     "),15,muted)
  button(page,704,652,552,70,(pts>=12 and "리그 우승" or "우승 목표 12점").."    /    선수 유지하고 새 시즌   →",function() round=1 pts=0 history={} draw() end,true)
 end
 label(page,24,728,1200,28,moving and "교체할 다른 선발을 누르세요." or atlas and "선발을 누른 뒤 오른쪽 카드를 누르면 즉시 영입·교체됩니다. 빨간 배지는 포지션 불일치입니다." or "초상화를 불러오지 못해 국가 코드로 표시합니다. Output을 확인하세요.",14,muted)
end
draw()
