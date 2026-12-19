-- Same suite runs in a mocked Lua VM or Roblox Studio (see README).
return function(W,Sim,Repository)
 local passed=0
 local function test(name,fn)
  local ok,err=pcall(fn)
  assert(ok,name..': '..tostring(err));passed=passed+1;print('PASS '..name)
 end
 test('new profile validates',function() assert(W.validate(W.new(1000))) end)
 test('malformed nested data rejected without throwing',function()
  local p=W.new(1000);p.tanks[1]=false;assert(W.validate(p)==false)
  p=W.new(1000);p.tanks[2]=false;assert(W.validate(p)==false)
 end)
 test('space overlap and boundary rejected transactionally',function()
  local p=W.new(1000);local coins=p.coins
  assert(not W.apply(p,{kind='create',x=0,y=0,w=2,h=2}))
  assert(not W.apply(p,{kind='create',x=9,y=0,w=2,h=2}))
  assert(p.coins==coins and #p.tanks==1)
  assert(W.apply(p,{kind='create',x=4,y=0,w=6,h=5}))
 end)
 test('safe demolition moves inhabitants',function()
  local p=W.new(1000);local old=p.tanks[1].id
  p=assert(W.apply(p,{kind='create',x=4,y=0,w=6,h=5}))
  local target=p.tanks[2].id
  p=assert(W.apply(p,{kind='demolish',tank=old,target=target}))
  assert(#p.tanks==1 and #W.creatures(p,target)==14 and W.validate(p))
 end)
 test('shrinking below capacity rejected',function()
  local p=W.new(1000)
  assert(not W.apply(p,{kind='resize',tank=p.tanks[1].id,x=0,y=0,w=1,h=1}))
 end)
 test('paid animals cannot be sold',function()
  local p=W.new(1000);local f=p.creatures[1];f.paid=true
  local result,why=W.apply(p,{kind='sellFish',tank=f.tank,id=f.id})
  assert(result==nil and why=='protected')
 end)
 test('offline cap, replay and survival',function()
  local p=W.new(1000);p.creatures[1].health=1;p.tanks[1].water.ammonia=5
  local sum=W.offline(p,1000+86400)
  assert(sum.realSeconds==28800 and sum.gameSeconds==7200)
  assert(p.creatures[1].health==1 and not p.creatures[1].recovery)
  assert(W.offline(p,1000+86400).gameSeconds==0)
  assert(W.offline(p,900).gameSeconds==0)
  assert(W.validate(p))
 end)
 test('feed rejects NaN infinity tables and bounds',function()
  local s=Sim.new(8)
  for _,x in ipairs({0/0,math.huge,{},-10,999}) do assert(not Sim.canFeed(s,x)) end
 end)
 test('feed preflight and commit share cooldown',function()
  local s=Sim.new(8);assert(Sim.canFeed(s,480));assert(Sim.feed(s,480))
  assert(not Sim.canFeed(s,480));assert(not Sim.feed(s,480));assert(#s.pellets==7)
  for _=1,26 do Sim.step(s,.1) end
  assert(Sim.canFeed(s,480))
 end)
 test('pellets expire even in unviewed simulation',function()
  local s=Sim.new(8);assert(Sim.feed(s,480))
  for _=1,400 do Sim.step(s,.1) end
  assert(#s.pellets==0)
 end)
 test('all catalog species move within tank boundaries',function()
  local p=W.new(1000)
  for _,species in ipairs({'guppy','neon','cardinal','betta','cory','ancistrus','oto','rasbora','angel','discus','cherry','blue','yellow','crs','cbs','amano'}) do W.addCreature(p,p.tanks[1].id,species,false) end
  local s=Sim.new(7);Sim.sync(s,W.creatures(p,p.tanks[1].id));Sim.feed(s,500)
  for _=1,1800 do Sim.step(s,.1) end
  for _,f in ipairs(s.fish) do assert(f.x>=32 and f.x<=928 and f.y>=90 and f.y<=450) end
 end)
 test('CRS eats sinking food and stays on substrate',function()
  local p=W.new(1000);p.creatures={};local f=W.addCreature(p,p.tanks[1].id,'crs',false);f.satiety=0
  local s=Sim.new(9);Sim.sync(s,p.creatures);s.fish[1].x=480;s.fish[1].y=440
  s.pellets={{id=1,x=480,y=442,age=0,speed=13}}
  Sim.step(s,.1);assert(s.eaten==1 and #s.pellets==0 and s.fish[1].y>=400)
 end)
 test('repository lease and ambiguous commit replay',function()
  local stored=nil;local clock=1000;local drop=false
  local store={}
  function store:UpdateAsync(key,fn)
   local nextValue=fn(stored and W.copy(stored));if nextValue==nil then return nil end
   stored=W.copy(nextValue)
   if drop then drop=false;error('response lost after write') end
   return W.copy(stored)
  end
  local a=Repository.new(store,'A',function() return clock end,120)
  local p=assert(a:acquire(1))
  local b=Repository.new(store,'B',function() return clock end,120)
  assert(not b:acquire(1))
  p.coins=p.coins+100;drop=true;assert(not a:save(p,false))
  local revision=stored.revision
  p=assert(a:save(p,false));assert(p.coins==2500 and stored.revision==revision)
  assert(a:save(p,true));assert(b:acquire(1))
  assert(not a:save(p,false))
 end)
 test('unsafe water pauses breeding',function()
  local p=W.new(1000);p.tanks[1].water.ammonia=4
  local before=p.creatures[1].age;W.step(p,300,true)
  assert(p.creatures[1].age==before and p.stats.births==0)
 end)
 print('TOTAL '..passed..' tests passed');return passed
end
