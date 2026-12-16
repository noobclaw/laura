"""Link the game's named imports into a classic script for iOS and file previews."""
import base64
import json
import re
from check_l10n import ROOT

src=ROOT/'src'


def classic_script(config):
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
            # The classic entry point has no network translation loader.
            text,count=re.subn(r'^async function loadStrings\(\)\{\n.*?^\}$',
                'function loadStrings(){return parseStrings(window.platform.inlineStrings)}',
                text,flags=re.M|re.S)
            if count!=1:raise ValueError('Expected one language loader in main.js')
        modules[name]=f'modules[{json.dumps(name)}]=(()=>{{\n{text}\nreturn {{{",".join(public)}}}\n}})();'
        return name

    link(src/'ui/main.js')
    table=json.dumps((src/'ui/strings.txt').read_text('utf8')).replace('<',r'\u003c')
    script=("'use strict';\n"+config.strip()+";\nwindow.platform.inlineStrings="+table+
            ";\n(()=>{\nconst modules={};\n"+'\n'.join(modules.values())+"\n})();\n")
    if re.search(r'^(import|export)\s|\bfetch\s*\(|</script',script,re.M|re.I):
        raise ValueError('Classic game script must be self-contained')
    return script


def classic_html(script_tag):
    html=(src/'index.html').read_text('utf8')
    original='<script src="./config.js"></script>\n<script type="module" src="./ui/main.js"></script>'
    if html.count(original)!=1:raise ValueError('Unexpected game script tags')
    return html.replace(original,script_tag)


if __name__=='__main__':
    script=classic_script((src/'config.js').read_text('utf8'))
    html=classic_html('<script>'+script+'</script>')
    html=html.replace('./favicon.png','data:image/png;base64,'+base64.b64encode((src/'favicon.png').read_bytes()).decode())
    html=html.replace('<link rel="stylesheet" href="./ui/game.css">',
                      '<style>'+ (src/'ui/game.css').read_text('utf8')+'</style>')
    (ROOT/'qa').mkdir(exist_ok=True)
    (ROOT/'qa/play.html').write_text(html,encoding='utf8')
