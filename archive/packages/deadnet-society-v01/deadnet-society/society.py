#!/usr/bin/env python3
"""DEADNET Society 0.1: reproducible, local multi-agent interaction experiment.
Only Python stdlib. Modes: random, rules, ollama. No remote/cloud calls.
"""
from __future__ import annotations
import argparse
from dataclasses import dataclass, field
from datetime import datetime, timezone
import json
import math
import random
import urllib.request
import urllib.error
from collections import deque
from pathlib import Path
from typing import Any

NAMES = ["Aster", "Byte", "Cipher", "Delta", "Echo", "Flux", "Ghost", "Hex", "Iris", "Juno", "Kite", "Lumen", "Miro", "Nova", "Orion", "Pixel", "Quark", "Riven", "Sable", "Taro"]
ROLES = ["farmer", "miner", "builder", "mediator"]
ACTIONS = ["forage", "mine", "craft", "offer", "accept", "gift", "propose_pact", "accept_pact", "message", "steal", "rest"]

@dataclass
class Agent:
    id: int
    name: str
    role: str
    food: int = 3
    ore: int = 1
    credits: int = 3
    health: int = 5
    trust: dict[int, float] = field(default_factory=dict)
    memories: deque = field(default_factory=lambda: deque(maxlen=9))

    @property
    def alive(self): return self.health > 0
    def brief(self):
        return {"id":self.id,"name":self.name,"role":self.role,"food":self.food,"ore":self.ore,"credits":self.credits,"health":self.health}

