import glob,json,os,sys
from concurrent.futures import ProcessPoolExecutor
from PIL import Image
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
def one(f):
    sys.argv=['x',f,f[:-5]+'.png'];import render
    render.run(f,f[:-5]+'.png');i=Image.open(f[:-5]+'.png').convert('RGB');i.load();return i.crop((330,40,850,640))
if __name__=='__main__':
    fs=sorted(glob.glob('tests/_film_*.json'))
    with ProcessPoolExecutor(6) as p: ims=list(p.map(one,fs))
    ims[0].save('tests/_film.gif',save_all=True,append_images=ims[1:],duration=40,loop=0,optimize=False)
    pick=[ims[k] for k in (0,1,13,14,33,34,53,54,73)]
    w,h=ims[0].size;s=Image.new('RGB',(w//2*3,h//2*3))
    for k,i in enumerate(pick):s.paste(i.resize((w//2,h//2)),(k%3*(w//2),k//3*(h//2)))
    s.save('tests/_film_sheet.png');print(len(ims),os.path.getsize('tests/_film.gif'))
