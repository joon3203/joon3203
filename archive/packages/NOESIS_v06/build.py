from pathlib import Path
Path('NOESIS_06.html').write_text(Path('shell.html').read_text().replace('//CORE',Path('core.js').read_text()))