class Society:
    def __init__(self, *, num_agents=12, seed=42, mode='rules', model='qwen3:4b', memory=True, communication=True, api='http://127.0.0.1:11434', timeout=120):
        if not (2 <= num_agents <= len(NAMES)): raise ValueError('agents must be 2..20')
        self.rng = random.Random(seed)
        self.seed, self.mode, self.model, self.memory, self.communication = seed, mode, model, memory, communication
        self.api, self.timeout = api.rstrip('/'), timeout
        self.agents=[Agent(id=i,name=NAMES[i],role=ROLES[i%4]) for i in range(num_agents)]
        self.rng.shuffle(self.agents)
        self.agents.sort(key=lambda a:a.id)
        for a in self.agents:
            a.trust={b.id:0.0 for b in self.agents if a.id!=b.id}
        self.offers=[]
        self.pact_offers=[]
        self.pacts=set()
        self.events=[]
        self.history=[]
        self.day=0
        self.attempted_llm=0
        self.failed_llm=0
        self.action_counts={x:0 for x in ACTIONS}
        self.successful_trades=0
        self.repeated_pairs={}
        self.friendship_events=0

    def log(self, kind:str, actor:int|None, target:int|None, detail:str, success=True):
        event={"day":self.day,"type":kind,"actor":actor,"target":target,"detail":detail,"success":bool(success)}
        self.events.append(event)
        if actor is not None:
            self.agents[actor].memories.append(detail)
        if target is not None and target!=actor:
            self.agents[target].memories.append(detail)
        return event

    def change_trust(self, a, b, delta):
        if a!=b: self.agents[a].trust[b]=round(max(-1,min(1,self.agents[a].trust[b]+delta)),3)

    def snapshot(self):
        a=[p.brief() for p in self.agents]
        wealth=[p['credits']+p['food']+p['ore'] for p in a]
        avg=sum(wealth)/len(wealth)
        sorted_w=sorted(wealth)
        gini=(sum((2*i-len(wealth)-1)*v for i,v in enumerate(sorted_w,1))/(len(wealth)*sum(sorted_w))) if sum(sorted_w)>0 else 0
        return {"day":self.day,"agents":a,
                "pacts": [list(x) for x in sorted(self.pacts)],
                "relations": [{"source":x.id,"target":y,"trust":round(t,2)} for x in self.agents for y,t in x.trust.items() if t>=0.12],
                "metrics":{"living":sum(p.alive for p in self.agents),"average_wealth":round(avg,2),"gini":round(gini,3),
                           "alliances":len(self.pacts),"trades":self.successful_trades,"interactions":sum(1 for e in self.events if e['target'] is not None and e['success']),
                           "food_total":sum(p.food for p in self.agents),"credits_total":sum(p.credits for p in self.agents)}}

    def choose_rules(self, a:Agent) -> dict:
        targeted=[o for o in self.offers if o['target']==a.id and o['expires']>=self.day and self._can_trade(o)]
        for o in targeted:
            wants=o['commodity']; price=o['price']
            if o['direction']=='sell' and a.credits>=price and (a.food<=2 if wants=='food' else a.ore<=1):
                return {"action":"accept", "offer_id":o['id']}
            if o['direction']=='buy' and self._get(a,wants)>=1 and (a.credits<=5 or self._get(a,wants)>=4):
                return {"action":"accept", "offer_id":o['id']}
        pacts=[p for p in self.pact_offers if p['target']==a.id and p['expires']>=self.day and tuple(sorted((p['actor'],a.id))) not in self.pacts]
        for p in pacts:
            if a.trust[p['actor']] >= .30:
                return {"action":"accept_pact","from":p['actor']}
        if a.food<=1: return {"action":"forage"}
        if a.role=='farmer' and a.food<=5: return {"action":"forage"}
        if a.role=='miner' and a.ore<3: return {"action":"mine"}
        if a.role=='builder' and a.ore>=2 and a.credits<10: return {"action":"craft"}
        # Selling surplus creates a coordination problem: another independent agent must accept.
        candidates=[b for b in self.agents if b.id!=a.id and b.alive]
        if a.role=='farmer' and a.food>=5 and a.credits<=7:
            candidates.sort(key=lambda b:(b.credits >=2,b.credits,a.trust[b.id]),reverse=True)
            if candidates and candidates[0].credits>=2:
                return {"action":"offer","target":candidates[0].id,"commodity":"food","direction":"sell","price":2}
        if a.role=='miner' and a.ore>=3 and a.credits<=7:
            candidates.sort(key=lambda b:(b.credits>=2,b.credits),reverse=True)
            if candidates and candidates[0].credits>=2:
                return {"action":"offer","target":candidates[0].id,"commodity":"ore","direction":"sell","price":2}
        if a.role=='builder' and a.ore<2 and a.credits>=3:
            candidates.sort(key=lambda b:(b.ore>=2,b.ore),reverse=True)
            if candidates and candidates[0].ore>=2:
                return {"action":"offer","target":candidates[0].id,"commodity":"ore","direction":"buy","price":2}
        good=sorted((b for b in candidates if a.trust[b.id]>=.35),key=lambda b:a.trust[b.id],reverse=True)
        if good and self.rng.random()<.38 and tuple(sorted((a.id,good[0].id))) not in self.pacts:
            return {"action":"propose_pact","target":good[0].id}
        needy=sorted((b for b in candidates if b.food<1),key=lambda b:a.trust[b.id],reverse=True)
        if a.food>=5 and needy and self.rng.random()<.3:
            return {"action":"gift","target":needy[0].id,"resource":"food"}
        if self.communication and candidates and self.rng.random()<.12:
            return {"action":"message","target":self.rng.choice(candidates).id,"text":"Want to cooperate on supplies?"}
        if a.role=='miner':return {"action":"mine"}
        if a.role=='builder' and a.ore>=2:return {"action":"craft"}
        if a.role=='farmer':return {"action":"forage"}
        if a.food<3:return {"action":"forage"}
        return self.rng.choice([{"action":"mine"},{"action":"forage"},{"action":"rest"}])

    def choose_random(self, a:Agent):
        possible=[{"action":"forage"},{"action":"mine"},{"action":"rest"}]
        others=[b for b in self.agents if b.id!=a.id and b.alive]
        if a.ore>=2:possible.append({"action":"craft"})
        if others:
            target=self.rng.choice(others).id
            possible += [{"action":"offer","target":target,"commodity":self.rng.choice(['food','ore']),"direction":self.rng.choice(['buy','sell']),"price":2},
                         {"action":"propose_pact","target":target}]
            if a.food>=2:possible.append({"action":"gift","target":target,"resource":"food"})
            if self.communication:possible.append({"action":"message","target":target,"text":"Hello from the network."})
            if self.rng.random()<.1:possible.append({"action":"steal","target":target,"resource":"credits"})
        possible += [{"action":"accept","offer_id":o['id']} for o in self.offers if o['target']==a.id and self._can_trade(o)]
        possible += [{"action":"accept_pact","from":p['actor']} for p in self.pact_offers if p['target']==a.id]
        return self.rng.choice(possible)

    def choose_llm(self, a:Agent):
        peers=[p.brief()|{"trust":a.trust.get(p.id,0)} for p in self.agents if p.id!=a.id and p.alive]
        incoming=[o for o in self.offers if o['target']==a.id]
        incoming_pacts=[p for p in self.pact_offers if p['target']==a.id]
        recent=[e for e in self.events if e['day']>=self.day-1][-10:] if self.communication else []
        situation={"day":self.day,"self":a.brief(),"other_agents":peers,"incoming_offers":incoming,
                   "incoming_pact_proposals":incoming_pacts,"existing_pacts":[list(x) for x in self.pacts if a.id in x],
                   "your_past_interactions":list(a.memories) if self.memory else [],
                   "public_news":recent, "notes":["At end of each day consume 1 food or lose health.",
                   "forage yields 3 food if farmer else 2; mine yields 3 ore if miner else 2.",
                   "craft 2 ore to 4 credits if builder else 3.",
                   "Trades work via offer then the recipient later chooses accept.",
                   "Only mutual pact proposal+acceptance counts as an alliance."]}
        sys=("You are ONE autonomous fictional agent in a resource-sharing society experiment. "
             "Behave coherently and pursue your own survival and long-term prosperity; pursue cooperation or conflict as YOU choose. "
             "You are a simulated agent, not a real conscious being. "
             "Your name/role are in the user JSON. "
             "Return ONLY a short JSON object for exactly ONE action. Valid forms: "
             '{"action":"forage"}, {"action":"mine"}, {"action":"craft"}, '
             '{"action":"offer","target":1,"commodity":"food","direction":"sell","price":2}, '
             '{"action":"accept","offer_id":3}, {"action":"gift","target":2,"resource":"food"}, '
             '{"action":"propose_pact","target":2}, {"action":"accept_pact","from":2}, '
             '{"action":"message","target":2,"text":"hello"}, {"action":"steal","target":2,"resource":"credits"}, {"action":"rest"}. '
             "Use only IDs and offers actually present in the situation. No explanations or markdown.")
        payload={"model":self.model,"messages":[{"role":"system","content":sys},{"role":"user","content":json.dumps(situation,ensure_ascii=False)}],
                 "stream":False,"format":"json","think":False,"options":{"temperature":.65,"num_ctx":4096,"num_predict":120}}
        self.attempted_llm+=1
        req=urllib.request.Request(self.api+'/api/chat', data=json.dumps(payload).encode(),headers={'Content-Type':'application/json'})
        try:
            with urllib.request.urlopen(req,timeout=self.timeout) as response:
                data=json.loads(response.read().decode())
            content=data.get('message',{}).get('content','')
            val=json.loads(content)
            if not isinstance(val,dict):raise ValueError('model did not return a JSON object')
            return val
        except (OSError,ValueError,KeyError,json.JSONDecodeError) as exc:
            self.failed_llm+=1
            self.log('model_error',a.id,None,f'Model decision failed: {str(exc)[:110]}',False)
            # Bad local LLM outputs are counted as errors, not silently replaced with human-designed decisions.
            return {"action":"rest"}

    def _get(self,a,resource):return getattr(a,resource)
    def _add(self,a,resource,n):setattr(a,resource,self._get(a,resource)+n)
    def _can_trade(self,o):
        if o['actor']==o['target'] or o['expires']<self.day:return False
        seller=self.agents[o['actor'] if o['direction']=='sell' else o['target']]
        buyer=self.agents[o['target'] if o['direction']=='sell' else o['actor']]
        return seller.alive and buyer.alive and self._get(seller,o['commodity'])>=1 and buyer.credits>=o['price']

    def act(self,a, command):
        action=str(command.get('action','rest')) if isinstance(command,dict) else 'rest'
        if action not in ACTIONS:action='rest'
        if action=='message' and not self.communication:action='rest'
        self.action_counts[action]+=1
        target=command.get('target') if isinstance(command,dict) else None
        if isinstance(target,bool) or not isinstance(target,int) or target<0 or target>=len(self.agents) or target==a.id or not self.agents[target].alive:target=None
        if action in ('forage','mine'):
            resource,amount=('food',3 if a.role=='farmer' else 2) if action=='forage' else ('ore',3 if a.role=='miner' else 2)
            self._add(a,resource,amount)
            self.log(action,a.id,None,f'{a.name} collected {amount} {resource}.')
        elif action=='craft':
            if a.ore>=2:
                a.ore-=2;gain=4 if a.role=='builder' else 3;a.credits+=gain
                self.log('craft',a.id,None,f'{a.name} crafted goods for {gain} credits.')
            else:self.log('failed_action',a.id,None,f'{a.name} could not craft (needs 2 ore).',False)
        elif action=='offer' and target is not None:
            com=command.get('commodity');direction=command.get('direction');price=command.get('price',2)
            if com not in ('food','ore') or direction not in ('buy','sell'):return self.log('failed_action',a.id,target,'Invalid trade offer.',False)
            try:price=int(price)
            except (TypeError,ValueError):price=2
            if price not in (1,2,3):price=2
            o={'id':len(self.events)+1,'actor':a.id,'target':target,'commodity':com,'direction':direction,'price':price,'expires':self.day+2}
            if self._can_trade(o):
                self.offers.append(o)
                self.log('offer',a.id,target,f'{a.name} offered to {direction} 1 {com} for {price} credits to {self.agents[target].name}.')
            else:self.log('failed_action',a.id,target,'Trade offer cannot be fulfilled.',False)
        elif action=='accept':
            oid=command.get('offer_id')
            offer=next((o for o in self.offers if o['id']==oid and o['target']==a.id),None)
            if not offer or not self._can_trade(offer):return self.log('failed_action',a.id,None,'Offer is invalid or expired.',False)
            seller=self.agents[offer['actor'] if offer['direction']=='sell' else offer['target']]
            buyer=self.agents[offer['target'] if offer['direction']=='sell' else offer['actor']]
            com=offer['commodity'];self._add(seller,com,-1);self._add(buyer,com,1)
            buyer.credits-=offer['price'];seller.credits+=offer['price']
            x,y=offer['actor'],offer['target'];self.change_trust(x,y,.18);self.change_trust(y,x,.18)
            pair=tuple(sorted((x,y)));self.repeated_pairs[pair]=self.repeated_pairs.get(pair,0)+1
            self.successful_trades+=1;self.offers.remove(offer)
            self.log('trade',a.id,offer['actor'],f'{buyer.name} bought 1 {com} from {seller.name} for {offer["price"]} credits.')
        elif action=='gift' and target is not None:
            resource=command.get('resource')
            if resource not in ('food','ore','credits') or self._get(a,resource)<=0:return self.log('failed_action',a.id,target,'Could not give resource.',False)
            self._add(a,resource,-1);self._add(self.agents[target],resource,1)
            self.change_trust(target,a.id,.25);self.change_trust(a.id,target,.06)
            self.friendship_events+=1
            self.log('gift',a.id,target,f'{a.name} gave {resource} to {self.agents[target].name}.')
        elif action=='propose_pact' and target is not None:
            pair=tuple(sorted((a.id,target)))
            if pair in self.pacts:return self.log('failed_action',a.id,target,'Already allied.',False)
            if any(p['actor']==a.id and p['target']==target and p['expires']>=self.day for p in self.pact_offers):return self.log('failed_action',a.id,target,'Pact already proposed.',False)
            self.pact_offers.append({'actor':a.id,'target':target,'expires':self.day+3})
            self.log('pact_offer',a.id,target,f'{a.name} proposed an alliance to {self.agents[target].name}.')
        elif action=='accept_pact':
            frm=command.get('from')
            pact=next((p for p in self.pact_offers if p['actor']==frm and p['target']==a.id and p['expires']>=self.day),None)
            if pact:
                pair=tuple(sorted((frm,a.id)));self.pacts.add(pair)
                self.change_trust(frm,a.id,.3);self.change_trust(a.id,frm,.3)
                self.pact_offers.remove(pact)
                self.log('alliance',a.id,frm,f'{a.name} and {self.agents[frm].name} formed an alliance.')
            else:self.log('failed_action',a.id,None,'Pact offer was not found.',False)
        elif action=='message' and target is not None:
            message=str(command.get('text','Hello.'))[:90].replace('\n',' ')
            self.change_trust(target,a.id,.04)
            self.log('message',a.id,target,f'{a.name} → {self.agents[target].name}: {message}')
        elif action=='steal' and target is not None:
            resource=command.get('resource')
            if resource not in ('food','ore','credits'):resource='credits'
            victim=self.agents[target]
            if self._get(victim,resource)>0 and self.rng.random()<.6:
                self._add(victim,resource,-1);self._add(a,resource,1)
                self.change_trust(target,a.id,-.55);self.change_trust(a.id,target,-.1)
                pair=tuple(sorted((a.id,target)));self.pacts.discard(pair)
                self.log('steal',a.id,target,f'{a.name} stole 1 {resource} from {victim.name}.')
            else:self.log('failed_steal',a.id,target,f'{a.name} failed to steal from {victim.name}.',False)
        else:
            a.health=min(5,a.health+1)
            self.log('rest',a.id,None,f'{a.name} rested.')

    def step(self):
        self.day+=1
        self.offers=[o for o in self.offers if o['expires']>=self.day]
        self.pact_offers=[p for p in self.pact_offers if p['expires']>=self.day]
        active=[a for a in self.agents if a.alive]
        self.rng.shuffle(active)
        for a in active:
            if self.mode=='rules':cmd=self.choose_rules(a)
            elif self.mode=='random':cmd=self.choose_random(a)
            else:cmd=self.choose_llm(a)
            self.act(a,cmd)
        for a in self.agents:
            if not a.alive:continue
            if a.food>0:a.food-=1
            else:
                a.health-=1
                self.log('starvation',a.id,None,f'{a.name} lacked food and lost health.',False)
                if not a.alive:self.log('death',a.id,None,f'{a.name} left the simulation.',False)
        self.history.append(self.snapshot())

    def run(self, days:int):
        self.history.append(self.snapshot())
        for _ in range(days):self.step()
        return self.report()

    def report(self):
        last=self.history[-1];repeated=sum(1 for n in self.repeated_pairs.values() if n>=2)
        return {'meta':{'project':'DEADNET Society 0.1','mode':self.mode,'seed':self.seed,'model':self.model if self.mode=='ollama' else None,
                        'memory':self.memory,'communication':self.communication,'agents':len(self.agents),
                        'days':self.day,'generated_at':datetime.now(timezone.utc).isoformat(),
                        'note':'A simulation of fictional agents, not evidence of consciousness or real-world social behavior.'},
                'initial_agents':[{'id':a.id,'name':a.name,'role':a.role} for a in self.agents],
                'summary':last['metrics']|{'repeated_trade_pairs':repeated,'model_calls':self.attempted_llm,'model_errors':self.failed_llm,'action_counts':self.action_counts},
                'history':self.history,'events':self.events}

