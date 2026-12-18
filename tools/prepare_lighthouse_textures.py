"""Cache unmodified CC0 texture sources used by the Blender architecture kit."""
import hashlib
from pathlib import Path
from urllib.request import Request, urlopen
import json
import concurrent.futures

OUT = Path(__file__).resolve().parents[1] / "assets/environment/harbour"
OUT.mkdir(parents=True,exist_ok=True)

def read(url):
    req=Request(url,headers={'User-Agent':'Wolf Island Game Art Setup/1.0 (Vividly4829/wolf-killer)'})
    with urlopen(req,timeout=50) as r:
        return r.read()

def get(name):
    manifest=json.loads(read('https://api.polyhaven.com/files/'+name))
    info=json.loads(read('https://api.polyhaven.com/info/'+name))
    maps={}
    for key,label in [('Diffuse','color'),('nor_gl','normal'),('Rough','rough')]:
        record=manifest[key]['1k']['jpg']
        local=OUT/(name+'_'+label+'.jpg')
        if not local.is_file() or hashlib.md5(local.read_bytes()).hexdigest()!=record['md5']:
            image=read(record['url'])
            if hashlib.md5(image).hexdigest()!=record['md5']:raise ValueError(name)
            local.write_bytes(image)
        maps[label]=hashlib.sha256(local.read_bytes()).hexdigest()
    print(name,info.get('authors'),info.get('dimensions'),flush=True)
    return [name,info['name'],', '.join(info['authors'].keys()),maps]

if __name__=='__main__':
    assets=['weathered_plank_siding','roof_slates_02','brown_planks_05','rough_wood','rusty_metal_02','white_planks_clean']
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        results=list(pool.map(get,assets))
    with (OUT/'CREDITS.md').open('w',encoding='utf-8',newline='\n') as f:
        f.write('# Harbour material sources\n\nUnmodified 1K albedo, OpenGL normal and roughness maps from [Poly Haven](https://polyhaven.com/license), licensed under CC0.\n\n')
        for name,title,author,maps in results:
            f.write(f'- [{title}](https://polyhaven.com/a/{name}) by {author}\n')
    print('Imported all sources')
