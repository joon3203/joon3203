"""core.js를 shell.html에 넣는다."""
import pathlib
h=pathlib.Path(__file__).parent
(h/'NOESIS_C_compile.html').write_text((h/'shell.html').read_text('utf-8').replace('/*CORE*/',(h/'core.js').read_text('utf-8')),'utf-8')
