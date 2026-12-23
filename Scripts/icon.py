"""Generate the opaque iOS icon from a smooth union of liquid lenses."""
import numpy as np
from PIL import Image
n=1536
y,x=np.mgrid[-1:1:complex(n),-1:1:complex(n)].astype('f')
a=.74*x-.673*y
b=.673*x+.74*y
def lens(u,v,r):
    return r*r-(a-u)**2-(b-v)**2
def union(c,d,k):
    return np.maximum(c,d)+np.maximum(0,k-np.abs(c-d))**2/(4*k)
f=union(lens(-.19,.02,.56),lens(.405,-.06,.328),.27)
f=union(f,lens(.25,.48,.108),.045)
f=union(f,lens(-.05,-.627,.061),.01)
z=np.sqrt(np.maximum(0,f))
v,u=np.gradient(f,-4/n)
l=np.sqrt(u*u+v*v+z*z+1e-8)
u,v,w=u/l,v/l,z/l
X,Y,Z=2*u*w,2*v*w,2*w*w-1
A=.6*X-.8*Y
B=.8*X+.6*Y
def glow(d,s):
    return np.exp(-(d/s)**2)
def rgb(t):
    return t[:,:,None]
c=rgb(.015+.03*glow(a+.5,.9))*[.66,.82,1]
body=rgb(.048+.25*glow(A-.78,.31)+.5*glow(A+.9,.2))*[.57,.72,.97]
body+=rgb(glow(A-.57,.14)*glow(Z-.3,.85))*[.95,1,1]
body+=rgb(glow(B-.74,.11)*glow(Z+.35,.58))*[.43,.68,1]
body+=rgb(glow(B+.61,.13)*glow(Z-.45,.65))*[.66,.8,1]
for i in range(3):
    body[:,:,i]+=glow(A+.63+i*.034,.057)*glow(Z+.18,.58)
    body[:,:,i]+=.76*glow(A-.38-i*.023,.027)*glow(Z+.4,.41)
body+=rgb(glow(Z+.983,.057))*[.87,.94,1]
img=np.where(rgb(f)>0,body,c)
Image.fromarray((np.clip(img,0,1)*255).astype('uint8')).resize((1024,1024),Image.Resampling.LANCZOS).save('App/Assets.xcassets/AppIcon.appiconset/Liquid.png')
