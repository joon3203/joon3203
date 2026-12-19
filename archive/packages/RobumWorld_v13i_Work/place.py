import struct as s,ctypes as c,sys,collections
from ctypes.util import find_library
raw=open(sys.argv[1],'rb').read()
u=lambda b,i=0:s.unpack_from('<I',b,i)[0]
def st(b,i):
 n=u(b,i);return b[i+4:i+4+n].decode(errors='replace'),i+4+n
def arr(b,n):
 return [int.from_bytes(b[i::n][:4],'big') for i in range(n)]
def refs(b,n):
 import itertools
 return list(itertools.accumulate((x>>1)^-(x&1) for x in arr(b,n)))
chunks=[];i=32;classes={};ids={};P={};C={};par={}
while i<len(raw):
 start=i;t,l,n,_=s.unpack_from('<4sIII',raw,i);i+=16;b=raw[i:i+(l or n)];i+=len(b)
 if l:
  out=c.create_string_buffer(n)
  assert (c.CDLL(find_library('zstd') or 'libzstd.so').ZSTD_decompress(out,n,b,l) if b.startswith(b'\x28\xb5') else c.CDLL(find_library('lz4') or 'liblz4.so.1').LZ4_decompress_safe(b,out,l,n))==n
  b=out.raw
 chunks.append((t,b,raw[start:i]))
 if t==b'INST':
  k=u(b);name,j=st(b,4);classes[k]=name;num=u(b,j+1);ids[k]=refs(b[j+5:j+5+4*num],num)
  for r in ids[k]:C[r]=name;P[r]={}
 if t==b'PROP':
  k=u(b);name,j=st(b,4);ty=b[j];d=b[j+1:];num=len(ids[k])
  if ty==1 and name in ['Name','Source','Value','Text']:
   h=0
   for r in ids[k]:P[r][name],h=st(d,h)
 if t==b'PRNT':
  n=u(b,1);par=dict(zip(refs(b[5:5+n*4],n),refs(b[5+n*4:],n)))
def path(r):return (path(par[r])+'/' if par[r]>=0 else '')+P[r].get('Name',C[r])
from pathlib import Path
# 로범월드 소스 모듈만 반영하고 공용 코어와 모든 에셋을 그대로 둔다.
def filename(r):
 for key,value in [('StarterPlayer/StarterPlayerScripts/Game/','Client/'),('ReplicatedStorage/Game/','Shared/'),('ServerScriptService/Game/','Server/')]:
  if path(r).startswith(key):
   return Path('src')/(path(r).replace(key,value,1)+'.luau')
 return None
files={r:filename(r) for r in P if 'Source' in P[r] and filename(r)}
if len(sys.argv)==2:
 for r,f in files.items():
  f.parent.mkdir(parents=True,exist_ok=True)
  f.write_text(P[r]['Source'])
 print('추출',len(files))
else:
 dest=Path(sys.argv[2])
 assert dest.resolve()!=Path(sys.argv[1]).resolve()
 changed={r:f.read_text() for r,f in files.items() if f.is_file() and f.read_text()!=P[r]['Source']}
 assert all(a.startswith('--!strict') and len(a)>100 for a in changed.values())
 def pack(n):return s.pack('<I',n)
 def string(a):
  data=a.encode();return pack(len(data))+data
 out=raw[:32]
 for t,b,orig in chunks:
  if t==b'PROP' and st(b,4)[0]=='Source' and any(r in changed for r in ids[u(b)]):
   d=b[:st(b,4)[1]+1]+b''.join(string(changed.get(r,P[r]['Source'])) for r in ids[u(b)])
   out+=t+pack(0)+pack(len(d))+pack(0)+d
  else:out+=orig
 dest.write_bytes(out)
 print('변경',*[str(files[r]) for r in changed])
 sys.argv[1]=str(dest)
 check={}
 exec(open(__file__).read().split('from pathlib import Path')[0],check)
 assert par==check['par'] and C==check['C']
 for r,p in P.items():
  if 'Source' in p:assert check['P'][r]['Source']==changed.get(r,p['Source'])
 print('검증',len(P),len(changed))
