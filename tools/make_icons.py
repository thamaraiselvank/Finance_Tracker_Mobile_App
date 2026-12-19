"""Makes the phone icon, in-app logo and Play Store icon from design/logo/fin2life-logo-original.png.

Run from the repo root: python tools/make_icons.py preview.png
then in mobile/: dart run flutter_launcher_icons
"""
import numpy as np, sys
from PIL import Image, ImageFilter
out=sys.argv[1]
src=Image.open('design/logo/fin2life-logo-original.png').convert('RGB'); N=src.width
a=np.asarray(src,float)
yy,xx=np.mgrid[0:N,0:N]
def harmonic(img,keep,border=None,small=192,it=6000):
    """Fill where keep is False so it blends smoothly with what is kept."""
    k=np.asarray(Image.fromarray((keep*255).astype('uint8')).resize((small,small),Image.BOX))>250
    s=np.asarray(Image.fromarray(img.clip(0,255).astype('uint8')).resize((small,small),Image.BOX),float)
    f=np.where(k[...,None],s,s[k].mean(0))
    if border is not None: f=np.where(k[...,None],s,border(small))
    for _ in range(it):
        p=np.pad(f,((1,1),(1,1),(0,0)),'edge')
        n=(p[:-2,1:-1]+p[2:,1:-1]+p[1:-1,:-2]+p[1:-1,2:])/4
        if border is not None:
            b=border(small); n[0]=b[0];n[-1]=b[-1];n[:,0]=b[:,0];n[:,-1]=b[:,-1]
        f=np.where(k[...,None],s,n)
    ch=[Image.fromarray(f[...,c].astype('float32')).resize(img.shape[1::-1],Image.BICUBIC) for c in range(3)]
    return np.stack([np.asarray(c) for c in ch],-1)
def feather(keep,r): return np.asarray(Image.fromarray((keep*255).astype('uint8')).filter(ImageFilter.GaussianBlur(r)),float)[...,None]/255
def img(x): return Image.fromarray(x.clip(0,255).astype('uint8'))

# 1. Full logo as a full square (the store rounds the corners itself).
R=285; m=14
dx=np.maximum(np.maximum(m+R-xx,xx-(N-1-m-R)),0); dy=np.maximum(np.maximum(m+R-yy,yy-(N-1-m-R)),0)
keep=(np.hypot(dx,dy)<R)&(xx>=m)&(yy>=m)&(xx<N-m)&(yy<N-m)
fill=harmonic(a,keep); w=feather(keep,3); w=np.where(keep[...,None],np.clip(w*2-1,0,1),0)
img(a*w+fill*(1-w)).resize((512,512),Image.LANCZOS).save('store/play-icon-512.png')

# 2. Phone icon: only the calendar, arrow and coins.
cx,cy,L=627,538,1070
pad=200; b=np.pad(a,((pad,pad),(pad,pad),(0,0)),'edge')
x0,y0=cx+pad-L//2,cy+pad-L//2; c=b[y0:y0+L,x0:x0+L]
Y,X=np.mgrid[0:L,0:L]; X=X-L/2; Y=Y-L/2
keep=(np.hypot(X,Y+538-565)<331)&(Y<805-cy)
def border(n):
    t=np.add.outer(np.linspace(0,1,n),np.linspace(0,1,n))/2
    p=np.array([0,.45,1]); col=np.array([[8,132,124],[3,40,92],[2,22,66]],float)
    return np.stack([np.interp(t,p,col[:,i]) for i in range(3)],-1)
fill=harmonic(c,keep,border)
w=np.clip(feather(keep,5)*2-1,0,1)
icon=img(c*w+fill*(1-w)).resize((1024,1024),Image.LANCZOS)
d='mobile/assets/icon/'
icon.save(d+'foreground.png')
img(border(1024)).save(d+'background.png')
tile=icon.crop((150,150,874,874)).resize((1024,1024),Image.LANCZOS); tile.save(d+'icon.png')
tile.resize((256,256),Image.LANCZOS).save(d+'logo.png')

# Preview: store icon, then the phone icon as circle and rounded square, big and at real size.
P=Image.new('RGB',(1500,560),(235,235,235)); P.paste(Image.open('store/play-icon-512.png'),(20,20))
vis=icon.crop((171,171,853,853))
from PIL import ImageDraw
def shape(sz,kind):
    k=Image.new('L',(sz*4,)*2,0); q=ImageDraw.Draw(k)
    q.ellipse((0,0,sz*4-1,sz*4-1),fill=255) if kind=='c' else q.rounded_rectangle((0,0,sz*4-1,sz*4-1),sz,fill=255)
    return k.resize((sz,sz),Image.LANCZOS)
for sz,x,k in((380,560,'c'),(380,960,'r')): P.paste(vis.resize((sz,sz),Image.LANCZOS),(x,20),shape(sz,k))
for i,sz in enumerate((96,64,48)): 
    P.paste(vis.resize((sz,sz),Image.LANCZOS),(600+i*130,430),shape(sz,'c'))
    P.paste(src.resize((sz,sz),Image.LANCZOS),(1000+i*130,430))
P.save(out)
