import json,sys,math
from PIL import Image,ImageDraw,ImageFont
S=2;F=__import__('os').path.expanduser('~')+'/Downloads/UILibrary_Linoria/source/Inconsolata-Regular.ttf'
def run(src,out,bg=(70,80,95)):
    d=json.load(open(src));W,H=int(d['width']),int(d['height']);im=Image.new('RGB',(W*S,H*S),bg);fonts={}
    def font(px):
        px=round(px*S*2)/2
        if px not in fonts:fonts[px]=ImageFont.truetype(F,px)
        return fonts[px]
    for n in d['nodes']:
        x,y,w,h=n['x']*S,n['y']*S,n['w']*S,n['h']*S
        clip=n.get('clip');layer=None
        if n['alpha']>0 and w>0 and h>0:
            iw,ih=max(1,round(x+w)-round(x)),max(1,round(y+h)-round(y))
            m=Image.new('L',(iw,ih),0);ImageDraw.Draw(m).rounded_rectangle((0,0,iw-1,ih-1),min(n['radius']*S,iw/2,ih/2),fill=int(255*n['alpha']))
            if n.get('grad'):
                g=n['grad'];vert=n['gradRot']==90;diag=n['gradRot'] not in(0,90);L=256;ln=Image.new('RGB',(L,1));fa=Image.new('L',(L,1))
                for i in range(L):
                    t=i/(L-1);k=0
                    while k<len(g)-2 and t>g[k+1][0]:k+=1
                    a,b=g[k],g[min(k+1,len(g)-1)];u=(t-a[0])/max(b[0]-a[0],1e-6)
                    ln.putpixel((i,0),tuple(int((a[1][c]+(b[1][c]-a[1][c])*u)*n['color'][c]/255) for c in range(3)))
                    fa.putpixel((i,0),int(255*(1-(n['fade'][0]+(n['fade'][1]-n['fade'][0])*t))))
                if diag:
                    fill=Image.new('RGB',(64,64));px=fill.load()
                    for a in range(64):
                        for b in range(64):px[a,b]=ln.getpixel((min(255,int((a+b)/126*255)),0))
                    fill=fill.resize((iw,ih));fm=None
                elif vert:
                    fill=ln.rotate(-90,expand=True).resize((iw,ih));fm=fa.rotate(-90,expand=True).resize((iw,ih))
                else:
                    fill=ln.resize((iw,ih));fm=fa.resize((iw,ih))
                if fm:
                    from PIL import ImageChops;m=ImageChops.multiply(m,fm)
            else:fill=Image.new('RGB',(iw,ih),tuple(n['color']))
            px0,py0=round(x),round(y)
            if n['rot']:
                pad=max(iw,ih);bm=Image.new('L',(iw+2*pad,ih+2*pad),0);bm.paste(m,(pad,pad));bm=bm.rotate(-n['rot'],Image.BICUBIC);fill=Image.new('RGB',bm.size,tuple(n['color']));m=bm;px0-=pad;py0-=pad
            if clip:
                c=Image.new('L',m.size,0);clip[2]>clip[0] and clip[3]>clip[1] and ImageDraw.Draw(c).rectangle((clip[0]*S-px0,clip[1]*S-py0,clip[2]*S-px0-1,clip[3]*S-py0-1),fill=255)
                from PIL import ImageChops;m=ImageChops.multiply(m,c)
            im.paste(fill,(px0,py0),m)
        if n.get('text'):
            f=font(n['textSize']);t=Image.new('RGBA',im.size if False else (max(1,int(w)+8),max(1,int(h)+8)),(0,0,0,0));dr=ImageDraw.Draw(t)
            lines=n['text'].split('\n');lh=n['textSize']*S*n['line'];asc,desc=f.getmetrics();tot=lh*len(lines)
            yy=4+(h-tot)/2 if n['alignY']=='Center' else 4
            for l in lines:
                tw=f.getlength(l)
                if n.get('trunc',True) and tw>w+2 and n['alignX']=='Left':
                    while l and f.getlength(l+'...')>w:l=l[:-1]
                    l+='...';tw=f.getlength(l)
                xx=4+{'Left':0,'Center':(w-tw)/2,'Right':w-tw}[n['alignX']]
                dr.text((xx,yy+lh/2),l,font=f,fill=tuple(n['textColor'])+(255,),anchor='lm',stroke_width=max(1,round(S*.8)),stroke_fill=(0,0,0,215));yy+=lh
            a=t.getchannel('A')
            if clip:
                c=Image.new('L',t.size,0);ox,oy=round(x)-4,round(y)-4;clip[2]>clip[0] and clip[3]>clip[1] and ImageDraw.Draw(c).rectangle((clip[0]*S-ox,clip[1]*S-oy,clip[2]*S-ox-1,clip[3]*S-oy-1),fill=255)
                from PIL import ImageChops;a=ImageChops.multiply(a,c)
            im.paste(t.convert('RGB'),(round(x)-4,round(y)-4),a)
    im.resize((W,H),1).save(out) if len(sys.argv)<4 else im.save(out)
if __name__=='__main__':run(sys.argv[1],sys.argv[2])
