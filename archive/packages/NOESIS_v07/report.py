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
    box(0,0,595,6,green);txt(36,37,'NOESIS     /     0.7      +      PROJECT PROMETHEUS',10,green);txt(442,37,'2026.12.15     /     0'+str(i),10,muted)
    txt(36,82,title,24);txt(36,108,desc,11,muted)
    box(36,798,522,1,'CFDBDD');txt(36,817,'joon3203   ·   경북대학교 컴퓨터학부     /     계산 실험 기록',9,muted);txt(482,817,'0'+str(i)+'   /   03',9,green)
def lines(y,*ss):
    for i,t in enumerate(ss):txt(36,y+i*19,t,11)
def label(y,s):txt(36,y,s,15,green)
def table(y,offsets,rows):
    for k,row in enumerate(rows):
        box(36,y+28*k,522,27,ink if not k else (teal if k%2==0 else 'F2F5F6'))
        for off,t in zip(offsets,row):txt(46+off,y+18+28*k,t,10.5,'FFFFFF' if not k else ink)
from verify import assign,witness
def draw(x,y,n,S,mode):
    import verify
    verify.adj=[{j for j in range(n*n) if abs(i//n-j//n)+abs(i%n-j%n)==1} for i in range(n*n)]
    d=assign(S);a,b=witness(S,d);u=139/n
    for i in range(n*n):
        X=x+i%n*u;Y=y+i//n*u
        col='F0F0EC' if i not in S else 'ACBEC3'
        if i in S and mode==1:col=green if d[i]>0 else 'C7E5F2'
        if i in S and mode==2:col=red if i in a else 'F5CF78' if i in b else 'DDE7EA'
        box(X,Y,u-2,u-2,col)
        if i in S and mode==1:txt(X+u*.32,Y+u*.63,'+' if d[i]>0 else '−',14, 'FFFFFF' if d[i]>0 else ink)
        if mode==2 and i in set(a)|set(b):txt(X+u*.31,Y+u*.63,'X' if i in a else 'O',13,'FFFFFF' if i in a else ink)
def plots(sets,labels,modes,y):
 for j,(n,S) in enumerate(sets):
    x=48+j*181;draw(x,y,n,S,modes[j]);txt(x,y+160,labels[j],10,green)
A=(4,{2,4,5,6,7,9})
B=(4,{i for i in range(16) if 58942>>i&1})
C=(5,{2,3,5,6,7,9,12,13,14,16,17,20,21,22,23,24})
page(1,'표기가 답을 찾게 했을까?','한 칸에 한 번씩만, 상하좌우로 붙은 두 칸을 한 쌍으로 묶는다. 아래 세 그림은 같은 여섯 칸이다.')
plots([A]*3,['① 원래 모양','② 전체 균형   3 대 3','③ 필요한 두 칸, 상대는 하나'],[0,1,2],139)
label(339,'01   칸에 이름을 붙이는 것에서 한 단계 더')
lines(367,'컴파일러는 이웃한 칸의 목록을 받는다. 한 칸에 +1을 놓고 짝이 될 수 있는 모든 이웃에 반대 부호를 준다.',
'한 쌍을 지워도 부호의 합은 그대로다. 따라서 끝까지 지울 수 있다면 처음 합도 0이어야 한다.',
'가운데 그림의 합은 0이다. 이것만으로는 답이 나오지 않는다. 오른쪽에서 X 두 칸은 모두 O 한 칸만',
'상대로 쓸 수 있다. 같은 칸을 두 번 쓸 수 없으므로 이 모양은 전부 덮을 수 없다.')
box(36,458,522,89,teal)
txt(48,481,'언어 설계 후보    짝 → 반대 부호 → 합 검사 → 부족한 묶음 찾기',12,green)
txt(48,505,'이번 버전은 가능한 짝을 입력하면 부호와 부족한 묶음을 찾는 전용 모듈이다. v0.6과 별도로 실행한다.',10)
txt(48,526,'두 부류로 나눌 수 없으면 이 방법을 중단한다. 이때는 덮을 수 없다고 판정하지 않는다.',10)
label(585,'02   해석에 남는 문제')
lines(611,'표기의 빈칸을 채울 수 있는 사람이 이미 원리를 알고 있었다면, 완성된 도식은 이해한 결과일 수 있다.',
'여기서는 기계가 먼저 구조를 찾는다. 사용자가 그 설명을 이해하는 일과, 다른 문제에서 스스로 같은 구조를',
'발견하는 일은 구별해야 한다. 3단계 화면은 설명 도구다. 화면을 보고 나서 얻은 반응은 독립 발견 자료가 아니다.')
lines(702,'이웃한 쌍의 목록을 만드는 방식과 부호 규칙은 사람이 설계했다. 어떤 문제에도 통하는 불변량 발견기는 아니다.',
'이분 그래프와 홀의 결혼 정리는 기존 수학이다. 이번 검증은 작은 근거를 어디까지 보여줘야 하는지에 집중했다.')
page(2,'단순한 설명은 어디서 깨지는가','4×4 안에서 비어 있지 않고 상하좌우로 연결되며 칸 수가 짝수인 모든 배치를 검사했다.')
table(134,[0,224,367],[['검사 결과','위치별 배치 수','대칭을 묶은 모양 수'],['전체 부호 합이 0이 아님','2,496','288'],['합은 0이지만 짝이 모자람','120','16'],['실제 배치 가능','3,130','348'],['합계','5,746','652']])
lines(301,'두 번째 열은 판 안의 위치를 구별한다. 세 번째 열에서는 평행이동·회전·반사를 같은 모양으로 묶었다.',
'전체 합이 0인 3,250개 배치 중 120개에서 합 검사만으로 불가능성을 포착하지 못했다.')
plots([A,B,C],['4×4    2 대 1','4×4    3 대 2','5×5    4 대 3'],[2]*3,362)
label(559,'03   필요한 근거의 크기')
lines(586,'X는 같은 부호의 칸들, O는 이들이 쓸 수 있는 상대 전체다. 120개 중 104개에서는 두 칸이 상대 하나를',
'공유했다. 나머지 16개에서는 세 칸이 상대 둘을 공유하는 것이 가장 작은 부족 사례였다.',
'오른쪽 5×5 예시는 양쪽이 8칸씩이다. 한쪽에서 세 칸 이하를 고르는 모든 검사를 통과하지만, 네 칸을',
'고르면 상대가 셋뿐이다. 작은 판에서 성공한 세 칸 제한을 일반화할 수 없다. 5×5는 반례 한 건이다.')
box(36,684,522,83,teal)
txt(48,708,'검산',12,green)
txt(48,732,'Python은 첫 칸에 놓을 수 있는 도미노를 재귀적으로 대입했다. JavaScript의 부호·짝 검사와 5,746건 모두',10)
txt(48,750,'일치했다. 덮을 수 있는 경우 실제 짝 배치도 검사했다. 체감 노력이나 사람의 정답률은 측정하지 않았다.',10)
page(3,'구조 발견과 설명 효과를 나누는 실험','프로토콜 초안   /   미실시   /   기존에 원리를 본 참가자는 같은 사례의 무힌트 최초 발견 분석에서 제외한다.')
label(146,'04   같은 정보를 주고 표현 방식만 바꾼다')
table(164,[0,127,317],[['훈련 조건','짧은 문장','구조 표기'],['스스로 찾기','원리 탐색 질문만 제공','같은 질문을 기호로 제시'],['완성 예시 보기','찾은 원리와 근거를 문장으로','같은 근거를 도식으로']])
lines(278,'참가자를 네 조건에 무작위 배정한다. 훈련은 예시와 표기 학습을 합해 같은 시간으로 제한한다. 도식에만',
'힌트가 더 들어가지 않도록 각 조건이 제공한 사실 목록을 먼저 대조한다. 여섯 기호의 구체적 정의는 이번',
'인계에 없어 확정하지 않았다. 이 실험은 특정 여섯 기호의 효능을 검증한 결과가 아니다.')
label(365,'05   첫 시도와 7일 뒤를 따로 본다')
lines(391,'① 설명 전에는 참가자가 자발적으로 적은 첫 풀이를 잠근다. 부호를 썼는지보다 한 번의 조작에서 무엇이',
'유지되는지, 왜 유지되는지, 그 사실만으로 결론이 나는지를 조건을 모르는 평가자가 채점한다.',
'② 설명 후에는 구조가 같은 다른 사례를 쓴다. 7일 뒤에는 처음 보는 분야의 원문을 표기 없이 한 문항씩 준다.',
'③ 예를 들어 격자 대신 작업과 담당자 간 배정으로 바꾼다. 전체 수가 같아도 세 작업의 적임자가 두 명뿐인',
'경우와 실제 가능한 경우를 섞는다. 외형만 비슷하고 중복 배정이 허용되는 경우에도 원리를 남용하는지 본다.')
label(513,'06   채택 기준')
lines(539,'주 비교는 스스로 찾기 조건의 두 표현 간 무힌트 전이다. 완성 예시에서만 이득이 보이면 발견 효과로 부르지',
'않는다. 정확도 하한을 정하고 체감 노력 E를 우선한다. 총시간 T, 별도 회차의 기억 부담 M, 학습 비용 L을',
'분리해 기록한다. 10%p는 잠정 목표다. d=0.5나 집단별 64명을 채택하지 않았다. 실제 기준선과 문항별',
'변동을 추정한 뒤 표본을 설계한다. 신뢰구간이 0만 넘는다고 10%p 이상의 향상이 입증되지는 않는다.')
label(649,'근거와 범위')
refs=[('MIT 6.042J  ·  도미노와 완전 매칭, 홀의 조건','https://ocw.mit.edu/courses/6-042j-mathematics-for-computer-science-fall-2005/8d40392c4efc7395fb0a1536c238355c_ps5sol.pdf'),('Jamrozik & Gentner (2020)  ·  관계 명칭과 회상, 15분 간격','https://groups.psych.northwestern.edu/gentner/papers/JamrozikGentner_2020-RELM.pdf'),('Alfieri 외 (2013)  ·  사례 비교 메타분석, 후일 검사와 즉시 검사 구분','https://doi.org/10.1080/00461520.2013.775712')]
for i,(t,u) in enumerate(refs):
 y=676+21*i;txt(36,y,t,10,green);p.insert_link({'kind':fitz.LINK_URI,'from':fitz.Rect(35,y-13,555,y+3),'uri':u})
txt(36,759,'두 학습 연구는 기호가 자연어보다 유리하거나 7일 뒤 전이가 개선된다는 직접 증거를 제공하지 않는다.',10)
doc.subset_fonts();doc.save('NOESIS_v07.pdf',deflate=True)
