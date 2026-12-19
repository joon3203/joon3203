-- All numerical husbandry bands below are GAME BALANCE PROFILES, not care advice.
local C = {Species={}, Plants={}, Equipment={}, Substrates={}, Decor={}}
local function species(id,en,ko,latin,sprite,behavior,price,size,temp,ph,gh,kh,breed,days,rare)
    C.Species[id]={id=id,name=en,ko=ko,scientific=latin,sprite=sprite,behavior=behavior,price=price,
        sell=math.floor(price*0.55),adultCm=size,temp=temp,ph=ph,gh=gh,kh=kh,breeding=breed,
        matureHours=days*24,broodHours=breed=="livebearer" and 20 or 16,rarity=rare or 1,
        lifespanHours=12000,diet=behavior=="graze" and "biofilm + sinking feed" or "omnivore feed",
        load=size*0.06,minGroup=behavior=="school" and 6 or 1,speed=behavior=="graze" and 13 or (behavior=="bottom" and 20 or 36),
        minY=behavior=="graze" and 418 or (behavior=="bottom" and 400 or 120),
        maxY=behavior=="graze" and 451 or (behavior=="bottom" and 444 or 370),size=1.5,count=0}
end
species("guppy","Guppy","구피","Poecilia reticulata","guppy","cruise",85,5,{23,27},{6.8,7.8},{6,16},{3,10},"livebearer",2)
species("neon","Neon tetra","네온테트라","Paracheirodon innesi","neon","school",65,3.5,{22,26},{6,7.4},{2,10},{1,6},"eggs",2)
species("cardinal","Cardinal tetra","카디널테트라","Paracheirodon axelrodi","neon","school",90,4,{24,28},{5.8,7},{2,8},{1,5},"eggs",3)
species("betta","Betta","베타","Betta splendens","betta","territorial",180,6,{24,28},{6.3,7.5},{3,12},{2,8},"nest",3)
species("cory","Corydoras","코리도라스","Corydoras sp.","cory","bottom",120,6,{22,27},{6.2,7.5},{3,12},{2,8},"eggs",3)
species("ancistrus","Bristlenose","안시스트루스","Ancistrus sp.","pleco","surface",220,12,{23,27},{6.2,7.6},{4,14},{2,8},"cave",4)
species("oto","Otocinclus","오토싱클루스","Otocinclus sp.","pleco","surface",110,4,{22,26},{6.2,7.4},{3,10},{2,6},"eggs",3)
species("rasbora","Harlequin rasbora","라스보라","Trigonostigma heteromorpha","rasbora","school",80,4.5,{23,27},{6,7.4},{3,10},{2,6},"eggs",2)
species("angel","Angelfish","엔젤피시","Pterophyllum scalare","angel","cruise",240,15,{25,28},{6,7.4},{3,12},{2,6},"eggs",5)
species("discus","Discus","디스커스","Symphysodon sp.","discus","cruise",480,18,{27,30},{6,7},{2,8},{1,5},"eggs",6,3)
species("cherry","Cherry shrimp","체리새우","Neocaridina davidi","crs","graze",45,2.5,{21,26},{6.5,7.8},{5,14},{2,8},"brooder",2)
species("blue","Blue dream","블루드림","Neocaridina davidi (blue)","crs","graze",80,2.5,{21,26},{6.5,7.8},{5,14},{2,8},"brooder",2,2)
species("yellow","Yellow shrimp","옐로우새우","Neocaridina davidi (yellow)","crs","graze",75,2.5,{21,26},{6.5,7.8},{5,14},{2,8},"brooder",2,2)
species("crs","Crystal red shrimp","CRS","Caridina logemanni (red line)","crs","graze",140,2.5,{21,25},{5.8,6.8},{4,7},{0,3},"brooder",3,3)
species("cbs","Crystal black shrimp","CBS","Caridina logemanni (black line)","crs","graze",140,2.5,{21,25},{5.8,6.8},{4,7},{0,3},"brooder",3,3)
species("amano","Amano shrimp","야마토새우","Caridina multidentata","crs","graze",100,5,{21,27},{6.3,7.7},{4,14},{2,8},"brackish_larvae",3)
C.Species.neon.size=1.25; C.Species.angel.size=2; C.Species.discus.size=2
C.Species.ancistrus.eats={diatom=0.09,greenSpot=0.02}
C.Species.oto.eats={diatom=0.12}
C.Species.amano.eats={filament=0.11,diatom=0.03}
C.Species.crs.eats={diatom=0.015}; C.Species.cbs.eats={diatom=0.015}
C.Species.cherry.eats={diatom=0.02}
C.Species.blue.tint={r="3d78bb",w="71bfe0",d="204f86"}
C.Species.yellow.tint={r="d9b637",w="f4e391",d="a78021"}
C.Species.cherry.tint={w="e77c72",r="d54b50"}
C.Species.cbs.tint={r="283947",d="162731"}
C.Species.amano.tint={r="8a9d92",w="cbd6b3",d="5b726d"}
C.Species.cardinal.tint={b="d95062",s="568eab"}
local function plant(id,en,ko,price,light,co2,attach,prop)
    C.Plants[id]={id=id,name=en,ko=ko,price=price,light=light,co2=co2,attach=attach,propagation=prop,growth=0.025}
