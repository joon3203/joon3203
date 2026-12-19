from pathlib import Path as P
engine=P('core.js').read_text()+'\n'+P('language.js').read_text()
P('noesis.js').write_text(engine)
P('NOESIS_091.html').write_text(P('shell.html').read_text().replace('/*ENGINE*/',engine+'\n'+P('examples.js').read_text()))
