import os, queue, threading
import rumps
from jupiter import execute, HELP

class Jupiter(rumps.App):
    def __init__(self):
        super().__init__('JUPITER',title='♃  JUPITER',quit_button='종료')
        self.results=queue.Queue()
        self.busy=False
        self.menu=[rumps.MenuItem(key,callback=self.start)
                   for key in ('명령 입력','기억 목록','유튜브 열어','도움말')]
        self.poll=rumps.Timer(self.finish,0.3)
        self.poll.start()

    def start(self,sender):
        if self.busy: return
        s=sender.title
        if s=='명령 입력':
            reply=rumps.Window(title='JUPITER',message='예시   기억 오늘의 목표   /   AI 질문   /   유튜브 열어',
                               ok='실행',cancel='취소',dimensions=(400,60)).run()
            if not reply.clicked: return
            s=reply.text.strip()
        self.busy=True
        self.title='♃  처리 중'
        threading.Thread(target=lambda:self.results.put(execute(s)),daemon=True).start()

    def finish(self,timer):
        try: message=self.results.get_nowait()
        except queue.Empty: return
        self.busy=False
        self.title='♃  JUPITER'
        rumps.Window(title='JUPITER',message='결과',default_text=message,
                     ok='닫기',dimensions=(460,230)).run()

if __name__=='__main__':
    os.umask(0o077)
    Jupiter().run()
