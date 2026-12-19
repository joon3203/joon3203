import fitz
doc=fitz.open();p=doc.new_page(width=595,height=842)
def color(s):return tuple(v/255 for v in bytes.fromhex(s))
ink='183547';green='00796B';muted='48606D'
kr=fitz.Font('korea')
def txt(x,y,s,size=11,c=ink):
    font='korea' if any(ord(ch)>255 for ch in s) else 'hebo'
    f=kr if font=='korea' else fitz.Font('hebo')
    size=min(size,(558-x)/f.text_length(s,fontsize=1))
    tw=fitz.TextWriter(p.rect);tw.append((x,y),s,fontsize=size,font=f);tw.write_text(p,color=color(c))
def box(x,y,w,h,col):
    p.draw_rect((x,y,x+w,y+h),fill=color(col),width=0)
teal='E6F5F0';red='A54225'
def page(i,title,desc):
    global p
    if i>1:p=doc.new_page(width=595,height=842)
    box(0,0,595,6,green);txt(36,37,'NOESIS     /     0.6      +      PROJECT PROMETHEUS',10,green);txt(442,37,'2026.12.15     /     0'+str(i),10,muted)
    txt(36,82,title,24);txt(36,108,desc,11,muted)
    box(36,798,522,1,'CFDBDD');txt(36,817,'joon3203   ·   경북대학교 컴퓨터학부     /     계산 실험 기록',9,muted);txt(482,817,'0'+str(i)+'   /   02',9,green)
def lines(y,*ss):
    for i,t in enumerate(ss):txt(36,y+i*19,t,11)
def label(y,s):txt(36,y,s,15,green)
def table(y,offsets,rows):
    for k,row in enumerate(rows):
        box(36,y+28*k,522,27,ink if not k else (teal if k%2==0 else 'F2F5F6'))
        for off,t in zip(offsets,row):txt(46+off,y+18+28*k,t,10.5,'FFFFFF' if not k else ink)
import math
def graph(cx,cy,p,es,on=''):
    pts={v:(cx+67*math.sin(2*math.pi*i/len(p)),cy-67*math.cos(2*math.pi*i/len(p))) for i,v in enumerate(p)}
    for i,j in es:
        hot=i in on and j in on
        pdoc.draw_line(pts[i],pts[j],color=color('C86524' if hot else '6B8890'),width=3 if hot else 1.6)
    for v,(x,y) in pts.items():
        pdoc.draw_circle((x,y),13,color=color(green),fill=color(green if v in on else 'FFFFFF'))
        txt(x-3,y+4,v,11,'FFFFFF' if v in on else green)
page(1,'논리식을 공간으로 옮기는 작은 언어','NOESIS 0.6    /    하나의 뜻을 기호, 공간 배치, 짧은 판정 규칙으로 바꿔 읽는다.')
pdoc=p
box(36,132,522,192,'EFF6F3')
graph(143,230,'adcbe',['ad','dc','cb','be','ea'],'ae')
txt(250,172,'(a && d) || (d && c) || (c && b)',12)
txt(250,190,'|| (b && e) || (e && a)',12)
txt(250,228,'고리[a d c b e]',19,green)
txt(250,257,'원 위에서 켜진 두 점이 이웃하면 참이다.',11)
txt(250,278,'왼쪽에서는 a와 e가 이어져 있다.',11)
label(359,'01   무엇을 한 단위로 읽을 것인가')
table(378,[0,170],[['표기','판정 규칙'],['고리[a b c d]','이웃한 두 항이 모두 참이면 참이다. d와 a도 이웃이다.'],['줄[a b c d]','고리에서 양끝의 연결만 제외한다.'],['망[a b, a c, a d]','열거한 쌍 중 양쪽이 모두 참인 쌍이 하나라도 있으면 참이다.'],['최소2[a b c]','세 항 중 둘 이상이 참이다. 셋 모두 참이어도 된다.'],['정확2[a b c]','세 항 중 딱 둘만 참이다.'],['홀수[a b c]  /  짝수[a b c]','참인 항의 수를 센다. 0은 짝수다.']])
lines(608,'부정 !, 동시 &, 또는 |, 배타적 또는 ^, 함의 -> 를 조합한다. 입력은 값이 변하지 않는 불 변수 최대 8개다.',
'묶음 안에서 !지각처럼 조건을 뒤집거나, 최소2[(a | b) c d]처럼 괄호로 다른 식을 넣을 수 있다.')
label(676,'02   짧아져도 의미가 보존되는지 검사한다')
lines(704,'고리[a d c b e]를 줄[a d c b e]로 바꾸면 32가지 중 2가지에서 답이 달라진다. 예를 들어 a와 e만',
'참일 때 고리는 참, 줄은 거짓이다. 비교 기능은 켜진 변수가 가장 적은 반례부터 보여준다.',
'입력 식이 단일 묶음에 맞지 않으면 원식을 유지한다. 사용자가 쓴 임의의 한국어 문장을 해석하지는 않는다.')
page(2,'무엇이 줄었고, 무엇이 남았나','같은 연결을 여러 방식으로 그릴 수 있다. 선의 교차를 줄여도 사람이 더 편해진다는 보장은 없다.')
pdoc=p
es=['ab','ac','ad','bd','be']
for x,order,t in [(36,'abcde','이름순   /   교차 3쌍'),(306,'abedc','위치 변경   /   교차 0쌍')]:
    box(x,130,252,211,'EFF6F3');graph(x+126,222,order,es);txt(x+69,323,t,11,green)
lines(367,'두 그림 모두 망[a b, a c, a d, b d, b e]다. 점의 이름과 연결을 유지하고 위치만 바꿨다. 교차점은 점이 아니다.')
label(407,'03   두 조건씩 연결한 식을 전수 검사했다')
lines(435,'다섯 이름으로 만들 수 있는 서로 다른 10쌍을 각각 넣거나 뺀 1,024개 식을 검사했다. 각 식의 입력 32개를',
'직접 계산한 값과 변환 결과가 32,768건 모두 일치했다. 원래 다섯 변수가 모두 필요한 경우는 768개다.')
table(479,[0,150,312],[['표현 방식','해당 구조 수','선택 이유'],['줄  /  고리','60  /  12','이웃만 보면 된다.'],['최소2','1','어떤 두 점이 켜져도 충분하다.'],['망','695','연결해야 하는 쌍을 명시한다.']])
lines(622,'망 695개를 원에 그릴 때 이름순과 교차 최소 배치를 비교했다. 500개에서 감소했고 195개에서 같았다.',
'선 교차 쌍의 합은 1,115에서 160으로 줄었다. 고정된 시작점에서 순열을 다시 확인해 최소값을 검산했다.')
box(36,672,522,107,teal)
txt(48,695,'다음 검증   /   J = αE + βT + γM + δL',13,green)
for j,t in enumerate(['배치를 바꾸면 같은 점을 다시 찾는 데 들이는 부담이 커질 수 있다. 처음 볼 때와 반복해서 볼 때를 구분한다.',
'짧은 한국어 설명, 식, 공간 표현을 비교한다. 정확도를 유지하면서 체감 노력 E가 줄었는지가 우선이다.',
'읽기·변환 시간 T, 작업기억 부담 M, 표기 학습 비용 L은 아직 측정하지 않았다.']):txt(48,719+19*j,t,10)
doc.subset_fonts();doc.save('NOESIS_v06.pdf',deflate=True)
