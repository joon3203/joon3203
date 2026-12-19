-- Offline GUI execution harness. Not a Roblox emulator or Studio certification.
local function event()
 local e={listeners={}}
 function e:Connect(fn) table.insert(self.listeners,fn);return {Disconnect=function() end} end
 function e:Fire(...) for _,fn in ipairs(self.listeners) do fn(...) end end
 return e
end
function Color(r,g,b)
 local c={R=r,G=g,B=b}
 function c:Lerp(other,t) return Color(self.R+(other.R-self.R)*t,self.G+(other.G-self.G)*t,self.B+(other.B-self.B)*t) end
 return c
end
Color3={fromRGB=function(r,g,b) return Color(r/255,g/255,b/255) end,fromHex=function(hex) return Color(tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255) end}
Vector2={new=function(x,y) return {X=x,Y=y} end,zero={X=0,Y=0}}
UDim2={new=function(a,b,c,d) return {X={Scale=a,Offset=b},Y={Scale=c,Offset=d}} end}
UDim2.fromOffset=function(x,y) return UDim2.new(0,x,0,y) end
UDim2.fromScale=function(x,y) return UDim2.new(x,0,y,0) end
Enum=setmetatable({},{__index=function(t,k) local v=setmetatable({},{__index=function(_,n) return n end});rawset(t,k,v);return v end})
math.clamp=function(v,a,b) return math.max(a,math.min(b,v)) end
Random={new=function(seed)
 local s={seed=math.max(1,seed or 1)}
 function s:NextNumber(a,b) self.seed=(self.seed*16807)%2147483647;return a+(b-a)*self.seed/2147483647 end
 function s:NextInteger(a,b) return math.floor(self:NextNumber(a,b+1)) end
 return s
end}
Nodes={};local methods={};local mt={}
function Geometry(n)
 if n._class=='ScreenGui' or not n._p.Parent then return 0,0,VIEW_WIDTH,VIEW_HEIGHT,1 end
 local px,py,pw,ph,ps=Geometry(n._p.Parent)
 local pos=n._p.Position or UDim2.fromOffset(0,0);local size=n._p.Size or UDim2.fromOffset(0,0)
 local own=1
 for _,ch in ipairs(n._children) do if not ch._dead and ch._class=='UIScale' then own=ch._p.Scale or 1 end end
 local w=(size.X.Scale*pw+size.X.Offset*ps)*own;local h=(size.Y.Scale*ph+size.Y.Offset*ps)*own
 local anchor=n._p.AnchorPoint or Vector2.zero
 local x=px+pos.X.Scale*pw+pos.X.Offset*ps-anchor.X*w
 local y=py+pos.Y.Scale*ph+pos.Y.Offset*ps-anchor.Y*h
 local scroll=n._p.Parent._p.CanvasPosition
 if scroll then x=x-scroll.X*ps;y=y-scroll.Y*ps end
 return x,y,w,h,ps*own
end
mt.__index=function(n,k)
 if methods[k] then return methods[k] end
 if k=='AbsoluteSize' then local _,_,w,h=Geometry(n);return Vector2.new(w,h) end
 if k=='AbsolutePosition' then local x,y=Geometry(n);return Vector2.new(x,y) end
 if n._p[k]~=nil then return n._p[k] end
 for _,c in ipairs(n._children) do if not c._dead and c._p.Name==k then return c end end
 return nil
end
mt.__newindex=function(n,k,v)
 if k=='Parent' and v then table.insert(v._children,n) end
 n._p[k]=v
