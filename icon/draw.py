import math,os
BG='<linearGradient id="g{k}" x1="0.1" y1="0" x2="0.6" y2="1"><stop offset="0" stop-color="#2F8CFF"/><stop offset=".48" stop-color="#1450D8"/><stop offset="1" stop-color="#0A1E6E"/></linearGradient>'
def lerp(a,b,t): return (a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t)
def ribbons(hemA,hemB,bulge,waistA,waistB,s1,s2,n=3,scallop=34):
    """n лент от талии к подолу. Края — кубические кривые, подол каждой ленты — своя дуга."""
    def hem(t):
        p=lerp(hemA,hemB,t); nx,ny=(hemB[1]-hemA[1]),-(hemB[0]-hemA[0]); L=math.hypot(nx,ny); b=bulge*4*t*(1-t)
        return (p[0]+nx/L*b,p[1]+ny/L*b)
    E=[]
    for i in range(n+1):
        t=i/n; w=lerp(waistA,waistB,t); h=hem(t)
        c1=lerp(s1[0],s1[1],t); c2=lerp(s2[0],s2[1],t)
        E.append((w,(w[0]+c1[0],w[1]+c1[1]),(h[0]+c2[0],h[1]+c2[1]),h))
    out=[]
    f=lambda p:f"{p[0]:.1f} {p[1]:.1f}"
    for i in range(n):
        a,b=E[i],E[i+1]
        m=hem((i+.5)/n); mid=lerp(a[3],b[3],.5); L=math.hypot(m[0]-mid[0],m[1]-mid[1]) or 1
        nx,ny=(b[3][1]-a[3][1]),-(b[3][0]-a[3][0]); K=math.hypot(nx,ny)
        q=(m[0]+nx/K*scallop,m[1]+ny/K*scallop)
        out.append(f"M{f(a[0])} C{f(a[1])} {f(a[2])} {f(a[3])} Q{f(q)} {f(b[3])} C{f(b[2])} {f(b[1])} {f(b[0])} Z")
    return out
# Буква U, чья правая стойка уходит в юбку из трёх лент: три языка.
COL=["#FFF6E2","#FFD028","#5CC8FF"]
SKIRT=dict(hemA=(975,470),hemB=(590,915),bulge=88,waistA=(668,430),waistB=(560,765),s1=((6,235),(40,60)),s2=((-150,170),(-90,-20)))
# Готовый контур, а не обводка: у обводки эффект стекла рисует линию между кончиками.
LET='<path d="M237 262 A63 63 0 0 1 363 262 V566 A113 113 0 0 0 589 566 V262 A63 63 0 0 1 715 262 V566 A239 239 0 0 1 237 566 Z" fill="#FFF6E2"/>'
T='translate(-62 -46) rotate(-6 512 512) translate(512 512) scale(1.03) translate(-512 -512)'
def flat(k,s):
    g=''.join(f'<path d="{p}" fill="{c}"/>' for p,c in reversed(list(zip(ribbons(**SKIRT),COL))))
    return f'<svg width="{s}" height="{s}" viewBox="0 0 1024 1024" xmlns="http://www.w3.org/2000/svg"><defs>{BG.format(k=k)}</defs><rect width="1024" height="1024" rx="230" fill="url(#g{k})"/><g transform="{T}">{g}{LET}</g></svg>'
if __name__=='__main__':   # слои для Icon Composer
    A=os.path.join(os.path.dirname(os.path.abspath(__file__)),'AppIcon.icon','Assets')
    r=ribbons(**SKIRT)
    W='<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{}</svg>'
    w=lambda n,b: open(os.path.join(A,n),'w').write(W.format(b))
    w('0-back.svg',f'<defs>{BG.format(k="")}</defs><rect width="1024" height="1024" fill="url(#g)"/>')
    for n,i in (('1-sky',2),('2-yellow',1)): w(n+'.svg',f'<g transform="{T}"><path d="{r[i]}" fill="{COL[i]}"/></g>')
    w('3-letter.svg',f'<g transform="{T}"><path d="{r[0]}" fill="{COL[0]}"/>{LET}</g>')
