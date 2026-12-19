"""계산과 자료를 껍데기에 넣어 index.html(강의)과 try.html(5분 실험)을 만든다."""
import pathlib
h=pathlib.Path(__file__).parent
out=h.parent if (h.parent/'og.png').exists() else h
def make(shell,name,*js):(out/name).write_text((h/shell).read_text('utf-8').replace('/*CORE*/','\n'.join((h/f).read_text('utf-8') for f in js)),'utf-8')
make('shell.html','index.html' if out!=h else 'bitgyeol.html','bit.js','grow.js','lecture.js','draw.js')
make('try_shell.html','try.html','items.js','draw.js')
make('sky_shell.html','sky.html','bit.js','sky.js')
