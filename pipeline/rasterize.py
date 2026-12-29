"""Bake source art for Godot with the same Canvas and WebAudio operations as the web build."""
import base64, os, sys, wave
from pathlib import Path
from playwright.sync_api import sync_playwright
root=Path(__file__).resolve().parent
assets=root.parent/'assets'
if os.name=='nt':
    os.environ.setdefault('PLAYWRIGHT_BROWSERS_PATH',str(Path.home()/'AppData/Local/ms-playwright'))
with sync_playwright() as pw:
    browser=pw.chromium.launch(headless=True,args=['--enable-unsafe-swiftshader'])
    page=browser.new_page()
    page.on('console',lambda m: print(m.text) if m.type=='error' else None)
    page.add_script_tag(path=str(root/'tmp/generate.js'))
    only_officer='--officer' in sys.argv
    only_polar='--polar' in sys.argv
    only_seismic='--seismic' in sys.argv
    art=page.evaluate('paintPolar()' if only_polar else 'paintSeismic()' if only_seismic else 'paintOfficer()' if only_officer else 'paintAll()')
    for name,uri in art.items():
        header,b64=uri.split(',',1)
        path=assets/'hud'/(name+('.jpg' if 'jpeg' in header else '.png'))
        path.parent.mkdir(exist_ok=True,parents=True)
        path.write_bytes(base64.b64decode(b64))
    print('Art',len(art),flush=True)
    cues={} if only_officer else page.evaluate('polarAudio()' if only_polar else 'seismicAudio()' if only_seismic else 'audioAll()')
    for name,b64 in cues.items():
        path=assets/'audio'/(name+'.wav')
        path.parent.mkdir(exist_ok=True,parents=True)
        with wave.open(str(path),'wb') as f:
            f.setnchannels(1)
            f.setsampwidth(2)
            f.setframerate(44100)
            f.writeframes(base64.b64decode(b64))
    print('Audio',len(cues))
    browser.close()
