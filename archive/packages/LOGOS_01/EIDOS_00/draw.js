const esc=s=>String(s).replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';');
/* 그리기. 등마다 위아래로 드나드는 줄기에 자리를 나눠 주어 줄기끼리 겹치지 않게 한다 */
function draw(svg,p,s={},o={}){const R=22,port={},k=p.k.map(t=>{const all=[...t.u,...t.d].map(x=>p.at[x][0]);return {...t,jx:t.x??all.reduce((a,b)=>a+b,0)/all.length}});
 k.forEach((t,i)=>{for(const[e,side,far]of[[t.u,'b',t.d],[t.d,'t',t.u]])for(const x of e){const tx=e.length>1||!far.length?t.jx:far.length>1?t.jx:p.at[far[0]][0];(port[x+side]??=[]).push([tx,i])}});
 const px=(x,side,i)=>{const a=port[x+side].sort((m,n)=>m[0]-n[0]||m[1]-n[1]),j=a.findIndex(z=>z[1]===i);return p.at[x][0]+(j-(a.length-1)/2)*Math.min(14,34/a.length)};
 let h='';const on=x=>s[x]===1;for(const[x,y,w,v,one]of p.rooms||[])h+=`<rect x="${x}" y="${y}" width="${w}" height="${v}" rx="18" fill="${one?'#f4f0ff':'none'}" stroke="#5426d9" stroke-width="${one?5:4}" ${one?'':'stroke-dasharray="3 11" stroke-linecap="round"'}/>`+(one?`<circle cx="${x+24}" cy="${y+24}" r="9" fill="#5426d9"/>`:'')+`<text x="${x+w/2}" y="${y+30}" text-anchor="middle" style="fill:#5426d9;font-size:17px;stroke:none">${one?'누군가':'아무나'}</text>`;
 k.forEach((t,i)=>{const U=t.u.map(x=>[px(x,'b',i),p.at[x][1]+R-2]),D=t.d.map(x=>[px(x,'t',i),p.at[x][1]-R+2]),lit=t.u.length&&t.u.every(on)&&t.d.length<2,c='st'+(t.c&&!lit?' cp':'')+(t.bad?' bd':t.g?' gr':lit?' lt':'')+(o.fresh?.(t)?' nw':''),L=(d,e=c)=>h+=`<path class="${e}" pathLength="1" d="${d}"/>`;
  const ub=U.length?Math.max(...U.map(a=>a[1])):0,dt=D.length?Math.min(...D.map(a=>a[1])):0;
  if(!U.length){const jx=D.length>1?t.jx:D[0][0],y=t.y??dt-(D.length>1?88:46);h+=`<path d="M${jx-17} ${y}a17 17 0 0 1 34 0z" fill="#ffd91f" stroke="#1b1233" stroke-width="3"/>`;bowl(D,jx,y,c)}
  else if(!D.length){const jx=U.length>1?t.jx:U[0][0],y=ub+(U.length>1?34:0),f=y+34;bar(U,jx,y);L(`M${jx} ${y}V${f}`);h+=`<path d="M${jx-24} ${f}h48" stroke="#1b1233" stroke-width="10"/>`}
  else if(U.length===1&&D.length===1)L(`M${U[0]}${way(U[0],D[0],[t.u[0],t.d[0]])}${D[0]}`);
  else{const jx=t.jx,y1=U.length>1?ub+(dt-ub)*(D.length>1?.3:.45):ub,y2=D.length>1?ub+(dt-ub)*(U.length>1?.6:.4):dt;bar(U,jx,y1);if(D.length>1){const x0=U.length>1?jx:U[0][0];if(U.length>1)L(`M${jx} ${y1}V${y2}`);else if(Math.abs(x0-jx)<1)L(`M${x0} ${y1}V${y2}`);else L(`M${x0} ${y1}L${jx} ${y2}`);bowl(D,jx,y2,c)}else L(`M${jx} ${y1}L${D[0]}`)}
  function way(a,b,me){const vx=b[0]-a[0],vy=b[1]-a[1],l=Math.hypot(vx,vy)||1;const hit=Object.keys(p.at).some(z=>{if(me.includes(z))return false;const[qx,qy]=p.at[z],m=((qx-a[0])*vx+(qy-a[1])*vy)/l/l;return m>0&&m<1&&Math.abs((qx-a[0])*vy-(qy-a[1])*vx)/l<R+8});if(!hit)return 'L';const g=(a[0]+b[0])/2>340?-110:110,s=vy<0?-1:1;return `Q${(a[0]+b[0])/2+g*s*vy/l} ${(a[1]+b[1])/2-g*s*vx/l} `}
  function bar(A,jx,y){if(A.length>1)for(const[x,b]of A)L(`M${x} ${b}V${y}H${jx}`)}
  function bowl(A,jx,y){if(A.length===1)return L(`M${jx} ${y}L${A[0]}`);for(const[x,b]of A)L(`M${jx} ${y}C${jx} ${y+(b-y)*.55} ${x} ${y+(b-y)*.25} ${x} ${b}`)}});
 for(const x in p.at){const[a,b]=p.at[x],v=s[x],nm=p.n[x]??'';h+=`<g class="lamp" data-x="${x}" tabindex="0" role="button" aria-label="${esc(nm||'이름 없는 등')}, ${v===1?'밝음':v===0?'어둠':'모름'}"><circle cx="${a}" cy="${b}" r="30" fill="transparent"/>`;
  if(v===1)for(let i=0;i<12;i++){const c=Math.cos(i*Math.PI/6),d=Math.sin(i*Math.PI/6);h+=`<path d="M${a+c*(R+5)} ${b+d*(R+5)}L${a+c*(R+12)} ${b+d*(R+12)}" stroke="#f0a800" stroke-width="4" stroke-linecap="round"/>`}
  h+=`<circle cx="${a}" cy="${b}" r="${R}" fill="${v===1?'#ffd91f':v===0?'#1b1233':'#fff'}" stroke="${o.sel?.includes(x)?'#5426d9':'#1b1233'}" stroke-width="${o.sel?.includes(x)?8:4}"/>`;
  if(o.ask===x)h+=`<text x="${a}" y="${b+8}" text-anchor="middle" style="font-size:24px;stroke:none">?</text>`;
  if(nm){const T=!p.side&&!port[x+'t'],B=!p.side&&!port[x+'b'],up=T&&b>60,lo=!up&&B&&b<380,left=!p.side&&a<200,q=up?[a,b-42,'middle']:lo?[a,b+54,'middle']:left?[a-38,b+6,'end']:[a+38,b+6,'start'];h+=`<text x="${q[0]}" y="${q[1]}" text-anchor="${q[2]}">${esc(nm)}</text>`}h+='</g>'}
 svg.innerHTML=h}
