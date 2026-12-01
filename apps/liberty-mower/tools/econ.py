import asyncio, json, sys, random, time
from playwright.async_api import async_playwright
ROWS = json.load(open('plv.json'))   # lv -> [maxHp,dmg,base1..7]
NEXP = json.load(open('nexp.json'))
TW=[30,30,20,10,3,4,5]; QW=[50,30,15,5]; QR=[[1,3],[5,8],[10,13],[15,20]]
XR=[[1,2,2,3],[1,2,2,3,3,1],[1,1,2,2,3,3,4,4],[1,1,2,2,3,3,3,4,4,5,6,6]]
def wpick(w,r):
    x=r.randrange(sum(w)); n=0
    for i,v in enumerate(w):
        n+=v
        if x<n: return i
async def main(variant, days, runs, seed):
    r=random.Random(seed)
    import os
    sf=f'/home/claude/lm/st_{variant}_{seed}.json'
    S=json.load(open(sf)) if os.path.exists(sf) else dict(lv=1,exp=0,al=[0]*7,n=9,timer=0,coins=0,day=0,first=None,zero=0,maxzero=0,hist=[],log=[])
    deadline=time.time()+float(sys.argv[5])
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--use-gl=swiftshader','--enable-unsafe-swiftshader'])
        pg = await b.new_page(viewport={'width':390,'height':844})
        await pg.goto('file:///home/claude/lm/lm.html'); await pg.wait_for_timeout(800)
        await pg.evaluate("window.renderFrame=function(){}"); await pg.add_script_tag(path='sim.js')
        firstClear=S['first']; zero=S['zero']; maxzero=S['maxzero']
        print('day lv hp dmg armor move | runs:endT(seg) | pellets coins | alch used lvup | upgrades | coinStock')
        for d in range(S['day']+1,days+1):
            if time.time()>deadline: break
            fast = len(S['hist'])>=3 and all(h[0]==runs for h in S['hist'][-3:])
            ups=0; used=0; lvup=0; pel=0; cg=0; outs=[]
            def alchemy():
                nonlocal ups,used,lvup
                while S['n']>0:
                    t=wpick(TW,r); q=wpick(QW,r); S['timer']+=1; S['n']-=1
                    if q==3 and S['timer']<=10: q=2
                    elif q!=3 and S['timer']>=30: q=3
                    if q==3: S['timer']=0
                    L=r.choice([x for x in (S['lv'],S['lv']-1,S['lv']+1) if 1<=x<=99 and str(x) in ROWS])
                    v=int(ROWS[str(L)][2+t]*(1+r.randint(100*QR[q][0],100*QR[q][1])/1e4))
                    if v>S['al'][t]: S['al'][t]=v; used+=1; ups+=1
                    else:
                        S['exp']+=sum(XR[q])
                        while S['lv']<99 and S['exp']>=NEXP[S['lv']]:
                            S['exp']-=NEXP[S['lv']]; S['lv']+=1; lvup+=1; ups+=1
                            if str(S['lv']) not in ROWS: S['lv']+=1
            alchemy()
            for k in range(runs):
                if fast:
                    hp=sum(h[1] for h in S['hist'][-3:])//(3*runs); hc=sum(h[2] for h in S['hist'][-3:])//(3*runs)
                    pel+=hp; cg+=hc; S['n']+=hp; S['coins']+=hc; outs.append('W*'); alchemy(); continue
                L=ROWS[str(S['lv'])]; a=S['al']
                op=dict(maxHp=L[0]+a[0],damagePoint=L[1]+a[1],armor=a[2],moveSpeed=300+a[3]+100,restoreLife=.01*a[4],expBonus=1+1e-4*a[5],lucky=.1*a[6])
                await pg.evaluate("o=>Object.assign(OPLAYER,o)",op)
                mult=1.0; res=None; seg=0
                for (dur,cont) in ((360,False),(390,True),(400,True)):
                    res=await pg.evaluate("c=>{const r=SIM.run(c);return {t:r.t,won:r.won,state:r.state,coins:r.coins,pellets:r.pellets,hp:P.hp/P.maxHp,rev:r.revives}}",dict(policy='medium',dur=dur,cont=cont))
                    if res['state']=='result' and not res['won']: mult=0.5 if seg>0 else 1.0; break
                    seg+=1
                    if res['won'] or seg==3: 
                        if firstClear is None: firstClear=d
                        mult=1+0.5*(seg-1); break
                    if res['hp']<0.5: mult=1+0.5*(seg-1); break   # 血少就回家
                    
                ad=2 if variant=='ads' else 1
                wins=locals().get('wins',0)+(1 if (res['won'] or seg==3) else 0) if k else (1 if (res['won'] or seg==3) else 0)
                gp=int(res['pellets']*mult*ad); gc=int(res['coins']*mult*ad)
                pel+=gp; cg+=gc; S['n']+=gp; S['coins']+=gc; outs.append(f"{int(res['t'])}({seg})")
                alchemy()
            zero = zero+1 if ups==0 else 0; maxzero=max(maxzero,zero)
            if not fast: S['hist'].append([wins,pel,cg])
            L=ROWS[str(S['lv'])]
            line=(f"{d:2d} lv{S['lv']:2d} hp{L[0]+S['al'][0]:5d} dmg{L[1]+S['al'][1]:4d} ar{S['al'][2]:3d} mv{S['al'][3]:3d} | {' '.join(outs)} | +{pel} +{cg} | {used} {lvup} | {ups} | {S['coins']}")
            S['log'].append(line); S.update(day=d,first=firstClear,zero=zero,maxzero=maxzero); json.dump(S,open(sf,'w'))
        print('\n'.join(S['log']))
        print('day',S['day'],'firstClearDay',firstClear,'maxZeroUpgradeStreak',maxzero,'coinsUnspent',S['coins'])
        await b.close()
t=time.time(); asyncio.run(main(sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4]))); print('sec',round(time.time()-t))
