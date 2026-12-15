"""Link the local ES modules into a file:// preview, without a build dependency."""
import base64
import json
import re
from pathlib import Path
from check_l10n import ROOT

src=ROOT/'src'
modules={}
def link(path):
    path=path.resolve()
    name=path.relative_to(src).as_posix()
    if name in modules:return name
    text=path.read_text('utf8')
    def require(m):
        dep=link(path.parent/m.group(2))
        return f'const {{{m.group(1)}}}=modules[{json.dumps(dep)}]'
    text=re.sub(r"^import \{([^}]+)\} from '([^']+)'",require,text,flags=re.M)
    public=re.findall(r'^export (?:const|function) (\w+)',text,re.M)
    text=re.sub('^export ','',text,flags=re.M)
    if name=='ui/main.js':
        table=json.dumps((src/'ui/strings.txt').read_text('utf8'))
        text=text.replace("(await (await fetch('./ui/strings.txt')).text())",table)
    modules[name]=f'modules[{json.dumps(name)}]=(()=>{{\n{text}\nreturn {{{",".join(public)}}}\n}})();'
    return name

if __name__=='__main__':
    link(src/'ui/main.js')
    html=(src/'index.html').read_text('utf8')
    html=html.replace('./favicon.png','data:image/png;base64,'+base64.b64encode((src/'favicon.png').read_bytes()).decode())
    html=html.replace('<link rel="stylesheet" href="./ui/game.css">',
                      '<style>'+ (src/'ui/game.css').read_text('utf8')+'</style>')
    html=html.replace('<script src="./config.js"></script>',
                      '<script>'+ (src/'config.js').read_text('utf8')+'</script>')
    script="'use strict';const modules={};\n"+'\n'.join(modules.values())
    assert '</script' not in script and 'await fetch(' not in script
    html=html.replace('<script type="module" src="./ui/main.js"></script>','<script>'+script+'</script>')
    (ROOT/'qa').mkdir(exist_ok=True)
    (ROOT/'qa/play.html').write_text(html,encoding='utf8')
