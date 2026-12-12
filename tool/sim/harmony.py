import math, itertools, colorsys
PAL = [("rosa","E88BAA"),("rojo","D94B55"),("blanco","F4F0E8"),("amarillo","F4CE54"),("naranja","ED9852"),
("violeta","9870C9"),("lila","C5A0DE"),("azul","719CD9"),("turquesa","55C7C0"),("coral","F08079"),
("magenta","CF579E"),("lavanda","A99BEA"),("melocoton","F5B89B"),("champan","E8D2A0"),("carmesi","A9274E"),
("indigo","5058A8"),("borgona","702B48"),("esmeralda","278B66"),("zafiro","285DAA"),("rubi","B51E3C"),
("orquidea","B65BCB"),("aguamarina","83D8C8"),("granate","713047"),("dorado","D4AD45")]
def rgb(h): return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
def hsl(h):
    r,g,b=rgb(h); hh,l,s=colorsys.rgb_to_hls(r,g,b); return hh*360,s,l
def lab(h):
    def lin(c): return c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4
    r,g,b=[lin(c) for c in rgb(h)]
    x=(0.4124*r+0.3576*g+0.1805*b)/0.95047; y=(0.2126*r+0.7152*g+0.0722*b); z=(0.0193*r+0.1192*g+0.9505*b)/1.08883
    f=lambda t: t**(1/3) if t>0.008856 else 7.787*t+16/116
    fx,fy,fz=f(x),f(y),f(z); return 116*fy-16,500*(fx-fy),200*(fy-fz)
def dE(a,b):
    A,B=lab(a),lab(b); return math.sqrt(sum((p-q)**2 for p,q in zip(A,B)))
def hd(a,b):
    d=abs(hsl(a)[0]-hsl(b)[0])%360; return min(d,360-d)
NEUTRAL={"blanco","champan"}
NATURAL_FAR={frozenset(p) for p in [("violeta","amarillo"),("violeta","dorado"),("lila","amarillo"),("lila","champan"),
 ("lavanda","champan"),("lavanda","amarillo"),("azul","champan"),("indigo","dorado")]}
d=dict(PAL)
MIN_DE=9.0; MAX_HUE=55.0
def pair_ok(n1,n2):
    a,b=d[n1],d[n2]
    if n1==n2: return False
    if dE(a,b)<MIN_DE: return False
    if "blanco" in (n1,n2): return True
    if n1 in NEUTRAL or n2 in NEUTRAL:
        other=n2 if n1 in NEUTRAL else n1
        # el champán (neutro cálido) acompaña a matices cálidos o violáceos
        h=hsl(d[other])[0]
        return (h<=75 or h>=240) 
    if frozenset((n1,n2)) in NATURAL_FAR: return True
    return hd(a,b)<=MAX_HUE
names=[n for n,_ in PAL]
pairs=[p for p in itertools.combinations(names,2) if pair_ok(*p)]
print("pares ok:",len(pairs),"de 276")
def tri_ok(t):
    if not all(pair_ok(a,b) for a,b in itertools.combinations(t,2)): return False
    chroma=[n for n in t if n not in NEUTRAL]
    if len(chroma)>=2:
        hs=[hsl(d[n])[0] for n in chroma]
        # extensión angular mínima que cubre los tonos
        hs.sort(); gaps=[(hs[(i+1)%len(hs)]-hs[i])%360 for i in range(len(hs))]
        span=360-max(gaps) if len(hs)>1 else 0
        if span>110: return False
    return True
tris=[t for t in itertools.combinations(names,3) if tri_ok(t)]
print("tríos ok:",len(tris),"de 2024")
bad=[p for p in pairs if hd(d[p[0]],d[p[1]])>55 and "blanco" not in p]
print("pares lejanos permitidos:",bad)
for a,b in [("rosa","magenta"),("rojo","turquesa"),("amarillo","violeta"),("azul","naranja"),("rojo","verde") if False else ("rojo","esmeralda"),("lila","violeta"),("blanco","azul"),("rosa","champan"),("coral","melocoton"),("azul","turquesa"),("borgona","melocoton")]:
    print(a,b,pair_ok(a,b))
