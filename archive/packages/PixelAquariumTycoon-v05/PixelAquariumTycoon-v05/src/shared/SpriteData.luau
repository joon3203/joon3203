-- Original, hand-authored pixel silhouettes. Dots are transparent.
-- All sprites face right. PixelRenderer mirrors spans without recreating objects.
local Data = {
    palette = {
        o = "172f43", s = "427c8c", b = "65bac0", h = "e5eed4", e = "091f2d",
        c = "47d8df", t = "2497bd", r = "d74f55", p = "f79070", y = "eed28c",
        w = "f8f0d8", d = "963f52", g = "376f69",
    },
    guppy = {
        "................................",
        "................yy..............",
        "..rrp..........yppys............",
        ".rdrrp........spppbbs...........",
        ".rprrdp......sbbbbbbbhss.........",
        "..rrrppp....sbbhhhhhhhbbss.......",
        "..drrrppp..sbbhhhhhhhhebbbs......",
        ".rrprrrpppsbbhhhhhhhhhebhs.......",
        ".rprdrppppsbbyyhhhhhhbbbbs.......",
        "..rrrppp...sbyyhhbbbbsso........",
        "..drppp.....ssbbbbsso...........",
        ".rrppp........syps..............",
        ".drrp..........yps..............",
        "..rp............ps..............",
        "................................",
        "................................",
    },
    neon = {
        "................................",
        "................................",
        "................ss..............",
        "...............sbbss............",
        "..ss.........ssbbbbbbss.........",
        "..sbss.....sbbbbbbbbbbhss.......",
        "...sbbsssscccccccccccccehs......",
        "....sccccccccccccccccccehbs.....",
        "...sbbssstrrrrrrrrrrrrbbbs......",
        "..sbss....srrrrrrrrrrbbss.......",
        "..ss........srrrdsssss..........",
        "..............sss...............",
        "................................",
        "................................",
        "................................",
        "................................",
    },
    crs = {
        "................................",
        "..........................w.....",
        ".......................www......",
        ".....................ww.........",
        "...........rrwwrrwwre.....www...",
        ".........rrrwwwrrwwwrrwwww......",
        ".......drrrwwwrrwwwrrrw.........",
        "......drrrwwwrrwwwrrrww.........",
        ".....drrrwwwrrwwwrrrww..........",
        "...rrdrrwwrrrwwwrrrww...........",
        "..wrwddrrrddrrrrrrwpw...........",
        "..wrr...d...p..p..p.p...........",
        ".......p...p..p..p...p..........",
        "......p...p..p..p.....p.........",
        "................................",
        "................................",
    },
}

Data.betta = {
    ".............rrrrr..............",
    ".........rrrrpppprr.............",
    "..rrrrr.rrppppppprr.............",
    ".rprprrrrrrrbbbbbbss............",
    "rrppprrrrrsbbhhhhhhbbss.........",
    "rrprpprrrsbbhhhhhhhebbbs........",
    "rrppprrrrsbbhhhhhhhehbs.........",
    "rrrprpprrsbbyhhhhhhbbbs.........",
    ".rrrrprrrsbbbbbbbsss............",
    "..rrrrrrr.rrrssssrr.............",
    "...rrprr..rrprprrr..............",
    ".....rr...rrrprrr...............",
    "...........rrrr.................",
    "................................",
    "................................",
    "................................",
}

Data.cory = {
    "................................",
    "................ss..............",
    "...............syys.............",
    "..............syyyys............",
    ".........sssssyysssyss..........",
    ".......sshhyyyyyysyyhhss........",
    "......shhyyysssyyyyssyhhs.......",
    "..ss.syyysssyyyysssyyhehhs......",
    "..syssyyyyyysssyyyyyyhehhs......",
    "...sysssyyysssyyysssyyhhs.......",
    "..syss..shhhhhhhhhhhhss.........",
    "..ss.....ssssyysssss..w.w.......",
    "............syys.......w........",
    ".............ss.................",
    "................................",
    "................................",
}

