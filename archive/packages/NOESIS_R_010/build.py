from pathlib import Path as P
import base64
P('NOESIS_R_010.html').write_text(P('lab.html').read_text().replace('/*ENGINE*/',P('engine.js').read_text()).replace('OLDAPP',base64.b64encode(P('NOESIS_R_092.html').read_bytes()).decode()))
