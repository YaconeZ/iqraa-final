"""Simulación del motor de la flor (v0.11): el CRECIMIENTO depende del tiempo (48 h hasta la flor plena);
los HÁBITOS solo mueven la vitalidad (colores vivos / marchitarse / morir y recuperarse)."""
C = dict(growthHours=48.0, grace=2, wOn=1.0, wLate=0.55, wPray=0.65, wRead=0.35, pagesFull=2.0, half=5.0, healthy=0.8,
         maxDrop=0.05, maxRise=0.10, ewma0=0.8, miss=0.30, sprout=6.0, bud=22.0, opening=45.0, bloom=75.0, wilt=0.38, dead=0.08)
alpha = 1 - 0.5 ** (1 / C['half'])
def growth(hours): return max(0.0, min(100.0, hours / C['growthHours'] * 100))
def score(on, late, notyet, pages):
    pr = min(1.0, (on * C['wOn'] + late * C['wLate']) / 5); rd = min(1.0, pages / C['pagesFull'])
    return max(-C['miss'], min(1.0, C['wPray'] * pr + C['wRead'] * rd - C['miss'] * (notyet / 5)))
def step(s, sc):
    v, e = s
    e = e + alpha * (sc - e); tgt = max(0.0, min(1.0, e / C['healthy']))
    return (max(0.0, min(1.0, v + max(-C['maxDrop'], min(C['maxRise'], tgt - v)))), e)
def run(days):
    s = (1.0, C['ewma0'])
    for i, d in enumerate(days):
        if i < C['grace']: continue          # los 2 primeros días los hábitos aún no afectan
        s = step(s, score(*d))
    return s
def stage(g, v):
    if g < C['sprout']: return 'seed'
    if v < C['dead']: return 'DEAD'
    if v < C['wilt']: return 'WILT'
    return 'sprout' if g < C['bud'] else 'bud' if g < C['opening'] else 'opening' if g < C['bloom'] else 'bloom'
if __name__ == "__main__":
    perfect=(5,0,0,2); ontime=(5,0,0,0); late=(0,5,0,0); none=(0,0,0,0); allno=(0,0,5,0)
    print("crecimiento por horas:", {h: (round(growth(h),1), stage(growth(h),1.0)) for h in (0,3,5,12,24,36,48,72)})
    for n,d in [("perfect21",[perfect]*21),("ontime45",[ontime]*45),("late60",[late]*60),
                ("30p+15idle",[perfect]*30+[none]*15),("30p+40idle",[perfect]*30+[none]*40),
                ("20p+bad",[perfect]*20+[none]),("20p",[perfect]*20),
                ("20idle+60pages",[none]*20+[(0,0,0,60)]),("20idle+idle",[none]*20+[none]),
                ("30p+20allno",[perfect]*30+[allno]*20),("30p+20idle",[perfect]*30+[none]*20),
                ("dead+3ontime",[perfect]*30+[none]*40+[ontime]*3),("dead+8perfect",[perfect]*30+[none]*40+[perfect]*8),
                ("2days_allno",[allno]*2),("5days_allno",[allno]*5)]:
        v,e=run(d); print(f"{n:16s} v={v:.3f} e={e:.3f} {stage(100,v)}")
