"""Optional local MLX-LM strategy worker. No model download by default."""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from time import monotonic
from policy import MODES

class Strategy:
    def __init__(self,path=None,generate=None):
        self.pool=ThreadPoolExecutor(1)
        self.job=None
        self.accepted=self.rejected=0
        if generate is None:
            if not path or not Path(path).is_dir():
                raise ValueError('Pass an existing local MLX model directory')
            generate=self.pool.submit(self.load,path).result()
        self.generate=generate

    @staticmethod
    def load(path):
        from mlx_lm import load,generate
        model,tok=load(path)
        def complete(prompt):
            chat=tok.apply_chat_template([dict(role='user',content=prompt)],
                                          add_generation_prompt=True,tokenize=False)
            return generate(model,tok,prompt=chat,max_tokens=8,verbose=False)
        return complete

    def request(self,w,s):
        if self.job is not None: return
        i,e=4*s,4*(1-s)
        prompt=('Choose a lane plan for the next 10 ticks. Answer with only one word: '
                'freeze (last hits), push (clear wave), pressure (trade), reset (heal). '
                f'Own/enemy HP {w.hp[i]}/{w.hp[e]}, towers {w.hp[i+1]}/{w.hp[e+1]}, '
                f'wave HP {sum(w.hp[i+2:i+4])}/{sum(w.hp[e+2:e+4])}, '
                f'CS {w.cs[s]}/{w.cs[1-s]}, distance {abs(w.x[i]-w.x[e])}.')
        self.start=monotonic()
        self.job=self.pool.submit(self.generate,prompt)

    def poll(self,default):
        if self.job is None or not self.job.done(): return default
        job,self.job=self.job,None
        try: word=job.result().strip().lower()
        except Exception as exc:
            print('Strategy error:',exc)
            word=''
        if word in MODES and monotonic()-self.start<2:
            self.accepted+=1
            return word
        self.rejected+=1
        return default

    def close(self):
        self.pool.shutdown()
