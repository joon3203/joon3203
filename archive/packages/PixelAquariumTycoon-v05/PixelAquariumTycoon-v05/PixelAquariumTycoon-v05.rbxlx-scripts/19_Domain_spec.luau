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
 test('breeder selection is server validated',function()
  local p=W.new(1000);local f=p.creatures[1]
  local next=assert(W.apply(p,{kind='selectBreeder',tank=f.tank,id=f.id,value=false}))
  assert(next.creatures[1].selected==false and p.creatures[1].selected==nil)
  assert(not W.apply(p,{kind='selectBreeder',tank=f.tank,id=f.id,value='false'}))
  assert(W.validate(next))
 end)
 test('offspring lineage, traits and saved randomness',function()
  local p=W.new(1000);local mother=nil;local father=nil
  for _,f in ipairs(p.creatures) do if f.species=='guppy' then if f.sex=='F' then mother=f else father=f end end end
  mother.brood=.001;mother.mate={id=father.id,color=father.color,pattern=father.pattern,generation=father.generation}
  local q=W.copy(p)
  W.step(p,60,false);W.step(q,60,false)
  assert(p.stats.births==1 and #p.creatures==15)
  local baby=p.creatures[#p.creatures];assert(baby.age==0 and baby.generation==2)
  assert(baby.lineage[1]==mother.id and baby.lineage[2]==father.id)
  assert(baby.color>=0 and baby.color<=1 and baby.pattern>=1 and baby.pattern<=4)
  assert(p.geneticSeed==q.geneticSeed and baby.color==q.creatures[#q.creatures].color)
  assert(W.validate(p))
 end)
 test('surface grazers use hardscape anchor',function()
  local p=W.new(1000);p.creatures={};W.addCreature(p,p.tanks[1].id,'ancistrus',false)
  p.tanks[1].decor={{kind='wood',x=.7,y=.8}}
  local s=Sim.new(7);Sim.sync(s,p.creatures,p.tanks[1])
  for _=1,2400 do Sim.step(s,.1) end
  assert(math.abs(s.fish[1].x-.7*960)<60 and s.fish[1].mode=='surface')
 end)
 test('new player starts with CRS; old schemas stay valid',function()
  local p=W.new(1000);local n=0
  for _,f in ipairs(p.creatures) do if f.species=='crs' then n=n+1 end end
  assert(n==4 and W.validate(p));p.geneticSeed=nil;assert(W.validate(p))
 end)
 test('spawned eggs incubate independently and hatch',function()
  local p=W.new(1000);W.step(p,60,false)
  assert(p.clutches and #p.clutches>0)
  local egg=p.clutches[1];local id=egg.mother.id
  for i=#p.creatures,1,-1 do if p.creatures[i].id==id then table.remove(p.creatures,i) end end
  for _,t in ipairs(p.tanks) do t.breeding=false end
  egg.remaining=.001
  local count=#p.creatures;W.step(p,60,false)
  assert(#p.creatures==count+3 and W.validate(p))
 end)
 test('incubation pauses in hazardous water',function()
  local p=W.new(1000);W.step(p,60,false);local egg=p.clutches[1];local remaining=egg.remaining
  p.tanks[1].water.ammonia=5;W.step(p,300,true)
  assert(egg.remaining==remaining)
 end)
 test('demolition safely transfers eggs even without fish',function()
  local p=W.new(1000);W.step(p,60,false);p.creatures={}
  local old=p.tanks[1].id
  p=assert(W.apply(p,{kind='create',x=4,y=0,w=6,h=5}));local dest=p.tanks[2].id
  assert(not W.apply(p,{kind='demolish',tank=old}))
  p=assert(W.apply(p,{kind='demolish',tank=old,target=dest}))
  for _,egg in ipairs(p.clutches) do assert(egg.tank==dest) end
  assert(W.validate(p))
 end)
 test('epiphytes require nearby hardscape; rooted plants meet substrate',function()
  local p=W.new(1000);local id=p.tanks[1].id
  assert(not W.apply(p,{kind='plant',tank=id,item='anubias',x=.95,y=.3}))
  local next=assert(W.apply(p,{kind='plant',tank=id,item='anubias',x=.4,y=.82}))
  assert(next.tanks[1].plants[#next.tanks[1].plants].anchor)
  next=assert(W.apply(p,{kind='plant',tank=id,item='rotala',x=.6,y=.3}))
  assert(next.tanks[1].plants[#next.tanks[1].plants].y==.9)
 end)
 test('attached plants move with hardscape',function()
  local p=W.new(1000);local id=p.tanks[1].id
  p=assert(W.apply(p,{kind='plant',tank=id,item='anubias',x=.4,y=.82}))
  local plant=p.tanks[1].plants[#p.tanks[1].plants];local oldX=plant.x
  local next=assert(W.apply(p,{kind='moveObject',tank=id,id=plant.anchor,x=.45,y=.85}))
  local moved=next.tanks[1].plants[#next.tanks[1].plants]
  assert(math.abs(moved.x-oldX-.05)<.0001 and W.validate(next))
 end)
 test('research costs and limits are authoritative',function()
  local p=W.new(1000);local old=p.coins
  p=assert(W.apply(p,{kind='research',item='filtration',cost=0}))
  assert(p.coins==old-200 and p.research.filtration==1)
  assert(not W.apply(p,{kind='research',item='unknown'}))
  p.coins=10000
  p=assert(W.apply(p,{kind='research',item='filtration'}))
  p=assert(W.apply(p,{kind='research',item='filtration'}))
  assert(not W.apply(p,{kind='research',item='filtration'}))
  assert(W.validate(p))
 end)
 test('nickname reward is once only and names are validated',function()
  local p=W.new(1000);local id=p.creatures[1].id;local coins=p.coins
  assert(not W.apply(p,{kind='nickname',tank=p.tanks[1].id,id=id,value='unmoderated text'}))
  assert(not W.apply(p,{kind='nickname',tank=p.tanks[1].id,id=id,value=13}))
  assert(not W.apply(p,{kind='nickname',tank=p.tanks[1].id,id='foreign',value=1}))
  p=assert(W.apply(p,{kind='nickname',tank=p.tanks[1].id,id=id,value=1}));assert(p.coins==coins+25 and p.creatures[1].nickname==1)
  p=assert(W.apply(p,{kind='nickname',tank=p.tanks[1].id,id=id,value=2}));assert(p.coins==coins+25 and W.validate(p))
 end)
 test('gentle care slows losses without removing simulation',function()
  local p=W.new(1000);local f=p.creatures[1];f.health=80;f.stress=90;f.satiety=0
  local classic=W.copy(p);classic.preferences.gentle=false
  W.step(p,60,false);W.step(classic,60,false)
  assert(p.creatures[1].health>classic.creatures[1].health and p.creatures[1].health<80)
  assert(p.tanks[1].water.ammonia==classic.tanks[1].water.ammonia)
  assert(W.validate(p) and W.validate(classic))
 end)
 test('optional v05 fields accept old profiles and reject corrupt values',function()
  local p=W.new(1000);p.preferences.gentle=nil;assert(W.validate(p))
  p.preferences.gentle='yes';assert(not W.validate(p));p.preferences.gentle=true
  p.creatures[1].affection=101;assert(not W.validate(p));p.creatures[1].affection=0
  p.creatures[1].nickname=0;assert(not W.validate(p))
 end)
 test('seven game-day soak preserves profile invariants',function()
  local p=W.new(1000)
  for i=1,7*24*60 do
   W.step(p,60,false)
   if i%60==0 then assert(W.validate(p),'invalid at minute '..i) end
  end
  assert(#p.creatures<=W.MaxCreatures and #(p.clutches or {})<=64 and p.coins>=0)
 end)
 print('TOTAL '..passed..' tests passed');return passed
end
