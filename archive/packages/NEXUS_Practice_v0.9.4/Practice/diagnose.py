"""Preflight; no screenshots, clicks, names or account identifiers."""
import Quartz as q
from nexus_mac import read_local
for name in ['CGEventPostToPid','CGEventCreateMouseEvent','CGEventSourceKeyState',
             'CGPreflightScreenCaptureAccess','CGPreflightPostEventAccess','CGPreflightListenEventAccess']:
    obj=getattr(q,name,None)
    print(name, '미지원' if not obj else obj() if name.startswith('CGPreflight') else '확인')
try:
    data=read_local()
    print('경기 모드',data['gameData']['gameMode'],'지도',data['gameData']['mapNumber'])
    print('참가자 수',len(data['allPlayers']),'사람 수',sum(p.get('isBot') is False for p in data['allPlayers']))
except Exception as e: print('경기 정보 없음',type(e).__name__)
