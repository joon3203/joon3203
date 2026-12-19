-- Presentation rules shared by help cards and the server. No client-set prices.
local E={}
E.Names={{'Mochi','모찌'},{'Pip','삐삐'},{'Bubble','뽀글이'},{'Sunny','햇살이'},{'Nori','노리'},{'Bean','콩이'},{'Peach','복숭아'},{'Ruby','루비'},{'Coco','코코'},{'Dottie','땡땡이'},{'Mint','민트'},{'Pebble','조약돌'}}
E.Plants={
 buce={'Little jewel leaves','작고 반짝이는 잎','Attach to wood or rock','유목이나 돌 가까이에 붙여요'},
 anubias={'Round, broad leaves','동글동글 넓은 잎','Easy · attach to hardscape','쉬움 · 유목이나 돌에 활착'},
 moss={'A fluffy green cushion','폭신한 초록 쿠션','Attach to wood or rock','유목이나 돌에 붙여요'},
 crypt={'Wavy bronze leaves','물결치는 갈색 잎','Rooted · medium height','바닥에 심는 중간 키 수초'},
 rotala={'Pink leafy stems','분홍 잎이 달린 줄기','Tall · likes bright light','키가 큼 · 밝은 조명을 좋아해요'},
 monte={'Tiny round carpet','작은 동그란 잎 카펫','Short · likes light and CO₂','낮게 자람 · 빛과 CO₂ 필요'},
 hairgrass={'A little grassy tuft','작은 풀숲','Short · root in substrate','바닥에 심는 낮은 풀'},
 vallis={'Long ribbon leaves','길쭉한 리본 잎','Tall · easy background plant','키가 큼 · 쉬운 배경 수초'},
}
function E.nickname(f,ko,fallback)
 local n=f.nickname and E.Names[f.nickname]
 return n and n[ko and 2 or 1] or fallback
end
function E.plan(profile,tank)
 local w=tank.water;local total,count,health=0,0,0
 for _,f in ipairs(profile.creatures) do if f.tank==tank.id and not f.recovery then total=total+f.satiety;health=health+f.health;count=count+1 end end
 local satiety=count>0 and total/count or 1
 local avgHealth=count>0 and health/count or 100
 local risky=w.ammonia>=.25 or w.nitrite>=.3 or w.oxygen<=4
 local algae=math.max(w.greenSpot,w.filament,w.diatom)
 local result={satiety=satiety,health=avgHealth,count=count,water=risky and 'attention' or 'good'}
 if risky then
  result.title={'A little fresh water will help','새 물을 조금 넣어주세요'};result.action={kind='waterChange',ratio=.25};result.cost=12
 elseif satiety<.55 then
  result.title={'Your friends are ready for a snack','친구들이 간식을 기다려요'};result.action={kind='feed',x=480};result.cost=2
 elseif algae>.6 and tank.equipment.scraper then
  result.title={'Let’s wipe the glass','유리면을 닦아볼까요'};result.action={kind='clean'};result.cost=5
 else result.title={'Everyone is settling in nicely','친구들이 편안하게 지내고 있어요'};result.cost=0 end
 return result
end
function E.goal(profile)
 if not profile.quests.feed then return {en='1 / 3 · Give your friends a snack',ko='1 / 3 · 친구들에게 간식 주기',page='feed'} end
 if not profile.quests.nickname then return {en='2 / 3 · Pick a friend and give it a name',ko='2 / 3 · 친구 한 마리에게 이름 지어주기',page='stock'} end
 if not profile.quests.plant then return {en='3 / 3 · Add a plant you like',ko='3 / 3 · 마음에 드는 수초 심기',page='shop',category='Plants'} end
 return {en='Your little aquarium is coming to life',ko='나만의 작은 수족관이 완성되고 있어요',page='plants',complete=true}
end
return E
