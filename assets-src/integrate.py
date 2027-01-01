#!/usr/bin/env python3
# Integra sprites Blender + texturas CC0 Poly Haven no index.html (idempotente)
import base64, os, sys
ROOT = os.path.expanduser('~/workspace/h4-miragem')
SRC = os.path.join(ROOT, 'assets-src')
html_path = os.path.join(ROOT, 'index.html')
s = open(html_path).read()
if 'H4_ASSETS_V3' in s:
    print('ja integrado'); sys.exit(0)

def uri(fn, mime):
    return 'data:%s;base64,%s' % (mime, base64.b64encode(open(os.path.join(SRC, fn), 'rb').read()).decode())

tex_names = ['grama','calcada','estrada','casa','telhado','madeira','pedra','pantano','neve','deserto','templo']
assets_js = "/*H4_ASSETS_V3 sprites Blender proprios + texturas Poly Haven CC0*/\n"
assets_js += "const ATLAS_URI='%s';\n" % uri('atlas.png', 'image/png')
assets_js += "const TEX_URI={%s};\n" % ','.join("%s:'%s'" % (n, uri('tex_%s.jpg' % n, 'image/jpeg')) for n in tex_names)
assets_js += """
const SPR_ORDER="heroi ancia ferreiro curandeira guarda slime esqueleto orc aranha lobo escorpiao fantasma dragao item_espada item_escudo item_pocao item_ouro item_armadura item_cajado item_bau item_chave".split(' ');
function itemIcon(name,px){const i=SPR_ORDER.indexOf(name),c=i%7,r=(i/7)|0;px=px||34;
 return `<span style="display:inline-block;width:${px}px;height:${px}px;vertical-align:middle;background-image:url(${ATLAS_URI});background-size:${px*7}px ${px*3}px;background-position:-${c*px}px -${r*px}px"></span>`;}
let drops=[];
"""
anchor = "<script>\n'use strict';\n"
assert s.count(anchor) == 1
s = s.replace(anchor, anchor + assets_js)

def rep(old, new, cnt=1):
    global s
    assert old in s, 'NAO ACHOU: ' + old[:90]
    s = s.replace(old, new, cnt)

# loja com icones dos itens Blender
rep("""panel(`<h2>⚒️ Ferreiro Bram</h2><p>Ouro: ${P.gold}</p><button onclick="buy('sword',180)">Espada melhor +8 dano · 180</button><button onclick="buy('armor',220)">Armadura +30 HP · 220</button><button onclick="buy('pot',60)">3 poções · 60</button>`)""",
    """panel(`<h2>⚒️ Ferreiro Bram</h2><p>Ouro: ${P.gold}</p><button onclick="buy('sword',180)">${itemIcon('item_espada')} Espada melhor +8 dano · 180</button><button onclick="buy('armor',220)">${itemIcon('item_armadura')} Armadura +30 HP · 220</button><button onclick="buy('pot',60)">${itemIcon('item_pocao')} 3 poções · 60</button><p>${itemIcon('item_escudo',28)}${itemIcon('item_cajado',28)}${itemIcon('item_chave',28)}${itemIcon('item_bau',28)} itens modelados no Blender</p>`)""")

# drops ao derrotar
rep("levelCheck();hud();save();}}",
    "dropItem(e);levelCheck();hud();save();}}")
rep("function moveEnt(e,dx,dy)",
    """function dropItem(e){const roll=Math.random();
 const kind=e.kind==='dragon'?'item_bau':roll<.3?'item_pocao':roll<.38?'item_chave':'item_ouro';
 drops.push({kind,x:e.x,y:e.y,t:0,mesh:null,gold:20+((Math.random()*40)|0)});}
function moveEnt(e,dx,dy)""")

# coleta no update (fora do interior)
rep("if(!inside){enemies=enemies.filter(e=>e.hp>0);",
    """if(!inside){drops=drops.filter(d=>{d.t+=dt;if(Math.hypot(d.x-P.x,d.y-P.y)<42){
   if(d.kind==='item_pocao'){P.pot++;log('🧪 Poção coletada!');}
   else if(d.kind==='item_chave'){P.gold+=90;log('🗝️ Chave dourada vendida: +90 ouro');}
   else if(d.kind==='item_bau'){P.gold+=400;P.pot+=3;log('🧰 Baú do dragão: +400 ouro +3 poções');}
   else{P.gold+=d.gold;log('🪙 +'+d.gold+' ouro');}
   beep(990,.18,'triangle');burst3(P.x,P.y,0xffc94d,10);hud();save();
   if(d.mesh)exteriorGroup.remove(d.mesh);return false;}return d.t<90;});
  enemies=enemies.filter(e=>e.hp>0);""")