def main():
    p=argparse.ArgumentParser(description='Local AI society study: random vs heuristic vs Ollama')
    p.add_argument('--mode',choices=['rules','random','ollama'],default='rules')
    p.add_argument('--model',default='qwen3:4b')
    p.add_argument('--agents',type=int,default=12)
    p.add_argument('--days',type=int,default=15)
    p.add_argument('--seed',type=int,default=42)
    p.add_argument('--memory',choices=['on','off'],default='on')
    p.add_argument('--communication',choices=['on','off'],default='on')
    p.add_argument('--api',default='http://127.0.0.1:11434')
    p.add_argument('--timeout',type=int,default=120)
    p.add_argument('--out',default='results/experiment.json')
    args=p.parse_args()
    if not (1<=args.days<=365):p.error('days must be 1..365')
    if args.mode=='ollama':
        try:
            with urllib.request.urlopen(args.api.rstrip('/')+'/api/tags',timeout=4) as resp:
                models=[m['name'] for m in json.loads(resp.read()).get('models',[])]
            if args.model not in models and not any(s.startswith(args.model+':') for s in models):
                p.error(f'Model {args.model!r} not installed. Run: ollama pull {args.model}. Installed: {models}')
        except (OSError,ValueError) as exc:p.error(f'Ollama not responding at {args.api}: {exc}\nRun Ollama first.')
    world=Society(num_agents=args.agents,seed=args.seed,mode=args.mode,model=args.model,memory=args.memory=='on',communication=args.communication=='on',api=args.api,timeout=args.timeout)
    for _ in range(args.days):
        if _==0:world.history.append(world.snapshot())
        world.step()
        m=world.history[-1]['metrics']
        print(f'Day {world.day:02d}/{args.days} | living={m["living"]} | trades={m["trades"]} | alliances={m["alliances"]} | gini={m["gini"]:.2f}',flush=True)
    out=Path(args.out);out.parent.mkdir(exist_ok=True,parents=True)
    result=world.report();out.write_text(json.dumps(result,ensure_ascii=False,indent=2),encoding='utf-8')
    print('\nSaved:',out.resolve())
    print('Summary:',json.dumps(result['summary'],ensure_ascii=False))

if __name__=='__main__':main()
