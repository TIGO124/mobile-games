# Modeller

Askerler, tank, sandık, mayın ve çam Blender'da `build_models.py` ile üretilir.

```
pip install bpy            # Blender'ın Python paketi (Python 3.11)
python build_models.py -- out/models.glb
```

Çıkan GLB, base64 olarak `www/models.js` içine konur; oyun internetsiz açıldığı için ayrı dosya indirmez.
Malzeme adları rengi taşır: `c_rrggbb` sabit renk, diğerleri (uni, helm, skin...) oyunun takım paletinden doldurulur.

GLB'yi oyuna koymak için:

```
python -c "import base64;b=open('out/models.glb','rb').read();open('../www/models.js','w').write('window.SERIT_GLB=\"'+base64.b64encode(b).decode()+'\";\n')"
```
