import math
C = dict(wOn=1.0, wLate=0.55, wPray=0.65, wRead=0.35, pagesFull=2.0, daysToBloom=21.0, loss=0.6, idle=0.5,
         half=5.0, healthy=0.8, maxDrop=0.05, maxRise=0.10, ewma0=0.8, miss=0.30,
         sprout=6.0, bud=22.0, opening=45.0, bloom=75.0, wilt=0.38, dead=0.08)
alpha = 1 - 0.5 ** (1 / C['half']); gain = 100 / C['daysToBloom']
def score(on, late, notyet, pages):
    pr = min(1.0, (on * C['wOn'] + late * C['wLate']) / 5); rd = min(1.0, pages / C['pagesFull'])
    s = C['wPray'] * pr + C['wRead'] * rd - C['miss'] * (notyet / 5)
    return max(-C['miss'], min(1.0, s))
def step(s, sc, has):
    g, v, e = s
    loss = (1 - max(sc, 0)) * C['loss'] * (1 if has else C['idle'])
    floor = C['sprout'] if g >= C['sprout'] else 0.0
    g = max(floor, min(100.0, g + max(sc, 0) * gain - loss))
    e = e + alpha * (sc - e)
    tgt = max(0.0, min(1.0, e / C['healthy']))
    v = v + max(-C['maxDrop'], min(C['maxRise'], tgt - v))
    return (g, max(0.0, min(1.0, v)), e)
def stage(g, v):
    if g < C['sprout']: return 'seed'
    if v < C['dead']: return 'DEAD'
    if v < C['wilt']: return 'WILT'
    if g < C['bud']: return 'sprout'
    if g < C['opening']: return 'bud'
    if g < C['bloom']: return 'opening'
    return 'bloom'
def run(days, s=None):
    s = s or (0.0, 1.0, C['ewma0'])
    for (on, late, ny, pg) in days: s = step(s, score(on, late, ny, pg), (on + late + ny + pg) > 0)
    return s
P = lambda s: "g=%.1f v=%.3f e=%.3f %s" % (s[0], s[1], s[2], stage(s[0], s[1]))
perfect=(5,0,0,2); ontime=(5,0,0,0); late=(0,5,0,0); none=(0,0,0,0); allno=(0,0,5,0); noread_late=(0,5,0,0)
print("scores", round(score(5,0,0,2),3), round(score(5,0,0,0),3), round(score(0,5,0,0),3), round(score(0,0,5,0),3), round(score(0,0,0,60),3))
for name, d in [("perfect21",[perfect]*21),("perfect30",[perfect]*30),("ontime_noread45",[ontime]*45),("late_only60",[late]*60),
                ("silence25",[perfect]*30+[none]*25),("silence40",[perfect]*30+[none]*40),("allno30",[perfect]*30+[allno]*30),
                ("allno20",[perfect]*30+[allno]*20),("recover_from_dead",[perfect]*30+[none]*40+[ontime]*3),
                ("recover_dead_8d",[perfect]*30+[none]*40+[perfect]*8),("recover_dead_20d",[perfect]*30+[none]*40+[perfect]*20),
                ("bad1",[perfect]*20+[none]),("bad1b",[perfect]*20),("seed3",[perfect]*3),("idle20_pages60",[none]*20+[(0,0,0,60)]),
                ("mixed_3ontime_1page",[(3,0,0,1)]*40),("noread_ontime_vit",[ontime]*60)]:
    s=run(d); print(f"{name:22s}", P(s))
