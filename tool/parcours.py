"""Assemble docs/parcours.html : le plan des écrans de l'appli (captures de test/captures/png/flow
reliées par flow.json). Usage : python3 tool/parcours.py DOSSIER_DES_CAPTURES SORTIE.html [NOM_DE_L_APPLI]"""
import json,base64,io,os,sys
from PIL import Image
D=sys.argv[1]; out=sys.argv[2]; app=sys.argv[3] if len(sys.argv)>3 else 'Jalon'
nodes=json.load(open(f'{D}/flow.json'))
for n in nodes:
    im=Image.open(f"{D}/flow/{n['id']}.png").convert('RGB')
    w=300; h=round(im.height*w/im.width)
    im=im.resize((w,h),Image.LANCZOS)
    b=io.BytesIO(); im.save(b,'JPEG',quality=72)
    n['img']='data:image/jpeg;base64,'+base64.b64encode(b.getvalue()).decode()
    n['short']=(n['title'][:46]+'…') if len(n['title'])>46 else n['title']
html=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'parcours_modele.html'),encoding='utf-8').read().replace('__APP__',app).replace('__DATA__',json.dumps(nodes,ensure_ascii=False))
open(out,'w',encoding='utf-8').write(html)
print(len(html)//1024,'Ko')
