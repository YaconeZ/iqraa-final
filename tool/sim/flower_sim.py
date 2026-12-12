import math
C = dict(wOn=1.0, wLate=0.55, wPray=0.7, wRead=0.3, pagesFull=2.0, daysToBloom=28.0,
         loss=0.6, idle=0.5, half=5.0, healthy=0.5, maxDrop=0.04, maxRise=0.10, ewma0=0.6,
         sprout=6.0, bud=22.0, opening=45.0, bloom=75.0, wiltStart=0.5)
alpha = 1 - 0.5 ** (1 / C['half'])
gain = 100 / C['daysToBloom']

def day_score(on, late, pages):
    pr = min(1.0, (on * C['wOn'] + late * C['wLate']) / 5)
    rd = min(1.0, pages / C['pagesFull'])
    return max(0.0, min(1.0, C['wPray'] * pr + C['wRead'] * rd))

def step(s, score, has_data):
    g, v, e = s
    loss = (1 - score) * C['loss'] * (1 if has_data else C['idle'])
    floor = C['sprout'] if g >= C['sprout'] else 0.0
    g = max(floor, min(100.0, g + score * gain - loss))
    e = e + alpha * (score - e)
    tgt = max(0.0, min(1.0, e / C['healthy']))
    v = v + max(-C['maxDrop'], min(C['maxRise'], tgt - v))
    return (g, v, e)

def stage(g, v):
    if g < C['sprout']: return 'seed'
    if v < C['wiltStart']: return 'WILT'
    if g < C['bud']: return 'sprout'
    if g < C['opening']: return 'bud'
    if g < C['bloom']: return 'opening'
    return 'bloom'

def run(name, days):
    s = (0.0, 1.0, C['ewma0']); out = []; last = None
    for i, (on, late, pg) in enumerate(days):
        has = (on + late + pg) > 0
        s = step(s, day_score(on, late, pg), has)
        st = stage(s[0], s[1])
        if st != last: out.append(f"d{i+1}:{st}(g={s[0]:.1f},v={s[1]:.2f})"); last = st
    print(f"{name}: final g={s[0]:.1f} v={s[1]:.2f} e={s[2]:.2f} -> {stage(s[0], s[1])}"); print("   ", " ".join(out))
    return s

good = (5, 0, 2); typical = (5, 0, 0); late = (0, 5, 0); mid = (3, 1, 1); none = (0, 0, 0)
run("1 dia tipico x40", [typical] * 40)
run("2 todo tarde x40", [late] * 40)
run("3 perfecto30+abandono60", [good] * 30 + [none] * 60)
run("4 abandono 60 y recuperacion 15", [good] * 30 + [none] * 60 + [typical] * 15)
s = run("5 20 idle + 1 dia lectura enorme (60 pags)", [none] * 20 + [(0, 0, 60)])
run("6 20 buenos + 1 dia malo", [typical] * 20 + [none] + [typical] * 2)
run("7 mitad de rezos 3/5 x40", [(3, 0, 0)] * 40)
# preview de 'hoy' no debe bajar nada
print("alpha", round(alpha, 4), "gain", round(gain, 2))
