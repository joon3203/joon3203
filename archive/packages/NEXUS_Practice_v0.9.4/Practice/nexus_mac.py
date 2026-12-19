import argparse,http.client,json,ssl,sys,time
from pathlib import Path
from datetime import datetime
import cv2
from policy import Stop,check,same_game,Learner,locate,Confirm
from mac_input import Mac

ROOT=Path(__file__).resolve().parent
def read_local():
    # Self-signed local Live Client endpoint. No redirects, proxy, tokens or remote requests.
    c=http.client.HTTPSConnection('127.0.0.1',2999,timeout=1,context=ssl._create_unverified_context())
    try:
        c.request('GET','/liveclientdata/allgamedata')
        r=c.getresponse()
        if r.status!=200: raise Stop('로컬 경기 정보가 준비되지 않았습니다.')
        return json.loads(r.read(2000000))
    finally: c.close()

def names(path):
    ids=[x.strip() for x in path.read_text(encoding='utf-8-sig').splitlines() if x.strip()]
    if not 2<=len(ids)<=10 or len(set(ids))!=len(ids) or not all('#' in i and all(i.rsplit('#',1)) for i in ids):
        raise Stop('봇을 제외한 본인 포함 2~10명의 Riot ID를 한 줄씩 입력하세요.')
    return frozenset(ids)

def iteration(mac,fetch,ids,prior,model,confirm,offset,armed):
    start=time.monotonic()
    image=mac.capture()
    state=check(fetch(),ids)
    same_game(prior,state)
    reward=model.update(state) if armed else None
    cmd,reason=locate(image,state,model.arm,offset)
    ok=confirm.accept(cmd)
    sent=False
    if ok and armed and state.seconds>prior.seconds:
        if time.monotonic()-start>.8: raise Stop('관측 지연 800ms 초과')
        mac.click(cmd)
        model.events+=1
        sent=True
    row=dict(t=state.seconds,hp=round(state.hp,3),cs=state.cs,arm=model.arm,
             decision=reason,xy=[round(cmd.x,4),round(cmd.y,4)] if cmd else None,
             sent=sent,reward=reward,ms=round(1000*(time.monotonic()-start)))
    return state,row,image

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--roster',type=Path,help='본인을 포함해 동의한 사람들의 Riot ID 파일')
    parser.add_argument('--control',action='store_true')
    parser.add_argument('--seconds',type=int,default=30)
    parser.add_argument('--offset',type=int,default=36)
    parser.add_argument('--preview',action='store_true')
    a=parser.parse_args()
    if not 1<=a.seconds<=600 or not 12<=a.offset<=80: parser.error('seconds 1..600, offset 12..80')
    if a.control and a.preview: parser.error('미리보기와 조작은 분리해서 실행하세요.')
    if sys.platform!='darwin':raise Stop('Mac에서만 실행됩니다.')
    ids=names(a.roster) if a.roster else None
    if a.control:
        print('계정 제재 위험이 있습니다. 동의한 비공개 경기만 사용하세요. Esc 길게 또는 앱 전환으로 중지.')
        if input('비공개 경기와 참가자 동의를 확인했다면 PLAY 입력 > ').strip()!='PLAY':return
    print('7초 안에 경기 창으로 전환하고 카메라를 본인에게 고정하세요.',flush=True)
    time.sleep(7)
    m=Mac(a.control)
    prior=check(read_local(),ids)
    folder=ROOT/'results'
    folder.mkdir(exist_ok=True)
    model=Learner(folder/'policy.json',prior.champion)
    if a.preview:
        (folder/'preview.png').unlink(missing_ok=True)
    confirm=Confirm()
    stamp=datetime.now().strftime('%Y%m%d-%H%M%S')
    deadline=time.monotonic()+a.seconds
    stale=time.monotonic()
    with (folder/(stamp+'.jsonl')).open('w') as log:
        while time.monotonic()<deadline:
            begin=time.monotonic()
            state,row,img=iteration(m,read_local,ids,prior,model,confirm,a.offset,a.control)
            if prior.seconds!=state.seconds: stale=begin
            if begin-stale>1.5: raise Stop('경기 시간 정지')
            prior=state
            print(row,flush=True)
            print(json.dumps(row,ensure_ascii=False),file=log,flush=True)
            if a.preview and row['xy']:
                x,y=row['xy']
                cv2.drawMarker(img,(round(x*img.shape[1]),round(y*img.shape[0])),(0,255,255),cv2.MARKER_CROSS,50,3)
                if not cv2.imwrite(str(folder/'preview.png'),img):raise Stop('미리보기 저장 실패')
                print('results/preview.png 저장 완료')
                return
            time.sleep(max(0,.33-(time.monotonic()-begin)))
    if a.preview: print('인식 좌표를 찾지 못했습니다. 카메라 고정, 체력바 색상과 미니언 위치를 확인하세요.')
    print('시간 종료. 기록 폴더',folder)
if __name__=='__main__':
    try:main()
    except KeyboardInterrupt:print('직접 중지')
    except Exception as e:
        print('중지:',type(e).__name__,str(e),file=sys.stderr)
        sys.exit(1)
