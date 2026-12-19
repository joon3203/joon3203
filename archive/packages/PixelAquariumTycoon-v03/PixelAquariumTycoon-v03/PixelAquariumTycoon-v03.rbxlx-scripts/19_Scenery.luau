local Pixel=require(script.Parent.PixelRenderer)
local C=require(game:GetService("ReplicatedStorage").Aquarium.Catalog)
local R=Pixel.rect
local S={}
function S.build(parent,tank)
    local rng=Random.new(1743)
    local root=R(parent,0,0,960,540,"081e27",1)
    for i=0,31 do local t=i/31;R(root,0,76+i*13,960,14,Color3.fromRGB(18-8*t,64-30*t,68-28*t),2) end
    for i=1,7 do R(root,60+i*125,78,28,342,"a9ead0",3,0.98);R(root,70+i*125,78,7,305,"c5f1c2",3,0.97) end
    local plants={}
    -- A quiet distant silhouette gives depth without representing placed inventory.
    for i=1,22 do
        local x=rng:NextInteger(10,950);local h=rng:NextInteger(40,190)
        R(root,x,458-h,2,h,"19423e",4)
        for j=1,math.floor(h/24) do R(root,x-6,458-j*24,8,2,"1c4941",4) end
    end
    local substrate=C.Substrates[tank.substrate]
    R(root,0,459,960,36,substrate.color,8)
    for _=1,400 do R(root,rng:NextInteger(0,958),rng:NextInteger(459,493),rng:NextInteger(2,5),2,Color3.fromHex(substrate.color):Lerp(Color3.fromRGB(153,164,128),rng:NextNumber(0.05,0.5)),9) end
    local function rock(x,y,w,h,color)
        for row=0,math.floor(h/5) do
            local inset=math.floor((1-row/math.max(1,h/5))*w*0.35/4)*4
            R(root,x+inset,y+row*5,w-inset*2,5,color,6)
            if row%3==0 then R(root,x+inset+4,y+row*5,math.max(2,(w-inset*2)*0.25),2,"708378",7) end
        end
    end
    for _,o in ipairs(tank.decor) do
        local x,y=o.x*960,o.y*440+50
        if o.kind=="wood" then
            for i=0,16 do
                R(root,x-65+i*7,y-i*3,23,12,"3b332e",7)
                R(root,x-62+i*7,y-i*3,18,3,"876a50",8)
                if i>8 then R(root,x-60+i*7,y-i*3-(i-8)*4,6,22,"5b4737",7) end
            end
        elseif o.kind=="hide" then rock(x-35,y-36,70,36,"52665c");R(root,x-12,y-18,24,19,"102e30",8)
        elseif o.kind=="background" then R(root,0,76,960,380,"102536",3,0.5)
        else rock(x-40,y-50,80,50,o.kind=="lava" and "62514d" or (o.kind=="dragon" and "827353" or "465c58")) end
    end
    for _,o in ipairs(tank.plants) do
        local x=o.x*960;local base=o.y*440+50
        local group=R(root,x,base,1,1,"ffffff",11,1)
        local tint=o.kind=="rotala" and {"5e4545","a96c63","db9c7b"} or {"275e48","58945e","99c17e"}
        local height=(o.kind=="vallis" and 175 or o.kind=="rotala" and 140 or o.kind=="moss" and 35 or 70)*(0.5+o.growth*0.5)
        local short=o.kind=="hairgrass" or o.kind=="monte"
        if short then height=30*(0.5+o.growth*0.5) end
        for stem=1,5 do
            local h=height*(0.65+stem%3*0.13);local sx=(stem-3)*9
            for yy=0,h,6 do
                local bend=math.floor(math.sin(yy*0.025+stem)*6)
                R(group,sx+bend,-yy,2,7,tint[1],11)
                if yy>5 then
                    local width=math.max(3,math.floor(7+math.sin(yy*0.15+stem)*4))
                    local side=math.floor(yy/6)%2==0 and 1 or -1
                    local xx=sx+bend+(side==1 and 1 or -width)
                    R(group,xx,-yy,width,4,tint[2],11)
                    R(group,xx+1,-yy-2,math.max(2,width-2),2,tint[3],11)
                end
            end
        end
        table.insert(plants,{root=group,x=x,base=base,phase=o.x*13})
    end
    R(root,0,76,960,2,"a5dbc4",17,0.4)
    R(root,8,82,2,402,"b3e1d0",17,0.78);R(root,949,82,3,402,"b3e1d0",17,0.84)
    local surface={};for i=1,19 do table.insert(surface,R(root,(i-1)*53,79,30,2,"b6e5c5",17,0.65)) end
    local bubbles={};for i=1,12 do table.insert(bubbles,{root=R(root,0,0,3,5,"bdebd9",14,0.55),phase=i/12}) end
    local algae={greenSpot={},filament={},diatom={}}
    for kind,list in pairs(algae) do
        for _=1,20 do
            local x,y=rng:NextInteger(15,945),rng:NextInteger(150,470)
            local o=R(root,x,y,kind=="filament" and 2 or 4,kind=="filament" and 24 or 3,kind=="diatom" and "947448" or "72954d",16,0.4)
            o.Visible=false;table.insert(list,o)
        end
    end
    return {root=root,plants=plants,surface=surface,bubbles=bubbles,algae=algae,
        haze=R(root,0,76,960,420,"81966c",18,1),night=R(root,0,76,960,420,"071833",18,1)}
end
function S.water(scene,t)
    scene.night.BackgroundTransparency=1-(1-t.light)*0.65
    scene.haze.BackgroundTransparency=1-math.min(0.5,t.water.turbidity*0.5)
    for kind,list in pairs(scene.algae) do for i,o in ipairs(list) do o.Visible=i<=math.floor(t.water[kind]*20) end end
end
function S.animate(scene,time,reduced)
    for _,p in ipairs(scene.plants) do p.root.Position=UDim2.fromOffset(p.x+(reduced and 0 or math.floor(math.sin(time+p.phase)*2)),p.base) end
    for i,b in ipairs(scene.bubbles) do b.root.Position=UDim2.fromOffset(906+math.floor(math.sin(time+i)*7),452-((time*0.065+b.phase)%1)*369) end
    for i,l in ipairs(scene.surface) do l.Position=UDim2.fromOffset((i-1)*53+math.floor(math.sin(time+i)*5),79+math.floor(math.sin(time*1.4+i)*2)) end
end
return S
