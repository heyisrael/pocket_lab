"""Apply Pocket Lab's orbit-only icon to generated Android/web runners."""
from pathlib import Path
root=Path(__file__).resolve().parents[1]
vector='''<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="120dp" android:height="120dp" android:viewportWidth="120" android:viewportHeight="120">
<path android:fillColor="#b84f38" android:pathData="M28,0 H92 Q120,0 120,28 V92 Q120,120 92,120 H28 Q0,120 0,92 V28 Q0,0 28,0 Z"/>
<path android:fillColor="@android:color/transparent" android:strokeColor="#ffffff" android:strokeWidth="10" android:pathData="M60,32 A28,28 0,1 1,60,88 A28,28 0,1 1,60,32"/>
<path android:fillColor="#ffffff" android:pathData="M60,51 A9,9 0,1 1,60,69 A9,9 0,1 1,60,51"/>
<path android:fillColor="#252731" android:pathData="M80,34 A6,6 0,1 1,80,46 A6,6 0,1 1,80,34"/>
</vector>'''
res=root/'android/app/src/main/res'
if res.exists():
    (res/'drawable').mkdir(exist_ok=True)
    (res/'drawable/pocket_lab_icon.xml').write_text(vector)
    manifest=root/'android/app/src/main/AndroidManifest.xml'
    manifest.write_text(manifest.read_text().replace('@mipmap/ic_launcher','@drawable/pocket_lab_icon'))
    for folder in ['drawable','drawable-v21']:
        dest=res/folder/'launch_background.xml'
        if dest.exists():dest.write_text('''<layer-list xmlns:android="http://schemas.android.com/apk/res/android"><item android:drawable="@color/pocket_background"/></layer-list>''')
    for folder,color in [('values','#f8f8fa'),('values-night','#15171c')]:
        (res/folder).mkdir(exist_ok=True)
        (res/folder/'pocket_colors.xml').write_text(f'<resources><color name="pocket_background">{color}</color></resources>')
    for file in res.glob('values*/styles.xml'):
        s=file.read_text().replace('<item name="android:windowBackground">?android:colorBackground</item>','<item name="android:windowBackground">@color/pocket_background</item>')
        file.write_text(s)
web=root/'web'
if web.exists():
    import json
    m=web/'manifest.json'
    data=json.loads(m.read_text());data.update(name='Pocket Lab',short_name='Pocket Lab',background_color='#f8f8fa',theme_color='#f8f8fa',description='On-device Gemma playground')
    m.write_text(json.dumps(data,indent=2)+'\n')
    # SVG favicon keeps the exact orbit geometry without an image dependency.
    (web/'favicon.svg').write_text('''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120"><rect width="120" height="120" rx="28" fill="#b84f38"/><circle cx="60" cy="60" r="28" fill="none" stroke="white" stroke-width="10"/><circle cx="60" cy="60" r="9" fill="white"/><circle cx="80" cy="40" r="6" fill="#252731"/></svg>''')
    index=web/'index.html';s=index.read_text().replace('<title>pocket_lab</title>','<title>Pocket Lab</title>').replace('type="image/png" href="favicon.png"','type="image/svg+xml" href="favicon.svg"')
    index.write_text(s)
# Render the same orbit mark into bitmap home-screen icons with standard Python.
if web.exists():
    import math, struct, zlib
    def png(size):
        scale=120/size
        rows=bytearray()
        for y in range(size):
            rows.append(0)
            for x in range(size):
                px=(x+.5)*scale;py=(y+.5)*scale
                dx=max(28-px,0,px-92);dy=max(28-py,0,py-92)
                if dx*dx+dy*dy>28*28:color=(0,0,0,0)
                else:
                    d=math.hypot(px-60,py-60)
                    color=(255,255,255,255) if 23<=d<=33 or d<=9 else (184,79,56,255)
                    if math.hypot(px-80,py-40)<=6:color=(37,39,49,255)
                rows.extend(color)
        def chunk(kind,data):return struct.pack('>I',len(data))+kind+data+struct.pack('>I',zlib.crc32(kind+data)&0xffffffff)
        return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(rows))+chunk(b'IEND',b'')
    for size in [192,512]:
        data=png(size)
        for label in [f'Icon-{size}.png',f'Icon-maskable-{size}.png']:
            (web/'icons'/label).write_bytes(data)
    (web/'favicon.png').write_bytes(png(32))
    if res.exists():
        for density,size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
            folder=res/f'mipmap-{density}'
            folder.mkdir(exist_ok=True)
            (folder/'ic_launcher.png').write_bytes(png(size))
