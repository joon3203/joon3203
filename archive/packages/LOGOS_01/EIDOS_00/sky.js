/* 하늘의 다섯 기호. 새 표시 하나마다 뜻 하나.
 * 달: 증거가 준 그럴듯함. 달은 등이 되지 못한다. 구름: 예외. 별자리: 줄기를 여는 작은 걸음. 무지개: 낱말이 덮는 장면들. */
const Sky={
 /* 비와 물 뿌림이 서로 무관하고, 둘 중 하나라도 있으면 젖는다고 할 때 비의 확률 */
 rain({wet,water},r=.3,w=.2){let a=0,b=0;for(const x of[0,1])for(const y of[0,1]){if(wet!==undefined&&wet!==(x|y))continue;if(water!==undefined&&water!==y)continue;const p=(x?r:1-r)*(y?w:1-w);b+=p;a+=x*p}return a/b},
 /* 위가 모두 밝은 줄기에 구름이 걸렸을 때. 구름이 있으면 꺼지는 것이 아니라 '모름'으로 돌아간다 */
 cloud(ups,c){if(!ups.every(u=>u===1))return 'none';return c===1?'none':c===0?'lamp':'moon'},
 steps:['4의 배수','4 × 어떤 수','2 × (2 × 어떤 수)','짝수'],
 words:{wear:['옷','신발','모자'],쓰다:['모자','글','도구']},
 scenes:['옷','신발','모자','글','도구'],
 covers(s){return Object.keys(this.words).filter(w=>this.words[w].includes(s))}};
if(typeof module!=='undefined'){module.exports=Sky;if(typeof require!=='undefined'&&require.main===module){const B=require('./bit.js'),no=[];const eq=(n,a,b)=>{if(JSON.stringify(a)!==JSON.stringify(b))no.push([n,a,b])},f=x=>+x.toFixed(3);
 eq('보기 전',f(Sky.rain({})),.3);eq('젖음',f(Sky.rain({wet:1})),.682);eq('물까지',f(Sky.rain({wet:1,water:1})),.3);eq('물 없음',Sky.rain({wet:1,water:0}),1);eq('마름',Sky.rain({wet:0}),0);
 eq('구름 모름',Sky.cloud([1,1],undefined),'moon');eq('구름 있음',Sky.cloud([1,1],1),'none');eq('구름 없음',Sky.cloud([1,1],0),'lamp');eq('조건 부족',Sky.cloud([1,undefined],0),'none');
 const S=Sky.steps,K=S.slice(1).map((x,i)=>({u:[S[i]],d:[x]}));eq('별자리를 따라가면 끝이 켜진다',B.truth(K,{[S[0]]:1},S)[S[3]],1);for(let i=0;i<K.length;i++)eq('걸음 하나를 빼면 안 켜진다',B.truth(K.filter((_,j)=>j!==i),{[S[0]]:1},S)[S[3]],undefined);
 for(let n=-400;n<=400;n++)if(n%4===0&&n%2!==0)no.push(['짝수',n]);
 eq('모자',Sky.covers('모자'),['wear','쓰다']);eq('글',Sky.covers('글'),['쓰다']);
 console.log('하늘 기호 검사 · 틀린 것',no.length,no);process.exit(no.length?1:0)}}
