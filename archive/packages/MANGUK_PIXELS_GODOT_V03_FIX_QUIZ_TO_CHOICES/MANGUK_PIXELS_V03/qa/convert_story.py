import json,copy
from pathlib import Path
P=Path('/mnt/data/MANGUK_PIXELS_V03')
j=json.loads((P/'data/story_source.json').read_text())
reactions={
1:[
 ('박주언의 이름 옆에 물음표를 남겼다. 도익은 장부를 보고 작게 숨을 내쉬었다.','명령대로 쓰자 도익이 붓끝을 오래 바라보았다. 그 눈빛은 쉽게 돌아오지 않았다.','강윤은 결론을 미뤘다. 적어도 의혹을 지우지 않았다는 사실이 마음에 남았다.')],
2:[('정무생이 안도한 듯 웃었다. 강윤도 모르는 것은 모른다고 말할 수 있었다.','정무생은 고개를 숙였지만 손끝이 떨렸다. 강윤의 대답이 두려움을 지우지는 못했다.','정무생은 오래 바라보다 고개를 끄덕였다. 그 말은 위로이면서도 위험한 말이었다.')],
3:[('유예를 요구하는 동안 소를 끌고 가려는 군사들의 시선이 강윤에게 모였다. 연화는 그 틈에 외양간 문을 붙잡았다.','대신 쓸 수레를 알아보자는 제안에 몇 군사가 멈칫했다. 오탁은 손을 모아 빌었지만 명령은 바뀌지 않았다.','강윤은 오탁과 연화의 이름을 꼼꼼히 적었다. 그들이 빼앗기는 것은 소 한 마리가 아니라 내년의 농사였다.')],
4:[('강윤은 자신이 들은 말을 증언하겠다고 했다. 정무생은 멀리서 그의 얼굴을 알아보았다.','붉은 점과 인장을 기억해둔 강윤은 명령의 주인을 찾아야겠다고 결심했다.','명부의 다른 이름들도 정무생처럼 잘못 기록되었을지 모른다는 생각이 떠나지 않았다.'),('도익은 강윤의 결심에 말없이 창을 고쳐 잡았다.','강윤이 명령서를 요구하는 사이, 군사들의 손은 칼자루로 향했다.','도익은 말했다. "이번에는 계획부터 세우자."')],
5:[('정무생은 남쪽 개울로 달렸다. 말발굽 소리가 숲으로 번졌다.','도익이 가리킨 우회로는 더 어두웠다. 그러나 추격하는 말은 생각보다 빨랐다.','도익이 추격자의 시선을 돌렸다. 강윤은 정무생을 보냈다. 그 뒤의 시간을 누구도 통제하지 못했다.')],
6:[('강윤은 처형 기록에 책임자의 이름을 남기겠다고 했다. 군관의 손이 멈칫했다.','주변 사람들이 모여 목수의 말을 뒷받침했다. 군관은 그제야 칼을 내렸다.','군대가 백성을 지킨다는 명분을 되묻자, 군관은 이를 악물고 물러났다.')],
7:[('서련은 군량 운송 기록부터 찾아보겠다는 강윤의 말에 안도했다.','서련은 아버지의 죄까지 확인하겠다는 말에 슬프게 웃었다. "그것도 필요하겠지요."','강윤은 공식 기록과 별도 장부를 함께 남기기로 했다. 어느 하나가 틀릴 수도 있었기 때문이다.')],
8:[('강윤은 섣불리 결론을 내리지 않았다. 서련도 고개를 끄덕였다.','서련은 도둑질이라고 적은 문장을 다시 읽어달라고 했다. 확신과 증거 사이의 거리는 멀었다.','도익은 숫자가 단순한 수량이 아닐 수도 있다는 말에 귀를 기울였다.')],
9:[('확인된 차이와 추정되는 이유를 분리했다. 오해를 줄이기 위한 기록이었다.','강윤은 문장을 다시 보았다. 도둑질이라고 단정할 증거는 아직 없었다.','날짜와 운송 누락까지 적은 기록은 길어졌다. 길어지더라도 정확한 편이 나았다.'),('강윤은 옛 필적을 모으기로 했다. 서명을 빌린 자가 누구인지 알아야 했다.','한언석은 공식 보고를 받은 뒤 강윤을 오래 바라보았다.','다른 서리들의 이름을 찾으면서 피해가 자신에게만 닿은 것이 아님을 알았다.')],
10:[('서련이 조용히 고개를 끄덕였다. 아버지를 살리고 싶은 마음도 진실의 일부였다.','서련은 눈을 피했다. 강윤은 자신이 너무 쉽게 용기를 요구했을지 모른다고 생각했다.','서련은 조사에 남을지 스스로 결정하겠다고 했다.'),('강윤은 확인한 사실과 들은 말, 추측을 분리하는 표식을 장부에 만들었다.','강윤은 감춰진 일을 끝까지 적겠다고 결심했다. 그러나 함께 위험해질 사람들의 얼굴이 떠올랐다.','그는 이름 뒤에 숫자가 아니라 생전의 습관과 소망도 남기기 시작했다.')]
}
choice_effects={1:[['caution','authority','patience']],2:[['jeong_trust','authority','compassion']],3:[['yeonhwa_trust','pragmatism','memory']],4:[['testimony','evidence','memory'],['loyalty','authority','doik_trust']],5:[['care','strategy','doik_trust']],6:[['strategy','witness','authority']],7:[['evidence','integrity','memory']],8:[['evidence','suspicion','curiosity']],9:[['integrity','suspicion','evidence'],['evidence','authority','solidarity']],10:[['compassion','zeal','respect'],['integrity','zeal','memory']]}
for cix,chap in enumerate(j['chapters'],1):
 choice_num=0
 out=[]
 for step in chap['steps']:
  s=copy.deepcopy(step)
  if s['type']=='deduce':
   # No examination, no correct-answer gate: show character's provisional conclusion instead.
   s={'type':'talk','who':'강윤','portrait':'gang','text':s.get('reason','단서는 확실하지 않았다. 서로 다른 증언을 남겨둔다.'),'mood':'reflection'}
  if s['type']=='choice':
   effects=choice_effects[cix][choice_num]; narr=reactions[cix][choice_num]
   s['effects']=effects
   s['reactions']=narr
   if cix in (1,2,3,4,5,6,7,8,9,10):
    replacements={
      (1,0):'박주언을 어떻게 기록할까?',
      (2,0):'두려워하는 정무생에게 무엇이라고 말할까?',
      (3,0):'오탁의 소를 끌고 가려는 군사들 앞에서 어떻게 할까?',
      (4,0):'정무생을 살리기 위해 어디서부터 움직일까?',
      (4,1):'창고 앞, 도익과 어떻게 행동할까?',
      (5,0):'정무생에게 어느 방향으로 도망치라고 할까?',
      (6,0):'목수 이덕수를 살리기 위해 무엇을 내세울까?',
      (7,0):'서련과 군량 장부를 조사할 때 어떤 태도를 취할까?',
      (8,0):'붉은 수량을 본 지금 무엇부터 할까?',
      (9,0):'군량이 일치하지 않는 상황에서 어떻게 기록할까?',
      (9,1):'강윤의 이름으로 된 거짓 서명을 발견했다. 다음 행동은?',
      (10,0):'아버지 때문에 흔들리는 서련에게 어떤 말을 할까?',
      (10,1):'강윤은 자신의 장부에 어떤 원칙을 남길까?'
    }
    s['text']=replacements.get((cix,choice_num),s['text'])
   choice_num+=1
  if s['type']=='action':
   s['type']='encounter'
   s['kind']='chase' if cix in (5,8) else 'defend'
   s['hits']=2 if cix in (3,8) else 3
   s['title']=s.get('title', '목숨을 건 순간')
  out.append(s)
 chap['steps']=out
 chap['choice_count']=choice_num
(P/'data/story.json').write_text(json.dumps(j,ensure_ascii=False,indent=2)+'\n')
print('steps',sum(len(c['steps']) for c in j['chapters']))
print('kinds',sorted(set(s['type'] for c in j['chapters'] for s in c['steps'])))
