"""macOS practice adapter. One foreground window, one PID, no global event posting."""
from dataclasses import dataclass
from pathlib import Path
import subprocess, tempfile, time
import cv2
import numpy as np
from policy import Stop

@dataclass(frozen=True)
class Window:
    pid:int
    number:int
    x:float
    y:float
    w:float
    h:float

def coordinates(window,cmd):
    if not (.15<cmd.x<.85 and .15<cmd.y<.77): raise Stop('클릭 범위 오류')
    return window.x+window.w*cmd.x,window.y+window.h*cmd.y

class Mac:
    def __init__(self,armed):
        import Quartz as Q
        from AppKit import NSWorkspace
        self.q=Q
        self.workspace=NSWorkspace.sharedWorkspace()
        if not Q.CGPreflightScreenCaptureAccess():
            Q.CGRequestScreenCaptureAccess()
            raise Stop('터미널의 화면 기록 권한을 허용하고 터미널을 다시 여세요.')
        if armed:
            if not Q.CGPreflightPostEventAccess():
                Q.CGRequestPostEventAccess()
                raise Stop('터미널의 손쉬운 사용 권한을 확인한 뒤 다시 시작하세요.')
            if not Q.CGPreflightListenEventAccess():
                Q.CGRequestListenEventAccess()
                raise Stop('Esc 중지 감지를 위한 터미널 입력 모니터링 권한을 확인하세요.')
        self.armed=armed
        self.window=self.find()
    def find(self):
        q=self.q
        app=self.workspace.frontmostApplication()
        if not app: raise Stop('활성 앱이 없습니다.')
        pid=app.processIdentifier()
        name=str(app.localizedName()).replace(' ','').lower()
        exe=str(app.executableURL().lastPathComponent()).replace(' ','').lower()
        if not ({name,exe}&{'leagueoflegends','leagueoflegends(game)','리그오브레전드'}):
            raise Stop('실제 롤 경기 창이 전면에 있어야 합니다.')
        wins=q.CGWindowListCopyWindowInfo(q.kCGWindowListOptionOnScreenOnly|q.kCGWindowListExcludeDesktopElements,0)
        for d in wins or []:
            if d.get('kCGWindowLayer')!=0: continue
            b=d['kCGWindowBounds']
            if b['Width']<100 or b['Height']<80: continue
            if d['kCGWindowOwnerPID']!=pid or b['Width']<800 or b['Height']<450:
                raise Stop('경기 창이 가려졌거나 창 크기가 너무 작습니다.')
            return Window(pid,d['kCGWindowNumber'],b['X'],b['Y'],b['Width'],b['Height'])
        raise Stop('게임 창을 찾지 못했습니다.')
    def guard(self):
        q=self.q
        if self.armed and q.CGEventSourceKeyState(q.kCGEventSourceStateCombinedSessionState,53):
            raise Stop('Esc 중지')
        if self.find()!=self.window: raise Stop('게임 창 이동 또는 전환')
    def capture(self):
        self.guard()
        # A private temporary PNG is removed immediately after reading.
        with tempfile.TemporaryDirectory(prefix='nexus-window-') as tmp:
            f=Path(tmp)/'frame.png'
            subprocess.run(['/usr/sbin/screencapture','-x','-o','-l',str(self.window.number),'-t','png',str(f)],check=True,timeout=2)
            im=cv2.imread(str(f))
        if im is None or im.shape[1]<800 or im.shape[0]<450 or im.std()<5:
            raise Stop('검거나 읽을 수 없는 화면')
        if abs((im.shape[1]/im.shape[0])/(self.window.w/self.window.h)-1)>.03:
            raise Stop('창과 이미지의 비율 불일치')
        return im
    def click(self,cmd):
        if not self.armed: raise Stop('관찰 모드')
        q=self.q
        p=coordinates(self.window,cmd)
        def event(t,button):
            v=q.CGEventCreateMouseEvent(None,t,p,button)
            if not v: raise Stop('마우스 이벤트 생성 실패')
            q.CGEventSetFlags(v,0)
            return v
        motion=event(q.kCGEventMouseMoved,q.kCGMouseButtonLeft)
        down=event(q.kCGEventRightMouseDown,q.kCGMouseButtonRight)
        up=event(q.kCGEventRightMouseUp,q.kCGMouseButtonRight)
        self.guard()
        q.CGEventPostToPid(self.window.pid,motion)
        time.sleep(.015)
        self.guard()
        try:
            q.CGEventPostToPid(self.window.pid,down)
            time.sleep(.03)
        finally:
            q.CGEventPostToPid(self.window.pid,up)
