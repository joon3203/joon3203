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
 profile=W.new(1000);sim=Sim.new(10);Sim.sync(sim,W.creatures(profile,profile.tanks[1].id),profile.tanks[1])
 StartClient();SendSnapshot(profile,Sim.snapshot(sim),0);Services.RunService.RenderStepped:Fire(.4)
 for _,open in ipairs({true,false}) do
  local m=L.measure(VIEW_WIDTH,VIEW_HEIGHT,open)
  assert(m.panelWidth<=VIEW_WIDTH-24 and m.zoom>0)
  local x,y=L.toWorld(m.worldX+480*m.zoom,m.worldY+250*m.zoom,m.worldX,m.worldY,m.zoom)
  assert(math.abs(x-480)<.001 and math.abs(y-250)<.001)
 end
 assert(ClickText('Shop'));assert(ClickText('85 Coins'))
 assert(LAST_COMMAND.kind=='buyFish' and LAST_COMMAND.item=='guppy')
 profile=assert(W.apply(profile,LAST_COMMAND));assert(#profile.creatures==15 and profile.coins==2315)
 Sim.sync(sim,W.creatures(profile,profile.tanks[1].id),profile.tanks[1]);SendSnapshot(profile,Sim.snapshot(sim),LAST_COMMAND.seq)
 assert(ClickText('Livestock'));local before=profile.coins
 LAST_COMMAND=nil;assert(ClickText('Sell'));assert(LAST_COMMAND==nil and profile.coins==before)
 assert(ClickText('Confirm sale for Coins'));assert(LAST_COMMAND.kind=='sellFish')
 profile=assert(W.apply(profile,LAST_COMMAND));assert(#profile.creatures==14)
 Sim.sync(sim,W.creatures(profile,profile.tanks[1].id),profile.tanks[1]);SendSnapshot(profile,Sim.snapshot(sim),LAST_COMMAND.seq)
 assert(ClickText('Breeding'));assert(ClickText('Selected breeder · exclude'));assert(LAST_COMMAND.kind=='selectBreeder' and LAST_COMMAND.value==false)
 assert(ClickText('Equipment'));assert(ClickText('Research upgrades'));assert(ClickText('200 Coins'));assert(LAST_COMMAND.kind=='research')
 for _,title in ipairs({'Shop','Layout','Water','Livestock','Scape','Equipment','Breeding','Settings','Premium'}) do assert(ClickText(title)) end
 ''')
 print(f'PASS {width}x{height}: layout inversion, shop purchase, two-step sale, breeding selection, 9 menus')
print('6 viewport suites passed. These are test-double checks, NOT Studio/mobile engine tests.')
