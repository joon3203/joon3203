"""core.js를 shell.html에 넣어 파일 하나로 만든다."""
import pathlib
h=pathlib.Path(__file__).parent
c=(h/'core.js').read_text('utf-8'); (h/'NOESIS_C_experiment.html').write_text((h/'shell.html').read_text('utf-8').replace('/*CORE*/',c),'utf-8')
