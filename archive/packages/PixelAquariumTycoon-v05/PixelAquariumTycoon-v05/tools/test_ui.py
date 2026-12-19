"""Actual responsive client callbacks under minimal GUI/service test doubles."""
from pathlib import Path
from lupa import LuaRuntime
r=Path(__file__).resolve().parents[1]
for width,height in [(390,844),(844,390),(768,1024),(1440,900),(1920,1080),(320,568)]:
 lua=LuaRuntime(unpack_returned_tuples=True);g=lua.globals()
 g.VIEW_WIDTH=width;g.VIEW_HEIGHT=height
 sources={p.stem:p.read_text() for p in (r/'src').rglob('*.luau')};sources['Main']=sources['Main.client']
 g.SOURCE=lambda k:sources[k];g.JSON_ENCODE=lambda v:'stable-test-scene'
 lua.execute((r/'tools/mock_roblox.luau').read_text())
 lua.execute('''
 W=require(Services.ReplicatedStorage.Aquarium.World)
 Sim=require(Services.ReplicatedStorage.Aquarium.Simulation)
 L=require(Services.ReplicatedStorage.Aquarium.Layout)
 E=require(Services.ReplicatedStorage.Aquarium.Experience)
 profile=W.new(1000);sim=Sim.new(10);Sim.sync(sim,W.creatures(profile,profile.tanks[1].id),profile.tanks[1])
 local advice=W.copy(profile);for _,f in ipairs(advice.creatures) do f.satiety=.1 end
 assert(E.plan(advice,advice.tanks[1]).action.kind=='feed')
 advice.tanks[1].water.ammonia=1;assert(E.plan(advice,advice.tanks[1]).action.kind=='waterChange')
 StartClient();SendSnapshot(profile,Sim.snapshot(sim),0);Services.RunService.RenderStepped:Fire(.4)
 for _,open in ipairs({true,false}) do
  local m=L.measure(VIEW_WIDTH,VIEW_HEIGHT,open)
  assert(m.panelWidth<=VIEW_WIDTH-24 and m.zoom>0)
  local x,y=L.toWorld(m.worldX+480*m.zoom,m.worldY+250*m.zoom,m.worldX,m.worldY,m.zoom)
  assert(math.abs(x-480)<.001 and math.abs(y-250)<.001)
 end

 assert(ClickText('Shop'));assert(ClickText('Welcome home · 85 Coins'))
 assert(LAST_COMMAND.kind=='buyFish' and LAST_COMMAND.item=='guppy')
 profile=assert(W.apply(profile,LAST_COMMAND));assert(#profile.creatures==15 and profile.coins==2315)
 Sim.sync(sim,W.creatures(profile,profile.tanks[1].id),profile.tanks[1]);SendSnapshot(profile,Sim.snapshot(sim),LAST_COMMAND.seq)
 assert(ClickText('Friends'));local before=profile.coins
 LAST_COMMAND=nil;assert(ClickText('Sell'));assert(LAST_COMMAND==nil and profile.coins==before)
 assert(ClickText('Confirm sale for Coins'));assert(LAST_COMMAND.kind=='sellFish')
 profile=assert(W.apply(profile,LAST_COMMAND));assert(#profile.creatures==14)
 Sim.sync(sim,W.creatures(profile,profile.tanks[1].id),profile.tanks[1]);SendSnapshot(profile,Sim.snapshot(sim),LAST_COMMAND.seq)
 assert(ClickText('More'));assert(ClickText('Breeding journal'));assert(ClickText('Selected breeder · exclude'));assert(LAST_COMMAND.kind=='selectBreeder')
 assert(ClickText('More'));assert(ClickText('Equipment & research'));assert(ClickText('Research upgrades'));assert(ClickText('200 Coins'));assert(LAST_COMMAND.kind=='research')
 for _,title in ipairs({'Arrange tanks','Breeding journal','Equipment & research','Settings','Premium'}) do assert(ClickText('More'));assert(ClickText(title)) end
 assert(ClickText('Care'));assert(ClickText('Advanced water details'))
 assert(ClickText('Decorate'));assert(ClickText('Find / move this one'))
 assert(ClickText('Move this one'))
 LAST_COMMAND=nil;TapWorld(720,350);assert(LAST_COMMAND==nil)
 assert(ClickText('Cancel'));assert(LAST_COMMAND==nil)
 assert(ClickText('Decorate'));assert(ClickText('Find / move this one'));assert(ClickText('Move this one'))
 TapWorld(700,400);assert(ClickText('Place here'));assert(LAST_COMMAND.kind=='moveObject')
 local pending=LAST_COMMAND;assert(ClickText('Placing…'));assert(LAST_COMMAND==pending)
 assert(ClickText('Cancel'))
 -- Explicit feed tool, ordinary inspection never spends coins.
 LAST_COMMAND=nil;TapWorld(850,100);assert(LAST_COMMAND==nil)
 assert(ClickText('Snack'));TapWorld(500,120);assert(LAST_COMMAND.kind=='feed')
 assert(ClickText('Shop'));assert(ClickText('Plants'))
 LAST_COMMAND=nil;assert(ClickText('Try it in the tank · 95 Coins'))
 TapWorld(900,150);assert(ClickText('Choose another spot'));assert(LAST_COMMAND==nil)
 assert(ClickText('Cancel'));assert(LAST_COMMAND==nil)
 -- Drag a rooted plant: stage only, then explicitly confirm.
 local plant=profile.tanks[1].plants[1]
 FindNode('AquariumTouch').InputBegan:Fire(WorldInput(plant.x*960,410))
 Services.UserInputService.InputChanged:Fire(WorldInput(plant.x*960+60,410,Enum.UserInputType.MouseMovement))
 Services.UserInputService.InputEnded:Fire(WorldInput(plant.x*960+60,410))
 assert(LAST_COMMAND==nil);assert(ClickText('Place here'));assert(LAST_COMMAND.kind=='moveObject' and LAST_COMMAND.y==.9)
 assert(W.apply(profile,LAST_COMMAND))
 assert(ClickText('Cancel'));assert(ClickText('Friends'));assert(ClickText('Details / lineage'));assert(ClickText('Choose a nickname'));assert(ClickText('Mochi'))
 assert(LAST_COMMAND.kind=='nickname' and LAST_COMMAND.value==1)
  ''')
 print(f'PASS {width}x{height}: navigation, purchase/sale, nickname, explicit feeding, staging/cancel/confirm, invalid attachment, drag')
print('6 viewport suites passed. These are test-double checks, NOT Studio/mobile engine tests.')
