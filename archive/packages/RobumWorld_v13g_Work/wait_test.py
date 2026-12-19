from pathlib import Path
import subprocess
a=Path('src/Server/Rides/RideService.luau').read_text()
f=a[a.index('local function eta('):a.index('-- 패스트 레인 앞으로')].replace(': RideState','').replace(': number','')
test='''local function now() return 100 end
local function riderCount(r) return r.taken end
'''+f+'''
local r={def={BoardSeconds=12},duration=66,seatCount=24,phase="Idle",taken=0}
assert(eta(r,1)==12 and eta(r,24)==12 and eta(r,25)==96)
r.restUntil=104
assert(eta(r,1)==16)
r.phase="Running"; r.runEnd=110
assert(eta(r,1)==28 and eta(r,25)==112)
r.phase="Boarding";r.boardEnd=105;r.taken=23
assert(eta(r,1)==5 and eta(r,2)==89 and eta(r,25)==89 and eta(r,26)==173)
print("ETA 10 OK")
'''
Path('wait_test.lua').write_text(test)
subprocess.run(['texlua','wait_test.lua'],check=True)
