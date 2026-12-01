"""Run only the named Godot acceptance suites, in isolated saves, never publish."""
import argparse
import json
import subprocess
from pathlib import Path

APP = Path(__file__).resolve().parents[1]
SUITES = [('validate_rules',83,False,'rules-report.json'),
          ('validate_lesson',16,False,'lesson-report.json'),
          ('validate_chapter',58,False,'chapter-report.json'),
          ('validate_screen',56,True,'screen-render-report.json'),
          ('validate_chapter_render',48,True,'chapter-render-report.json'),
          ('validate_localization_store',349,True,'localization/report.json'),
          ('validate_claude_fixes',18,False,'claude-fixes-report.json'),
          ('validate_ios_lifecycle',5,False,'ios-lifecycle-report.json'),
          ('validate_daily',24,False,'daily-report.json'),
          ('validate_expansion',47,True,'expansion/report.json'),
          ('validate_store_entry',12,False,'store-entry-report.json'),
          ('validate_claude_r2',19,False,'claude-r2-report.json'),
          ('validate_art_r2',23,True,'art-r2-report.json'),
          ('validate_navigation',33,True,'navigation-report.json'),
          ('validate_claude_r3',4,True,'claude-r3-report.json'),
          ('validate_claude_iap',25,False,'claude-iap-report.json'),
          ('validate_codex_r3',166,True,'codex-r3-report.json'),
          ('validate_codex_r4',602,True,'codex-r4-report.json'),
          ('validate_codex_r5',376,True,'codex-r5-report.json')]

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument('--godot',required=True)
    parser.add_argument('--headless-only',action='store_true')
    args=parser.parse_args()
    output=APP/'qa/results';(output/'localization').mkdir(parents=True,exist_ok=True)
    version=subprocess.check_output([args.godot,'--version'],text=True).strip()
    if not version.startswith('4.4.1.'): raise SystemExit('Requires pinned Godot 4.4.1; found '+version)
    command=[args.godot,'--headless','--editor','--path',str(APP),'--import','--quit']
    with (output/'import.log').open('w') as log:
        imported=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=180)
    if imported.returncode: raise SystemExit('Import failed; see qa/results/import.log')
    entries=[]
    for name,count,render,report_path in SUITES:
        if args.headless_only and render:
            entries.append({'suite':name,'status':'not_run','expected_assertions':count,'reason':'headless-only excludes rendering'})
            continue
        command=[args.godot]+([] if render else ['--headless'])+['--path',str(APP),'--script',str(APP/'qa/tests'/f'{name}.gd')]
        report=output/report_path
        if report.exists(): report.unlink()
        with (output/(name+'.log')).open('w') as log:
            result=subprocess.run(command,stdout=log,stderr=subprocess.STDOUT,timeout=180)
        details=json.loads(report.read_text()) if report.exists() else {}
        passed=result.returncode==0 and details.get('count')==count and details.get('failures')==0
        entries.append({'suite':name,'status':'passed' if passed else 'failed','exit_code':result.returncode,'assertions':details.get('count'),'failures':details.get('failures'),'report':report_path})
        print(name,entries[-1]['status'],flush=True)
        if not passed:
            # Show why on the build machine (failed checks and the last log lines).
            for check in details.get('checks',[]) if isinstance(details.get('checks'),list) else []:
                if isinstance(check,dict) and check.get('status')=='failed': print('  FAILED CHECK:',check,flush=True)
            print(''.join((output/(name+'.log')).read_text(errors='replace').splitlines(True)[-40:]),flush=True)
            break
    summary={'engine':version,'suites':entries,'assertions_passed':sum(e.get('assertions',0) for e in entries if e['status']=='passed'),'all_suites_passed':len(entries)==len(SUITES) and all(e['status']=='passed' for e in entries),'physical_phone_test':'not_run','native_language_review':'not_run'}
    (output/'summary.json').write_text(json.dumps(summary,indent=2)+'\n')
    return 1 if any(e['status']=='failed' for e in entries) else 0

if __name__=='__main__': raise SystemExit(main())
