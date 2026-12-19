-- Fictional selection model, not a claim about Caridina genetics.
-- The RNG state lives in the saved profile and is only advanced by server simulation.
local G={}
function G.roll(profile)
 profile.geneticSeed=profile.geneticSeed or math.max(1,(profile.serial*7919+math.floor(profile.lastSeen))%2147483647)
 profile.geneticSeed=(profile.geneticSeed*16807)%2147483647
 return profile.geneticSeed/2147483647
end
function G.child(profile,mother,father)
 father=father or mother
 local variation=(G.roll(profile)-.5)*.16
 local color=math.clamp((mother.color+father.color)/2+variation,0,1)
 local pattern=G.roll(profile)<.5 and mother.pattern or father.pattern
 return {color=color,pattern=pattern,grade=color>=.85 and 3 or color>=.7 and 2 or 1,
  generation=math.max(mother.generation,father.generation)+1}
end
return G