Data.pleco = {
    "................................",
    "...............ssss.............",
    "..............syyys.............",
    ".........sssssyyss..............",
    ".......ssgggggggggss............",
    ".....ssgygggygggygggss..........",
    "..sssgggggggggggggggggss........",
    "..sggggygggygggygggggegss.......",
    "...sggggggggggggggggggggss......",
    "..sggggggggggggggggggggss.......",
    "..sssss..sssyyssggggsss.........",
    "...........syys.sss.............",
    "............ss..................",
    "................................",
    "................................",
    "................................",
}

Data.rasbora = {
    "................................",
    "...............pp...............",
    "..............pyyp..............",
    "..pp........ppyyyypp............",
    "..prpp....ppyyyyyyyyp...........",
    "...prrppppyyyyoooyyyhps.........",
    "....prppyyyyooooooyyehps........",
    "...prrppppyyyooooyyyhps.........",
    "..prpp...ppyyyoooyypp...........",
    "..pp.......ppyyyypp.............",
    ".............pppp...............",
    "................................",
    "................................",
    "................................",
    "................................",
    "................................",
}

Data.angel = {
    ".................s..............",
    "................shs.............",
    "...............shhs.............",
    "..............shohhs............",
    ".............shhohhhs...........",
    "..ss........shhhohhhhs..........",
    "..shss.....shhhhohhhhhss........",
    "...shhssssshhohhohhohehss.......",
    "....shhhhshhhohhohhohehhs.......",
    "...shhss..shhohhohhohhss........",
    "..shss.....shhohhohhhhs.........",
    "..ss........shhohhhhs...........",
    ".............shohhs.............",
    "..............shhs..s...........",
    "...............ss...s...........",
    "................s....s..........",
}

Data.discus = {
    ".............pppp...............",
    "...........ppyypypp.............",
    "..........pyyypyypypp...........",
    ".........pyypyypyypyyp..........",
    "........pyypyypyypyypyp.........",
    "..pp...pyypyypyypyypyyp.........",
    "..prpppyypyypyypyypyyehp........",
    "...prppyypyypyypyypyyehp........",
    "...prppyypyypyypyypyypyp........",
    "..prpp.pyypyypyypyypyyp.........",
    "..pp....pyypyypyypyypyp.........",
    ".........pyypyypyypyyp..........",
    "..........pyyypyypypp...........",
    "...........ppyypypp.............",
    ".............pppp...............",
    "................................",
}
-- v05 cozy art direction. Rounded expressive eyes and warm accents remain true pixels.
Data.palette.b="9cd9cc";Data.palette.h="fff1c9";Data.palette.r="ee8d87"
Data.palette.p="f4b28c";Data.palette.c="65d9e3";Data.palette.w="fff7df"
Data.palette.e="243f4b";Data.palette.q="fffdf2";Data.palette.l="efa4a0"
local eyes={guppy={22,6},neon={23,6},crs={20,4},betta={19,5},cory={22,7},pleco={21,7},rasbora={20,6},angel={21,7},discus={21,6}}
for id,eye in pairs(eyes) do
    local rows=Data[id];local pixels={}
    for y,row in ipairs(rows) do pixels[y]={};for x=1,32 do pixels[y][x]=row:sub(x,x)~="" and row:sub(x,x) or "." end end
    local ex,ey=eye[1]+1,eye[2]+1
    for dy=-1,1 do for dx=-1,1 do pixels[ey+dy][ex+dx]="e" end end
    pixels[ey-1][ex-1]="q";pixels[ey][ex]="q"
    if id~="crs" then pixels[ey+2][ex-2]="l";pixels[ey+2][ex-1]="l" end
    if ex+3<=32 then pixels[ey+2][ex+3]="e" end
    for y=1,16 do rows[y]=table.concat(pixels[y]) end
end
return Data
