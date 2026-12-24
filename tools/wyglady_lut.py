# Wyglady z programu (Fotografia > Wyglad z pliku LUT): 10 tablic 3D zrobionych
# od zera, siatka 33, kolory w sRGB 0..1. Uruchomic z katalogu Delphi:
#   python tools/wyglady_lut.py           -> wyglady\*.lut (16 bitow, R zmienia sie najszybciej)
#   brcc32 wyglady.rc                     -> wyglady.RES (uLut3D.pas)
#   python tools/wyglady_lut.py --cube    -> tez pliki .cube do ogladania
# Kody = uLut3D.cLutBuiltins; nie zmieniac, zapisane sa w makrach.
import numpy as np, os, sys
N=33; ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT=os.path.join(ROOT,'wyglady'); CUBE=os.path.join(ROOT,'tools','tmp','lut_wyglady','cube')
W=np.array([.2126,.7152,.0722])
def Y(c): return (c@W)[...,None]
def sat(c,s): y=Y(c); return y+(c-y)*s
def vib(c,s):   # nasycenie mocniej tam, gdzie kolor slaby
    d=c.max(-1,keepdims=True)-c.min(-1,keepdims=True); return sat(c,1+s*(1-d))
def curve(c,xs,ys):   # gladka krzywa monotoniczna (Fritsch-Carlson)
    xs=np.array(xs,float); ys=np.array(ys,float); h=np.diff(xs); d=np.diff(ys)/h
    m=np.r_[d[0],[0 if a*b<=0 else 2*a*b/(a+b) for a,b in zip(d[:-1],d[1:])],d[-1]]
    c=np.clip(c,0,1); i=np.clip(np.searchsorted(xs,c,'right')-1,0,len(h)-1); t=(c-xs[i])/h[i]
    return ys[i]*(2*t**3-3*t**2+1)+h[i]*m[i]*(t**3-2*t**2+t)+ys[i+1]*(3*t**2-2*t**3)+h[i]*m[i+1]*(t**3-t**2)
def tone(c,sh,hi,mid=(0,0,0)):   # zabarwienie cieni, swiatel, poltonow
    y=np.clip(Y(c),0,1)
    return c+np.array(sh)*(1-y)**2*(y*4).clip(0,1)+np.array(hi)*y**2*((1-y)*6).clip(0,1)+np.array(mid)*4*y*(1-y)
def hue(c,centre,width,shift,s=1.0):   # obrot barwy w wybranym zakresie, jasnosc zostaje
    mx=c.max(-1);mn=c.min(-1);d=mx-mn; r,g,b=c[...,0],c[...,1],c[...,2]; q=np.where(d<1e-9,1,d)
    h=np.where(mx==r,((g-b)/q)%6,np.where(mx==g,(b-r)/q+2,(r-g)/q+4))*60; h=np.where(d<1e-9,0,h)
    a=np.abs((h-centre+180)%360-180); w=np.where(a<width,.5+.5*np.cos(np.pi*a/width),0)*np.clip(d*4,0,1)
    h2=((h+shift*w)%360)/60; x=1-np.abs(h2%2-1); z=np.zeros_like(x); o=np.ones_like(x); k=h2.astype(int)%6
    t=np.array([[o,x,z],[x,o,z],[z,o,x],[z,x,o],[x,z,o],[o,z,x]],dtype=object)
    out=np.stack([np.choose(k,[t[j][ch] for j in range(6)]).astype(float) for ch in range(3)],-1)*d[...,None]+mn[...,None]
    out=out+(Y(c)-Y(out)); return sat(out,(1+(s-1)*w)[...,None])
S=lambda c,k:curve(c,[0,.25,.5,.75,1],[0,.25-k,.5,.75+k,1])
L={
'Wyblakła odbitka':lambda c:curve(tone(sat(c,.72),(.02,.0,.025),(.03,.015,-.06),(.02,.008,-.02)),[0,.25,.5,.75,1],[.11,.31,.535,.75,.94]),
'Stonowany film':lambda c:tone(sat(curve(c,[0,.25,.5,.75,1],[.025,.235,.47,.725,.965]),.55),(-.012,.008,.012),(.018,.012,-.02)),
'Ciepły wieczór':lambda c:tone(vib(S(c,.012),.12),(.02,0,-.012),(.05,.012,-.085),(.045,.01,-.055)),
'Chłodny poranek':lambda c:tone(sat(curve(c,[0,.5,1],[.03,.53,.99]),.82),(-.02,.004,.04),(-.03,.002,.012),(-.028,.004,.032)),
'Turkus i pomarańcz':lambda c:tone(hue(hue(S(c,.025),215,70,-22,1.05),30,45,-3,1.12),(-.085,.02,.07),(.07,.015,-.075),(.02,.0,-.02)),
'Matowa czerń':lambda c:curve(sat(c,.9),[0,.12,.3,.6,1],[.1,.165,.31,.61,.965]),
'Barwny slajd':lambda c:vib(S(c,.045),.38),
'Złota jesień':lambda c:tone(hue(S(c,.01),105,70,-58,1.15),(.016,.002,-.014),(.032,.01,-.05),(.025,.006,-.035)),
'Pastele':lambda c:curve(sat(c,.78),[0,.25,.5,.75,1],[.1,.4,.655,.845,.985]),
'Surowe srebro':lambda c:(lambda s:tone(s,(-.004,0,.008),(0,0,0)))(sat(S(c,.06),.38)),
}
g=np.linspace(0,1,N); B,G,R=np.meshgrid(g,g,g,indexing='ij'); GRID=np.stack([R,G,B],-1)
def table(n): return np.clip(L[n](GRID.copy()),0,1)
KOD={'Wyblakła odbitka':'FADED','Stonowany film':'MUTED','Matowa czerń':'MATTE','Surowe srebro':'SILVER',
'Barwny slajd':'SLIDE','Ciepły wieczór':'WARM','Chłodny poranek':'COOL','Turkus i pomarańcz':'TEAL',
'Złota jesień':'AUTUMN','Pastele':'PASTEL'}
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True)
    for n in L:
        t=table(n).reshape(-1,3)
        (t*65535).round().astype('<u2').tofile(os.path.join(OUT,KOD[n]+'.lut'))
        if '--cube' in sys.argv:
            os.makedirs(CUBE,exist_ok=True)
            with open(os.path.join(CUBE,n+'.cube'),'w',encoding='utf-8',newline='\r\n') as f:
                f.write('LUT_3D_SIZE %d\n'%N); np.savetxt(f,t,fmt='%.5f')
    print(len(L),'wygladow w',OUT)
