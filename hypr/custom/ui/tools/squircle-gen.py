# Regenerates the K and T tables in ../PkSquircle.js (Figma corner smoothing): python3 squircle-gen.py > out.js, paste over "var K" .. "var T" block.
import math,sys
N=16
def bez(p0,p1,p2,p3,t):
    u=1-t
    return (u**3*p0[0]+3*u*u*t*p1[0]+3*u*t*t*p2[0]+t**3*p3[0], u**3*p0[1]+3*u*u*t*p1[1]+3*u*t*t*p2[1]+t**3*p3[1])
def figma_unit(s, dense=400):
    r=1.0; p=(1+s)*r
    arc=90*(1-s); L=math.sin(math.radians(arc/2))*r*math.sqrt(2)
    al=(90-arc)/2; p34=r*math.tan(math.radians(al/2))
    be=45*s; c=p34*math.cos(math.radians(be)); d=c*math.tan(math.radians(be))
    b=(p-L-c-d)/3; a=2*b
    P=[(0,0),(a,0),(a+b,0),(a+b+c,d)]
    pts=[bez(*P,i/dense) for i in range(dense+1)]
    # arc: center (a+b+c+... ) corner arc from P3 to P3+(L,L), radius r, bulging toward vertex-opposite
    x0,y0=a+b+c,d; x1,y1=x0+L,y0+L
    # centre at (x0 - ? ) : arc turns clockwise-ish from heading angle al to 90-al; centre is on the inside: (cx,cy)
    # tangent at start has angle al (from +x toward +y), normal inward (+y side) = (-sin al, cos al)
    cx=x0-math.sin(math.radians(al))*r; cy=y0+math.cos(math.radians(al))*r
    a0=math.atan2(y0-cy,x0-cx); a1=math.atan2(y1-cy,x1-cx)
    for i in range(1,dense+1):
        th=a0+(a1-a0)*i/dense
        pts.append((cx+r*math.cos(th),cy+r*math.sin(th)))
    Q=[(p-x,p-y) for (x,y) in (x1+0,y1+0)] if False else None
    # second bezier = mirror of first across the diagonal y=x reversed: point (x,y)->(p-y,p-x)... use symmetry
    first=[bez(*P,i/dense) for i in range(dense+1)]
    for (x,y) in reversed(first[:-1]):
        pts.append((p-y,p-x))
    return pts,p
def resample(pts,n):
    cum=[0]
    for i in range(1,len(pts)): cum.append(cum[-1]+math.hypot(pts[i][0]-pts[i-1][0],pts[i][1]-pts[i-1][1]))
    tot=cum[-1]; out=[]; j=0
    for k in range(n+1):
        t=tot*k/n
        while j<len(cum)-2 and cum[j+1]<t: j+=1
        f=(t-cum[j])/(cum[j+1]-cum[j]) if cum[j+1]>cum[j] else 0
        out.append((pts[j][0]+(pts[j+1][0]-pts[j][0])*f, pts[j][1]+(pts[j+1][1]-pts[j][1])*f))
    return out
def fmt(v): 
    s=("%.4f"%v).rstrip('0').rstrip('.'); return s if s not in('','-0') else '0'
if __name__=="__main__":
    K=[];T=[]
    for j in range(21):
        s=j/20
        pts,p=figma_unit(s)
        r=resample(pts,N); r[0]=(0,0); r[-1]=(p,p)
        K.append(fmt(p)); T.append("    ["+",".join(fmt(x)+","+fmt(y) for x,y in r)+"]")
    print("var K = ["+",".join(K)+"];")
    print("var T = [\n"+",\n".join(T)+"\n];")