end
plant("buce","Bucephalandra","부세파란드라",95,0.35,0.2,true,"rhizome")
plant("anubias","Anubias","아누비아스",70,0.3,0.1,true,"rhizome")
plant("moss","Java moss","자바모스",40,0.3,0.1,true,"fragment")
plant("crypt","Cryptocoryne","크립토코리네",65,0.45,0.2,false,"runner")
plant("rotala","Rotala","로탈라",60,0.7,0.6,false,"cutting")
plant("monte","Monte Carlo","몬테카를로",85,0.75,0.7,false,"runner")
plant("hairgrass","Hairgrass","헤어글라스",55,0.65,0.5,false,"runner")
plant("vallis","Vallisneria","발리스네리아",50,0.5,0.25,false,"runner")
local function equipment(id,en,ko,price,slot,capacity,flow,power,upkeep,safe)
    C.Equipment[id]={id=id,name=en,ko=ko,price=price,slot=slot,capacity=capacity,flow=flow,power=power,upkeep=upkeep,shrimpSafe=safe}
end
equipment("sponge","Sponge filter","스펀지 여과기",110,"filter",140,110,3,0.15,true)
equipment("hob","Hang-on filter","걸이식 여과기",180,"filter",220,360,6,0.3,false)
equipment("canister","Canister filter","외부 여과기",420,"filter",650,800,14,0.6,false)
equipment("internal","Internal filter","내부 여과기",160,"filter",180,260,7,0.3,false)
equipment("undergravel","Undergravel filter","저면 여과기",200,"filter",320,240,6,0.25,true)
equipment("heater","Heater","히터",100,"heater",400,0,50,0.2,true)
equipment("fan","Cooling fan","냉각팬",90,"fan",250,0,5,0.15,true)
equipment("led","LED lighting","LED 조명",120,"light",400,0,12,0.3,true)
equipment("co2","CO2 diffuser","CO₂ 공급기",230,"co2",350,0,3,0.3,true)
equipment("air","Air pump","에어펌프",75,"air",350,0,3,0.1,true)
equipment("feeder","Auto feeder","자동 급여기",250,"feeder",350,0,2,0.2,true)
equipment("test","Test kit","수질 테스트 키트",40,"test",0,0,0,0,true)
equipment("scraper","Glass scraper","스크래퍼",35,"scraper",0,0,0,0,true)
equipment("siphon","Siphon","사이펀",55,"siphon",0,0,0,0,true)
for _,d in ipairs({{"black","Black sand","흑사",50,"333d3b"},{"white","White sand","백사",50,"bcc0a0"},{"sand","Natural sand","모래",35,"a9986c"},{"nutrient","Nutrient soil","영양계 소일",90,"514438"},{"buffer","Buffering soil","흡착계 소일",100,"33332f"},{"gravel","Gravel","자갈",40,"6e7771"}}) do
    C.Substrates[d[1]]={id=d[1],name=d[2],ko=d[3],price=d[4],color=d[5]}
end
for _,d in ipairs({{"wood","Driftwood","유목",70},{"seiryu","Seiryu stone","청룡석",65},{"lava","Lava rock","용암석",45},{"dragon","Dragon stone","드래곤스톤",60},{"hide","Breeding cave","은신처",85},{"background","Dark background","배경지",30}}) do
    C.Decor[d[1]]={id=d[1],name=d[2],ko=d[3],price=d[4]}
end
C.Order={Species={"guppy","neon","cardinal","betta","cory","ancistrus","oto","rasbora","angel","discus","cherry","blue","yellow","crs","cbs","amano"},Plants={"buce","anubias","moss","crypt","rotala","monte","hairgrass","vallis"},Equipment={"sponge","hob","canister","internal","undergravel","heater","fan","led","co2","air","feeder","test","scraper","siphon"},Substrates={"black","white","sand","nutrient","buffer","gravel"},Decor={"wood","seiryu","lava","dragon","hide","background"}}
-- Slightly larger companions make expressions readable at normal zoom.
for _,d in pairs(C.Species) do d.size=d.size*1.2 end
return C