# helpers 3D de textura/sprite apos canvasTex
rep("const tileCols=",
    """// texturas CC0 (Poly Haven) + atlas Blender, com filtro anisotropico real
const texImgs={};let groundRedrawT=null;
function cc0Tex(name,rx,ry){const img=new Image();const t=new THREE.Texture(img);
 t.encoding=THREE.sRGBEncoding;t.anisotropy=MAXAF;t.wrapS=t.wrapT=THREE.RepeatWrapping;
 if(rx)t.repeat.set(rx,ry||rx);
 img.onload=()=>{t.needsUpdate=true;texImgs[name]=img;scheduleGround();};
 img.src=TEX_URI[name];return t;}
const atlasImg=new Image();let atlasTex=null;
atlasImg.onload=()=>{atlasTex=new THREE.Texture(atlasImg);atlasTex.encoding=THREE.sRGBEncoding;
 atlasTex.anisotropy=MAXAF;atlasTex.needsUpdate=true;applyAllSprites();};
atlasImg.src=ATLAS_URI;
function spriteMat(name){const i=SPR_ORDER.indexOf(name);
 const t=atlasTex.clone();t.repeat.set(1/7,1/3);
 t.offset.set((i%7)/7,1-(((i/7)|0)+1)/3);t.needsUpdate=true;
 return new THREE.SpriteMaterial({map:t,transparent:true});}
function applySprite(group,name,scale){if(!atlasTex||group.userData.sprite)return;
 group.traverse(o=>{if(o.isMesh)o.visible=false;});
 const sp=new THREE.Sprite(spriteMat(name));sp.center.set(.5,0);
 sp.scale.set(scale,scale,1);sp.position.y=0;group.add(sp);group.userData.sprite=sp;}
const NPC_SPR={quest:'ancia',shop:'ferreiro',heal:'curandeira',guard:'guarda'};
const EN_SPR={slime:'slime',skeleton:'esqueleto',orc:'orc',spider:'aranha',wolf:'lobo',scorpion:'escorpiao',ghost:'fantasma',dragon:'dragao'};
function applyAllSprites(){applySprite(playerMesh,'heroi',2.5);
 npcs.forEach(n=>applySprite(n.mesh,NPC_SPR[n.role]||'guarda',2.5));
 enemies.forEach(e=>applySprite(e.mesh,EN_SPR[e.kind],e.kind==='dragon'?6.4:e.kind==='spider'||e.kind==='wolf'||e.kind==='scorpion'?2.1:2.5));
 const t=document.getElementById('title');
 if(t&&!t.dataset.spr){t.dataset.spr=1;const d=document.createElement('div');
  d.innerHTML=itemIcon('heroi',92)+itemIcon('dragao',92)+itemIcon('item_espada',64)+itemIcon('item_pocao',64)+itemIcon('item_bau',64);
  const p=document.createElement('p');p.innerHTML='<small>Personagens e itens modelados no Blender · texturas Poly Haven CC0 · filtro anisotrópico</small>';
  t.insertBefore(d,t.children[1]);t.appendChild(p);}}
function scheduleGround(){clearTimeout(groundRedrawT);groundRedrawT=setTimeout(redrawGround,250);}
const TILE_TEX={0:'grama',1:'grama',2:'pedra',3:'calcada',4:'deserto',5:'pedra',6:'grama',7:'estrada',8:'casa',9:'madeira',10:'neve',11:'deserto',12:'pantano',13:'calcada',14:'madeira',15:'pedra',16:'neve',17:'deserto',18:'templo',19:'pedra'};
function redrawGround(){if(!window.__groundTex)return;const c=window.__groundTex.image,g=c.getContext('2d');
 for(let y=0;y<MH;y++)for(let x=0;x<MW;x++){const t=tiles[y][x],img=texImgs[TILE_TEX[t]];
  if(img)g.drawImage(img,(x%4)*64,(y%4)*64,64,64,x*6,y*6,6,6);
  else{g.fillStyle=tileCols[t];g.fillRect(x*6,y*6,6,6);}
  g.fillStyle=tileCols[t]+'2e';g.fillRect(x*6,y*6,6,6);}
 window.__groundTex.needsUpdate=true;}
const tileCols=""")

# chao maior (6px/tile) e registrado p/ redesenho texturizado
rep("""const groundTex=canvasTex(MW*4,MH*4,(g)=>{for(let y=0;y<MH;y++)for(let x=0;x<MW;x++){g.fillStyle=tileCols[tiles[y][x]];g.fillRect(x*4,y*4,4,4);
 if((x*7+y*13)%11===0){g.fillStyle='rgba(0,0,0,.12)';g.fillRect(x*4,y*4+3,4,1);}}});""",
    """const groundTex=canvasTex(MW*6,MH*6,(g)=>{for(let y=0;y<MH;y++)for(let x=0;x<MW;x++){g.fillStyle=tileCols[tiles[y][x]];g.fillRect(x*6,y*6,6,6);}});
window.__groundTex=groundTex;Object.keys(TEX_URI).forEach(n=>cc0Tex(n));""")

