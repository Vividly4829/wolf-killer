"""Prepare credited, photographed CC0 PBR surfaces for the offline game.
Only run during asset preparation; there is no runtime network dependency.
"""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import hashlib, json, urllib.request
from PIL import Image
from io import BytesIO
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/environment/nature'
SETS={'grass':'grass_ground','forest':'forest_ground_04','rock':'rock_boulder_cracked','snow':'snow_02','bark':'pine_bark'}
def request(url):
    return urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'WolfIslandAssetPreparation/1.0 (offline CC0 asset import)'}),timeout=45).read()
def prepare(item):
    label,name=item
    metadata=json.loads(request('https://api.polyhaven.com/files/'+name))
    records=[]
    for kind,key in [('albedo','Diffuse'),('normal','nor_gl'),('roughness','Rough')]:
        files=metadata[key]['1k']; info=files.get('jpg',files.get('png'))
        path=OUT/f'{label}_{kind}.jpg'
        path.write_bytes(request(info['url']))
        with Image.open(path) as source:
            image=source.convert('RGB'); image.save(path,'JPEG',quality=91,subsampling=0,optimize=True)
        records.append({'asset':name,'map':kind,'source':info['url'],'file':path.name,'sha256':hashlib.sha256(path.read_bytes()).hexdigest()})
    print(label,'prepared',flush=True)
    return records
def main():
    OUT.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(max_workers=4) as pool: records=sum(pool.map(prepare,SETS.items()),[])
    for label,name,prefix,box in [('needles','fir_tree_01','twig',(185,28,452,328)),('broadleaf','tree_small_02','leaves',(0,0,350,1010))]:
        metadata=json.loads(request('https://api.polyhaven.com/files/'+name))
        maps={}
        for kind in ['diff','alpha','nor_gl']:
            options=metadata[prefix+'_'+kind]['1k'];info=options.get('png',options.get('jpg'))
            maps[kind]=Image.open(BytesIO(request(info['url'])))
            records.append({'asset':name,'map':prefix+'_'+kind,'source':info['url'],'adaptation':'crop '+str(box)})
        card=maps['diff'].convert('RGB');card.putalpha(maps['alpha'].convert('L'))
        card.crop(box).save(OUT/(label+'_albedo.png'),optimize=True)
        maps['nor_gl'].convert('RGB').crop(box).save(OUT/(label+'_normal.jpg'),quality=91,optimize=True)
    sky='kloofendal_48d_partly_cloudy_puresky'
    info=json.loads(request('https://api.polyhaven.com/files/'+sky))['hdri']['1k']['hdr']
    sky_path=OUT/'coastal_sky.hdr'; sky_path.write_bytes(request(info['url']))
    records.append({'asset':sky,'map':'HDRI','source':info['url'],'file':sky_path.name,'sha256':hashlib.sha256(sky_path.read_bytes()).hexdigest()})
    (OUT/'sources.json').write_text(json.dumps(records,indent=2))
    credit='# Photographed outdoor materials\n\nPowered by Poly Haven. Source photographs and PBR maps are CC0: https://polyhaven.com/license .\n\n'
    for label,name in SETS.items(): credit+=f'- {label.title()}: https://polyhaven.com/a/{name}\n'
    credit+=f'- Daylight sky: https://polyhaven.com/a/{sky} (original1K HDR panorama).\n'
    credit+='\nAdaptation: original 1K albedo, OpenGL normal and roughness maps recompressed as JPEG quality91 for offline distribution. See sources.json for source URLs and checksums. No AI-generated textures.\n'
    credit+='\nPhotographed foliage cards (CC0): https://polyhaven.com/a/fir_tree_01 and https://polyhaven.com/a/tree_small_02 . Diffuse and alpha combined and cropped to individual twig/leaf patches; matching normal crops.\n'
    credit+='\nOcean normal: original deterministic wind-spectrum bake by tools/blender/ocean_surface.py in Blender; no external source.\n'
    (OUT/'CREDITS.md').write_text(credit)
    print('TEXTURES_TOTAL_BYTES',sum(p.stat().st_size for p in OUT.glob('*.jpg')))
if __name__=='__main__':main()
