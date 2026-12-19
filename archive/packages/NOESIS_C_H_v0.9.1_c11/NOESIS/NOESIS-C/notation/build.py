"""gyeol.js를 shell.html에 넣는다."""
import pathlib
h=pathlib.Path(__file__).parent
(h/'gyeol.html').write_text((h/'shell.html').read_text('utf-8').replace('/*CORE*/',(h/'gyeol.js').read_text('utf-8')),'utf-8')