# paredes das casas com textura de tijolo CC0
rep("""const wallTex=canvasTex(128,128,(g)=>{g.fillStyle='#e8d8b0';g.fillRect(0,0,128,128);g.strokeStyle='rgba(120,90,50,.35)';
 for(let i=0;i<=128;i+=16){g.beginPath();g.moveTo(0,i);g.lineTo(128,i);g.stroke();}});
wallTex.wrapS=wallTex.wrapT=THREE.RepeatWrapping;""",
    "const wallTex=cc0Tex('casa',3,1);const roofTex=cc0Tex('telhado',4,2);const woodTex=cc0Tex('madeira',2,1);const stoneTex=cc0Tex('pedra',2,2);")

# telhado texturizado (tinta da casa por cima)
rep("const roof=new THREE.Mesh(new THREE.ConeGeometry(1,2,4),mat(new THREE.Color(h.c).getHex(),.85));",
    "const roof=new THREE.Mesh(new THREE.ConeGeometry(1,2,4),new THREE.MeshStandardMaterial({map:roofTex,color:new THREE.Color(h.c).lerp(new THREE.Color(0xffffff),.45),roughness:.85}));")

# interior: piso de madeira CC0, lareira de pedra, bau/mesa de madeira
rep(""" const floorTex=canvasTex(256,256,(g)=>{g.fillStyle='#8a5a2e';g.fillRect(0,0,256,256);
   for(let i=0;i<256;i+=32){g.fillStyle=i%64?'#96652f':'#7d5028';g.fillRect(0,i,256,30);
     g.fillStyle='rgba(0,0,0,.25)';g.fillRect(0,i+30,256,2);}});
 floorTex.wrapS=floorTex.wrapT=THREE.RepeatWrapping;floorTex.repeat.set(W/2,H/2);""",
    " const floorTex=cc0Tex('madeira',W/2,H/2);")
rep("box(interiorGroup,1.9,2.2,.8,0x777777,IO.x+1.35,1.1,IO.z+.55);",
    "box(interiorGroup,1.9,2.2,.8,new THREE.MeshStandardMaterial({map:stoneTex,roughness:.95}),IO.x+1.35,1.1,IO.z+.55);")
rep("box(chest,1.25,.72,.85,0x6b421f,0,.36,0);",
    "box(chest,1.25,.72,.85,new THREE.MeshStandardMaterial({map:woodTex,roughness:.8}),0,.36,0);")
rep("box(interiorGroup,2.2,.16,1.3,0x6b421f,cx,1.02,cz);",
    "box(interiorGroup,2.2,.16,1.3,new THREE.MeshStandardMaterial({map:woodTex,roughness:.8}),cx,1.02,cz);")

# render: bob do heroi, flash de dano no sprite, drops girando
rep("playerMesh.position.y=moving?Math.abs(Math.sin(time*11))*.09:Math.sin(time*2)*.03;",
    """playerMesh.position.y=moving?Math.abs(Math.sin(time*11))*.09:Math.sin(time*2)*.03;
 if(playerMesh.userData.sprite)playerMesh.userData.sprite.position.y=moving?Math.abs(Math.sin(time*11))*.14:0;
 drops.forEach(d=>{if(!d.mesh&&atlasTex){d.mesh=new THREE.Sprite(spriteMat(d.kind));
   d.mesh.center.set(.5,0);d.mesh.scale.set(1.15,1.15,1);exteriorGroup.add(d.mesh);}
  if(d.mesh){d.mesh.visible=!inside;d.mesh.position.set(d.x/T,.25+Math.sin(time*4+d.x)*.16,d.y/T);}});""")
rep("""   e.mesh.traverse(o=>{if(o.material&&o.material.emissive&&e.kind!=='ghost')
     o.material.emissive.setHex(e.hit>0?0xaa2222:0x000000);});""",
    """   if(e.mesh.userData.sprite)e.mesh.userData.sprite.material.color.setHex(e.hit>0?0xff7777:0xffffff);""")

# expoe p/ teste
rep("get inside(){return inside},start:()=>$('start').click(),attack,interact,renderer};",
    "get inside(){return inside},start:()=>$('start').click(),attack,interact,renderer,drops:()=>drops,dropItem,applyAllSprites,get atlasReady(){return !!atlasTex},texImgs};")

open(html_path, 'w').write(s)
print('integrado, tamanho', len(s))
