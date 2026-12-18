"""Bake a seamless wind-driven ocean normal spectrum in Blender, no runtime FFT."""
from pathlib import Path
import bpy
import numpy as np
ROOT=Path(__file__).resolve().parents[2]
size=512
rng=np.random.default_rng(58129)
k=np.fft.fftfreq(size,d=16/size)*2*np.pi
kx,kz=np.meshgrid(k,k); magnitude=np.sqrt(kx*kx+kz*kz)
safe=np.maximum(magnitude,.001)
wind=(kx*.92+kz*.38)/safe
spectrum=np.exp(-1/(safe*3.5)**2)*wind**2/safe**4*np.exp(-safe**2*.018)
spectrum[0,0]=0
phase=(rng.standard_normal((size,size))+1j*rng.standard_normal((size,size)))*np.sqrt(spectrum)
dx=np.fft.ifft2(phase*1j*kx).real; dz=np.fft.ifft2(phase*1j*kz).real
scale=.31/max(np.std(dx),np.std(dz),.001)
normal=np.stack((-dx*scale,-dz*scale,np.ones_like(dx)),axis=-1)
normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
rgba=np.concatenate((normal*.5+.5,np.ones((size,size,1))),axis=-1).astype(np.float32)
image=bpy.data.images.new('Wind Ocean Normal',width=size,height=size,alpha=False)
image.colorspace_settings.name='Non-Color'
image.pixels.foreach_set(rgba.ravel())
image.filepath_raw=str(ROOT/'assets/environment/nature/ocean_normal.png'); image.file_format='PNG';image.save()
qa=ROOT/'qa/photographic-nature';qa.mkdir(parents=True,exist_ok=True);(qa/'.gdignore').touch()
bpy.ops.wm.save_as_mainfile(filepath=str(qa/'ocean-surface.blend'))
print('OCEAN_NORMAL_SAVED',image.filepath_raw)
