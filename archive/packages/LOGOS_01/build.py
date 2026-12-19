from pathlib import Path as P
P('LOGOS_01.html').write_text(P('shell.html').read_text().replace('/*core*/',P('core.js').read_text()).replace('/*cases*/',P('cases.js').read_text()))
