"""Render the existing code-defined GTSC diamond icon at web app icon sizes."""
from pathlib import Path
from PIL import Image, ImageDraw

root=Path(__file__).resolve().parent.parent
folder=root/'customer_app/web/icons'
folder.mkdir(parents=True,exist_ok=True)
scale=16
image=Image.new('RGB',(64*scale,64*scale),'#153d35')
draw=ImageDraw.Draw(image)
paths=[[(18,13),(46,13),(55,30),(32,54),(9,30),(18,13)],[(9,30),(55,30)],[(18,13),(25,30),(32,54),(39,30),(46,13)],[(25,30),(32,13),(39,30)]]
for points in paths: draw.line([(x*scale,y*scale)for x,y in points],fill='#e8d9b8',width=round(1.6*scale),joint='curve')
for name,size in [('Icon-192.png',192),('Icon-512.png',512),('Icon-maskable-192.png',192),('Icon-maskable-512.png',512),('apple-touch-icon.png',180)]:
    image.resize((size,size),Image.Resampling.LANCZOS).save(folder/name)
print('GTSC web app icons rendered inside the project.')