end
Instance={new=function(cls)
 local n=setmetatable({_class=cls,_children={},_p={Visible=true,BackgroundTransparency=0,Size=UDim2.fromOffset(0,0),Position=UDim2.fromOffset(0,0),AnchorPoint=Vector2.zero,Scale=1,CanvasPosition=Vector2.zero},_events={},_attrs={},_dead=false},mt)
 n._p.Activated=event();n._p.InputBegan=event();table.insert(Nodes,n);return n
end}
function methods:GetChildren() local a={};for _,c in ipairs(self._children) do if not c._dead then table.insert(a,c) end end;return a end
function methods:Destroy() rawset(self,'_dead',true);for _,c in ipairs(self._children) do c:Destroy() end end
function methods:IsA(cls) return self._class==cls end
function methods:WaitForChild(name) return assert(self[name],name..' is missing') end
function methods:GetPropertyChangedSignal(k) if not self._events[k] then self._events[k]=event() end;return self._events[k] end
function methods:SetAttribute(k,v) self._attrs[k]=v end
function methods:GetAttribute(k) return self._attrs[k] end
function methods:FireServer(a) LAST_COMMAND=a end
local function node(parent,cls,name) local n=Instance.new(cls);n.Name=name;n.Parent=parent;return n end
Services={}
Services.ReplicatedStorage=node(nil,'Folder','ReplicatedStorage')
local aq=node(Services.ReplicatedStorage,'Folder','Aquarium')
for _,name in ipairs({'Catalog','Config','World','Simulation','SpriteData','Layout','Motion','AssetConfig','Genetics','BackdropData','Experience'}) do node(aq,'ModuleScript',name) end
local remotes=node(aq,'Folder','Remotes')
for _,name in ipairs({'Command','Snapshot','Notice'}) do local n=node(remotes,'RemoteEvent',name);n.OnClientEvent=event() end
ClientFolder=node(nil,'Folder','Client')
for _,name in ipairs({'Widgets','PixelRenderer','ItemArt','Scenery','Main'}) do node(ClientFolder,'ModuleScript',name) end
PlayerGui=node(nil,'PlayerGui','PlayerGui')
local player={UserId=123,WaitForChild=function(_,name) return PlayerGui end}
Services.Players={LocalPlayer=player}
Services.RunService={RenderStepped=event()}
Services.UserInputService={InputBegan=event(),InputChanged=event(),InputEnded=event(),GetFocusedTextBox=function() return nil end}
Services.StarterGui={SetCoreGuiEnabled=function() end}
Services.HttpService={JSONEncode=function(_,v) return JSON_ENCODE(v) end}
game={GetService=function(_,name) return assert(Services[name],name) end}
task={spawn=function(fn) -- Do not run infinite network handshake in an offline harness.
end,wait=function() end}
ModuleCache={}
require=function(n)
 local key=n.Name
 if ModuleCache[key] then return ModuleCache[key] end
 local prior=script;script=n
 local value=assert(load(SOURCE(key),key))()
 script=prior;ModuleCache[key]=value;return value
end
function StartClient()
 script=ClientFolder.Main;assert(load(SOURCE('Main'),'Main.client'))()
end
function SendSnapshot(p,s,seq)
 Services.ReplicatedStorage.Aquarium.Remotes.Snapshot.OnClientEvent:Fire({profile=p,active=p.tanks[1].id,simulation=s,seq=seq or 0,save='local'})
end
function IsVisible(n)
 if n._dead or n.Visible==false then return false end
 return not n.Parent or IsVisible(n.Parent)
end
function ClickText(text)
 for i=#Nodes,1,-1 do local n=Nodes[i];if IsVisible(n) and n._class=='TextButton' and n.Text==text then n.Activated:Fire();return true end end
 return false
end

function FindNode(name)
 for i=#Nodes,1,-1 do if not Nodes[i]._dead and Nodes[i].Name==name then return Nodes[i] end end
end
function WorldInput(x,y,kind)
 local cx,cy,_,_,scale=Geometry(FindNode('AquariumWorld'))
 return {Position=Vector2.new(cx+x*scale,cy+y*scale),UserInputType=kind or Enum.UserInputType.MouseButton1}
end
function TapWorld(x,y) FindNode('AquariumTouch').Activated:Fire(WorldInput(x,y)) end
