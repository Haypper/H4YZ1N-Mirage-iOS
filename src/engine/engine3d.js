// ================= 3D (Three.js embutido, offline) =================
const gameEl=document.getElementById('game');
const renderer=new THREE.WebGLRenderer({antialias:true,powerPreference:'high-performance'});
renderer.domElement.className='webgl';renderer.setPixelRatio(Math.min(devicePixelRatio||1,2));
renderer.shadowMap.enabled=true;renderer.shadowMap.type=THREE.PCFSoftShadowMap;
renderer.outputEncoding=THREE.sRGBEncoding;renderer.toneMapping=THREE.ACESFilmicToneMapping;renderer.toneMappingExposure=1.18;
gameEl.insertBefore(renderer.domElement,gameEl.firstChild);
const MAXAF=renderer.capabilities.getMaxAnisotropy();
$('af').textContent=Math.min(16,MAXAF)+'x';
const scene=new THREE.Scene();scene.background=new THREE.Color(0x7fb0e6);scene.fog=new THREE.Fog(0x7fb0e6,68,185);
const camera=new THREE.PerspectiveCamera(55,16/9,.1,500);
const hemi=new THREE.HemisphereLight(0xd8ecff,0x2e5226,.95);scene.add(hemi);
const sun=new THREE.DirectionalLight(0xfff2d0,1.15);sun.castShadow=true;
sun.shadow.mapSize.set(2048,2048);sun.shadow.camera.left=-34;sun.shadow.camera.right=34;sun.shadow.camera.top=34;sun.shadow.camera.bottom=-34;sun.shadow.camera.far=180;sun.shadow.bias=-.0006;
scene.add(sun);scene.add(sun.target);
const exteriorGroup=new THREE.Group();scene.add(exteriorGroup);
const interiorGroup=new THREE.Group();interiorGroup.visible=false;scene.add(interiorGroup);
const IO={x:1000,z:1000}; // origem do interior, longe do mapa
function mat(c,r){return new THREE.MeshStandardMaterial({color:c,roughness:r==null?.9:r,metalness:.05});}
function box(parent,w,h,d,c,x,y,z,ry){const m=new THREE.Mesh(new THREE.BoxGeometry(w,h,d),typeof c==='object'?c:mat(c));m.position.set(x,y,z);if(ry)m.rotation.y=ry;m.castShadow=m.receiveShadow=true;parent.add(m);return m;}
function cyl(parent,rt,rb,h,c,x,y,z,seg){const m=new THREE.Mesh(new THREE.CylinderGeometry(rt,rb,h,seg||10),typeof c==='object'?c:mat(c));m.position.set(x,y,z);m.castShadow=m.receiveShadow=true;parent.add(m);return m;}
function sph(parent,r,c,x,y,z){const m=new THREE.Mesh(new THREE.SphereGeometry(r,12,10),typeof c==='object'?c:mat(c));m.position.set(x,y,z);m.castShadow=true;parent.add(m);return m;}
function canvasTex(w,h,draw){const c=document.createElement('canvas');c.width=w;c.height=h;draw(c.getContext('2d'),w,h);
 const t=new THREE.CanvasTexture(c);t.encoding=THREE.sRGBEncoding;t.anisotropy=MAXAF;return t;} // filtro anisotrópico real nas texturas 3D
// chão: textura pintada dos tiles do mapa inteiro
// texturas CC0 (Poly Haven) + atlas Blender, com filtro anisotropico real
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
 group.traverse(o=>{if(o.isMesh&&!o.userData.blob)o.visible=false;});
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
const GT=12; // px por tile no chao (era 6: borrado)
function redrawGround(){if(!window.__groundTex)return;const c=window.__groundTex.image,g=c.getContext('2d');
 for(let y=0;y<MH;y++)for(let x=0;x<MW;x++){const t=tiles[y][x],img=texImgs[TILE_TEX[t]];
  if(img)g.drawImage(img,(x%4)*64,(y%4)*64,64,64,x*GT,y*GT,GT,GT);
  else{g.fillStyle=tileCols[t];g.fillRect(x*GT,y*GT,GT,GT);}
  g.globalAlpha=.16;g.fillStyle=tileCols[t];g.fillRect(x*GT,y*GT,GT,GT);g.globalAlpha=1;
  const h=((x*73856093)^(y*19349663))>>>0; // variacao deterministica por tile
  if(h%3===0){g.fillStyle='rgba(0,0,0,.10)';g.fillRect(x*GT+(h%8),y*GT+((h>>3)%8),3,3);}
  if(h%5===0){g.fillStyle='rgba(255,255,255,.08)';g.fillRect(x*GT+((h>>5)%9),y*GT+((h>>7)%9),2,2);}
  if(t===13||t===18||t===7){g.strokeStyle='rgba(60,45,25,.35)';g.strokeRect(x*GT+.5,y*GT+.5,GT-1,GT-1);}}
 window.__groundTex.needsUpdate=true;}
const tileCols=['#2f7d32','#256b2a','#555555','#1769aa','#d9bd7a','#777777','#2f7d32','#b99a68','#6b4a2f','#3a2415','#e8f4ff','#e3c878','#3d6b35','#9a958c','#8a5a2e','#6b7280','#1d4d33','#3f7d2e','#c9a227','#c2410c'];
const groundTex=canvasTex(MW*12,MH*12,(g)=>{for(let y=0;y<MH;y++)for(let x=0;x<MW;x++){g.fillStyle=tileCols[tiles[y][x]];g.fillRect(x*12,y*12,12,12);}});
window.__groundTex=groundTex;Object.keys(TEX_URI).forEach(n=>cc0Tex(n));
const ground=new THREE.Mesh(new THREE.PlaneGeometry(MW,MH),new THREE.MeshStandardMaterial({map:groundTex,roughness:.95}));
ground.rotation.x=-Math.PI/2;ground.position.set(MW/2,0,MH/2);ground.receiveShadow=true;exteriorGroup.add(ground);
// água animada (lago, porto, rio)
const waterMat=new THREE.MeshStandardMaterial({color:0x1a7fc4,transparent:true,opacity:.72,roughness:.25,metalness:.3});
function water(x,z,r){const m=new THREE.Mesh(new THREE.CircleGeometry(r,28),waterMat);m.rotation.x=-Math.PI/2;m.position.set(x,.07,z);exteriorGroup.add(m);return m;}
const waters=[water(205,145,25),water(28,158,23)];
const river=new THREE.Mesh(new THREE.PlaneGeometry(6,150),waterMat);river.rotation.x=-Math.PI/2;river.position.set(178,.07,105);exteriorGroup.add(river);waters.push(river);
// lava do vulcão
const lava=new THREE.Mesh(new THREE.CircleGeometry(10,24),new THREE.MeshStandardMaterial({color:0xff5a00,emissive:0xff4400,emissiveIntensity:1.4}));
lava.rotation.x=-Math.PI/2;lava.position.set(238,.12,28);exteriorGroup.add(lava);
const lavaLight=new THREE.PointLight(0xff6622,1.2,40);lavaLight.position.set(238,4,28);exteriorGroup.add(lavaLight);
// instâncias: árvores, pinheiros, cactos, montanhas, pedras, flores
function instanced(geo,material,list,cast){if(!list.length)return null;const im=new THREE.InstancedMesh(geo,material,list.length);
 const d=new THREE.Object3D();list.forEach((p,i)=>{d.position.set(p.x,p.y,p.z);d.rotation.set(0,p.r||0,0);d.scale.setScalar(p.s||1);if(p.sy)d.scale.y=p.sy;d.updateMatrix();im.setMatrixAt(i,d.matrix);});
 im.castShadow=cast!==false;im.receiveShadow=true;exteriorGroup.add(im);return im;}
const pos={tree:[],pine:[],cactus:[],mount:[],rock:[],flower:[]};
for(let y=0;y<MH;y++)for(let x=0;x<MW;x++){const t=tiles[y][x],px=x+.5,pz=y+.5;
 if(t===1)pos.tree.push({x:px,y:0,z:pz,r:rnd()*6.28,s:.85+rnd()*.5});
 else if(t===16)pos.pine.push({x:px,y:0,z:pz,r:rnd()*6.28,s:.9+rnd()*.6});
 else if(t===17)pos.cactus.push({x:px,y:0,z:pz,r:rnd()*6.28,s:.8+rnd()*.5});
 else if(t===15)pos.mount.push({x:px,y:0,z:pz,r:rnd()*6.28,s:1.1+rnd()*1.3,sy:2.2+rnd()*2.4});
 else if(t===2||t===5)pos.rock.push({x:px,y:.3,z:pz,r:rnd()*6.28,s:.6+rnd()*.8});
 else if(t===6)pos.flower.push({x:px,y:.22,z:pz,s:.8+rnd()*.5});}
const flat=(c)=>new THREE.MeshStandardMaterial({color:c,roughness:.95,flatShading:true});
instanced(new THREE.CylinderGeometry(.13,.22,1.3,7),mat(0x5a3a1e),pos.tree.map(p=>({...p,y:.65})));
instanced(new THREE.IcosahedronGeometry(1.12,1),flat(0x1e7d38),pos.tree.map(p=>({...p,y:2.05})));
instanced(new THREE.IcosahedronGeometry(.78,1),flat(0x2e9e4f),pos.tree.map(p=>({...p,x:p.x+.42,y:2.62,z:p.z+.2})));
instanced(new THREE.IcosahedronGeometry(.62,1),flat(0x17632e),pos.tree.map(p=>({...p,x:p.x-.48,y:1.72,z:p.z-.25})));
instanced(new THREE.CylinderGeometry(.12,.18,.9,7),mat(0x4a2f18),pos.pine.map(p=>({...p,y:.45})));
instanced(new THREE.ConeGeometry(1.05,2.1,8),flat(0x14532d),pos.pine.map(p=>({...p,y:1.75})));
instanced(new THREE.ConeGeometry(.72,1.7,8),flat(0x1b6b3a),pos.pine.map(p=>({...p,y:2.85})));
instanced(new THREE.CylinderGeometry(.3,.36,1.7,8),mat(0x3f7d2e),pos.cactus.map(p=>({...p,y:.85})));
instanced(new THREE.ConeGeometry(1.7,3.4,7),mat(0x6b7280,.95),pos.mount.map(p=>({...p,y:1.7*p.sy})));
instanced(new THREE.DodecahedronGeometry(.65),mat(0x888888,.95),pos.rock);
instanced(new THREE.SphereGeometry(.16,7,6),new THREE.MeshStandardMaterial({color:0xffd94d,emissive:0x664d00}),pos.flower,false);
const tufts=[];for(let y=0;y<MH;y++)for(let x=0;x<MW;x++){const tt=tiles[y][x];
 if((tt===0||tt===6||tt===12)&&rnd()<.30)tufts.push({x:x+.2+rnd()*.6,y:.22,z:y+.2+rnd()*.6,r:rnd()*6.28,s:.7+rnd()*.8});}
instanced(new THREE.ConeGeometry(.2,.46,5),flat(0x2f9e44),tufts,false);
// casas 3D: paredes, telhado, porta, janelas acesas, chaminé
const winMat=new THREE.MeshStandardMaterial({color:0xffd94d,emissive:0xffb52e,emissiveIntensity:.9});
const wallTex=cc0Tex('casa',3,1);const roofTex=cc0Tex('telhado',4,2);const woodTex=cc0Tex('madeira',2,1);const stoneTex=cc0Tex('pedra',2,2);
houses.forEach(h=>{const g=new THREE.Group();const cx=h.x+h.w/2,cz=h.y+h.h/2;
 const walls=new THREE.Mesh(new THREE.BoxGeometry(h.w,2.6,h.h),new THREE.MeshStandardMaterial({map:wallTex,roughness:.9}));
 walls.position.set(cx,1.3,cz);walls.castShadow=walls.receiveShadow=true;g.add(walls);
 const roof=new THREE.Mesh(new THREE.ConeGeometry(1,2,4),new THREE.MeshStandardMaterial({map:roofTex,color:new THREE.Color(h.c).lerp(new THREE.Color(0xffffff),.22),roughness:.85}));
 roof.scale.set(h.w*.74,.88,h.h*.74);roof.rotation.y=Math.PI/4;roof.position.set(cx,3.48,cz);roof.castShadow=true;g.add(roof);
 box(g,.55,1.1,.55,0x8a8a8a,cx+h.w/4,4,cz-h.h/5); // chaminé
 box(g,1,1.9,.14,0x4a2c14,h.doorX+.5,.95,h.y+h.h+.03); // porta sul
 sph(g,.07,0xffc94d,h.doorX+.85,1,h.y+h.h+.14);
 [-.28,.28].forEach(off=>{box(g,1.02,1.02,.07,0x5a3a1e,cx+off*h.w,1.6,h.y+h.h+.03);
   const w=new THREE.Mesh(new THREE.PlaneGeometry(.85,.85),winMat);
   w.position.set(cx+off*h.w,1.6,h.y+h.h+.06);g.add(w);
   const w2=w.clone();w2.rotation.y=Math.PI/2;w2.position.set(h.x+h.w+.06,1.6,cz+off*h.h);g.add(w2);
   const w3=w.clone();w3.rotation.y=-Math.PI/2;w3.position.set(h.x-.06,1.6,cz+off*h.h);g.add(w3);});
 box(g,h.w+.4,.3,h.h+.4,new THREE.MeshStandardMaterial({map:stoneTex,roughness:.95}),cx,.15,cz); // base de pedra
 [[h.x+.12,h.y+.12],[h.x+h.w-.12,h.y+.12],[h.x+.12,h.y+h.h-.12],[h.x+h.w-.12,h.y+h.h-.12]]
  .forEach(([px,pz])=>box(g,.24,2.6,.24,0x5a3a1e,px,1.3,pz)); // vigas de canto
 box(g,h.w+.16,.22,.16,0x5a3a1e,cx,2.52,h.y+h.h+.02); // viga frontal
 box(g,1.24,2.06,.1,0x5a3a1e,h.doorX+.5,1.03,h.y+h.h+.01); // moldura da porta
 exteriorGroup.add(g);});
// templo/praça: pilares dourados + fonte
for(let i=0;i<8;i++){const a=i/8*Math.PI*2;cyl(exteriorGroup,.32,.4,4.4,0xd8c9a0,130+Math.cos(a)*9,2.2,95+Math.sin(a)*8,10);
 sph(exteriorGroup,.45,0xffc94d,130+Math.cos(a)*9,4.7,95+Math.sin(a)*8);}
cyl(exteriorGroup,2.6,3,.8,0x9a958c,130,.4,95,18);
const fountain=water(130,95,2.3);fountain.position.y=.85;
cyl(exteriorGroup,.22,.32,1.8,0x9a958c,130,1.4,95,10);
// postes com luz na cidade (emissivos, sem custo de luz real)
for(let x=100;x<=164;x+=16)for(let y=70;y<=126;y+=14){cyl(exteriorGroup,.07,.09,2.6,0x333340,x,1.3,y,6);
 sph(exteriorGroup,.24,new THREE.MeshStandardMaterial({color:0xffe9a0,emissive:0xffc94d,emissiveIntensity:1.6}),x,2.75,y);}
// placas das regiões
function label(text,scale,color,through){const t=canvasTex(512,80,(g)=>{g.fillStyle='rgba(0,0,0,.55)';g.fillRect(0,8,512,64);
  g.font='bold 40px sans-serif';g.textAlign='center';g.fillStyle=color||'#ffc94d';g.fillText(text,256,54);});
 const s=new THREE.Sprite(new THREE.SpriteMaterial({map:t,transparent:true,depthTest:through===false}));s.scale.set(scale,scale/6.4,1);return s;}
landmarks.forEach(l=>{const s=label(l.n,7.5,null,false);s.position.set(l.x,6.4,l.y);exteriorGroup.add(s);});
// personagens 3D
function blobShadow(g,r){const m=new THREE.Mesh(new THREE.CircleGeometry(r||.62,18),
  new THREE.MeshBasicMaterial({color:0x000000,transparent:true,opacity:.32,depthWrite:false}));
 m.rotation.x=-Math.PI/2;m.position.y=.03;m.userData.blob=true;g.add(m);return m;}
function makeChar(color,hat){const g=new THREE.Group();blobShadow(g,.66);
 const legL=box(g,.26,.62,.3,0x3a3a55,-.17,.31,0),legR=box(g,.26,.62,.3,0x3a3a55,.17,.31,0);
 box(g,.78,.85,.46,color,0,1.05,0); // tronco
 const armL=box(g,.22,.72,.26,color,-.52,1.08,0),armR=box(g,.22,.72,.26,color,.52,1.08,0);
 sph(g,.34,0xf2c49b,0,1.82,0); // cabeça
 if(hat==='cone'){const h=new THREE.Mesh(new THREE.ConeGeometry(.48,.95,10),mat(color));h.position.y=2.35;h.castShadow=true;g.add(h);}
 else if(hat==='hood'){const h=sph(g,.4,color,0,1.92,-.05);h.scale.y=.85;}
 else box(g,.62,.16,.62,0x5a3a1e,0,2.08,0);
 g.userData={legL,legR,armL,armR};return g;}
function makeEnemyMesh(e){const k=kinds[e.kind];let g;
 if(e.kind==='slime'){g=new THREE.Group();const b=sph(g,.62,k.c,0,.5,0);b.scale.y=.72;
   sph(g,.09,0x102010,-.2,.68,.52);sph(g,.09,0x102010,.2,.68,.52);}
 else if(e.kind==='spider'){g=new THREE.Group();sph(g,.55,k.c,0,.55,0);sph(g,.34,k.c,0,.6,.62);
   for(let i=0;i<4;i++){[-1,1].forEach(sd=>{const l=box(g,.9,.09,.09,k.c,sd*.75,.35,-.45+i*.3);l.rotation.z=sd*.5;});}
   sph(g,.08,0xff3333,-.13,.72,.9);sph(g,.08,0xff3333,.13,.72,.9);}
 else if(e.kind==='wolf'||e.kind==='scorpion'){g=new THREE.Group();
   const b=box(g,.62,.62,1.25,k.c,0,.72,0);box(g,.5,.48,.55,k.c,0,.95,.82);
   [[-.22,.42],[.22,.42],[-.22,-.42],[.22,-.42]].forEach(([lx,lz])=>box(g,.18,.55,.18,k.c,lx,.28,lz));
   if(e.kind==='wolf'){const t=box(g,.16,.16,.7,k.c,0,.95,-.85);t.rotation.x=-.6;
     const e1=new THREE.Mesh(new THREE.ConeGeometry(.13,.34,6),mat(k.c));e1.position.set(-.17,1.36,.78);g.add(e1);
     const e2=e1.clone();e2.position.x=.17;g.add(e2);}
   else{const t=cyl(g,.09,.13,1.1,k.c,0,1.25,-.8,7);t.rotation.x=.9;sph(g,.24,0x8a5a1e,0,1.85,-1.15);
     sph(g,.3,k.c,-.55,.6,.85);sph(g,.3,k.c,.55,.6,.85);}}
 else if(e.kind==='dragon'){g=new THREE.Group();
   const b=sph(g,1.7,k.c,0,1.9,0);b.scale.set(1,.85,1.5);
   cyl(g,.42,.62,1.7,k.c,0,2.9,2.1,9).rotation.x=.6;
   box(g,.95,.8,1.5,k.c,0,3.6,3);box(g,.7,.4,.9,0x7d1d1d,0,3.25,3.6);
   sph(g,.16,0xffd94d,-.34,3.85,3.55);sph(g,.16,0xffd94d,.34,3.85,3.55);
   [-1,1].forEach(sd=>{const horn=new THREE.Mesh(new THREE.ConeGeometry(.16,.9,7),mat(0xe8d8b0));
     horn.position.set(sd*.4,4.25,2.55);horn.rotation.x=-.7;g.add(horn);
     const wing=box(g,3.6,.08,1.7,0x7d1d1d,sd*2.4,3.1,-.4);wing.rotation.z=sd*.35;
     g.userData['wing'+(sd<0?'L':'R')]=wing;
     box(g,.55,1.7,.55,k.c,sd*1.05,.85,1.2);box(g,.55,1.7,.55,k.c,sd*1.05,.85,-1.3);});
   const tail=cyl(g,.12,.55,3.4,k.c,0,1.5,-3.6,8);tail.rotation.x=1.25;}
 else{g=makeChar(k.c,e.kind==='ghost'?'hood':null);
   if(e.kind==='skeleton'){sph(g,.13,0x111111,-.13,1.86,.3);sph(g,.13,0x111111,.13,1.86,.3);}
   if(e.kind==='orc'){sph(g,.1,0xffffff,-.16,1.62,.34);sph(g,.1,0xffffff,.16,1.62,.34);box(g,.9,.3,.55,0x5a3a1e,0,1.42,0);}
   if(e.kind==='ghost')g.traverse(o=>{if(o.material){o.material=o.material.clone();o.material.transparent=true;o.material.opacity=.78;}});}
 blobShadow(g,e.kind==='dragon'?2.4:.68);
 // barra de HP (sprite)
 const bg=new THREE.Sprite(new THREE.SpriteMaterial({color:0x000000,transparent:true,opacity:.6,depthTest:false}));
 bg.scale.set(1.5,.2,1);bg.position.y=e.kind==='dragon'?5.4:2.75;g.add(bg);
 const fg=new THREE.Sprite(new THREE.SpriteMaterial({color:0xee3333,depthTest:false}));
 fg.scale.set(1.44,.14,1);fg.position.set(0,bg.position.y,.01);g.add(fg);g.userData.hp=fg;
 g.visible=false;exteriorGroup.add(g);return g;}
enemies.forEach(e=>e.mesh=makeEnemyMesh(e));
npcs.forEach(n=>{n.mesh=makeChar(new THREE.Color(n.c).getHex(),n.role==='quest'?'cone':'hood');
 n.mesh.position.set(n.x+.5,0,n.y+.5);n.mesh.rotation.y=Math.PI;
 const s=label(n.n,4.6,n.c);s.position.y=3.1;n.mesh.add(s);
 const ex=label('!',1.1,'#ffc94d');ex.position.y=3.85;n.mesh.add(ex);exteriorGroup.add(n.mesh);});
const playerMesh=makeChar(0x2e7b8a,'hood');
box(playerMesh,.85,.22,.52,0xffc94d,0,1.42,0); // cinto dourado
const sword=new THREE.Group();box(sword,.09,1.15,.16,0xdfe8ff,0,.62,0);box(sword,.34,.09,.2,0xffc94d,0,.08,0);
sword.position.set(.62,1.05,.1);playerMesh.add(sword);
const pLabel=label('H4',1.7,'#ffc94d');pLabel.position.y=3;playerMesh.add(pLabel);
scene.add(playerMesh);
// partículas 3D e tiros
const partPool=[];
function burst3(px,py,color,n){const wx=inside?IO.x+px/T:px/T,wz=inside?IO.z+py/T:py/T;
 for(let i=0;i<(n||10);i++){const m=new THREE.Mesh(new THREE.BoxGeometry(.16,.16,.16),
   new THREE.MeshBasicMaterial({color}));m.position.set(wx,1.2,wz);scene.add(m);
  partPool.push({m,vx:(rnd()-.5)*5,vy:2+rnd()*3.5,vz:(rnd()-.5)*5,l:.65});}}
const shotGeo=new THREE.SphereGeometry(.3,10,8);
const shotMat=new THREE.MeshStandardMaterial({color:0xff7722,emissive:0xff5500,emissiveIntensity:2.2});
// ---------- interior 3D ----------
let fireLight=null,chestLid=null;
function buildInterior(h){while(interiorGroup.children.length)interiorGroup.remove(interiorGroup.children[0]);
 furniture.length=0;const W=h.w,H=h.h,cx=IO.x+W/2,cz=IO.z+H/2;
 exteriorGroup.visible=false;interiorGroup.visible=true;
 const floorTex=cc0Tex('madeira',W/2,H/2);
 const floor=new THREE.Mesh(new THREE.PlaneGeometry(W,H),new THREE.MeshStandardMaterial({map:floorTex,roughness:.85}));
 floor.rotation.x=-Math.PI/2;floor.position.set(cx,0,cz);floor.receiveShadow=true;interiorGroup.add(floor);
 const rug=new THREE.Mesh(new THREE.PlaneGeometry(W*.55,H*.45),mat(new THREE.Color(h.c).getHex(),1));
 rug.rotation.x=-Math.PI/2;rug.position.set(cx,.03,cz);rug.receiveShadow=true;interiorGroup.add(rug);
 const wallM=new THREE.MeshStandardMaterial({map:wallTex,roughness:.92});
 box(interiorGroup,W,3,.3,wallM,cx,1.5,IO.z);                 // norte
 box(interiorGroup,.3,3,H,wallM,IO.x,1.5,cz);                 // oeste
 box(interiorGroup,.3,3,H,wallM,IO.x+W,1.5,cz);               // leste
 box(interiorGroup,W*.36,3,.3,wallM,IO.x+W*.18,1.5,IO.z+H);   // sul esq
 box(interiorGroup,W*.36,3,.3,wallM,IO.x+W*.82,1.5,IO.z+H);   // sul dir
 box(interiorGroup,W*.28,.7,.3,wallM,cx,2.65,IO.z+H);          // verga da porta
 box(interiorGroup,1.15,.06,.8,0x4a2c14,cx,.04,IO.z+H-.45);    // tapete da porta
 for(let i=1;i<4;i++)box(interiorGroup,W,.22,.3,0x5a3a1e,cx,3.05,IO.z+H*i/4); // vigas
 // janela norte acesa
 const win=new THREE.Mesh(new THREE.PlaneGeometry(1.5,1.3),winMat);win.position.set(cx-W/4,1.8,IO.z+.17);interiorGroup.add(win);
 box(interiorGroup,1.66,1.46,.08,0x5a3a1e,cx-W/4,1.8,IO.z+.12);
 const win2=win.clone();win2.rotation.y=Math.PI/2;win2.position.set(IO.x+.17,1.8,cz);interiorGroup.add(win2);
 // mesa + cadeiras (centro)
 box(interiorGroup,2.2,.16,1.3,new THREE.MeshStandardMaterial({map:woodTex,roughness:.8}),cx,1.02,cz);
 [[-.95,-.5],[.95,-.5],[-.95,.5],[.95,.5]].forEach(([lx,lz])=>box(interiorGroup,.16,1,.16,0x5a3a1e,cx+lx,.5,cz+lz));
 [[0,-1.15,0],[0,1.15,Math.PI],[-1.6,0,Math.PI/2],[1.6,0,-Math.PI/2]].forEach(([lx,lz,ry])=>{
   const ch=new THREE.Group();box(ch,.62,.12,.58,0x7d5028,0,.58,0);box(ch,.62,.85,.12,0x7d5028,0,1.05,-.26);
   [[-.24,-.22],[.24,-.22],[-.24,.22],[.24,.22]].forEach(([a,b])=>box(ch,.1,.58,.1,0x5a3a1e,a,.29,b));
   ch.position.set(cx+lx,0,cz+lz);ch.rotation.y=ry;interiorGroup.add(ch);});
 sph(interiorGroup,.2,0xffc94d,cx-.5,1.28,cz);cyl(interiorGroup,.09,.13,.34,0xe8d8b0,cx+.55,1.27,cz+.2,8); // vela/fruta
 furniture.push({x:W/2-1.35,y:H/2-.9,w:2.7,h:1.8});
 // cama (sudoeste)
 box(interiorGroup,1.5,.5,2.7,0x5a3a1e,IO.x+1.15,.35,IO.z+H-1.9);
 box(interiorGroup,1.35,.32,2.5,new THREE.Color(h.c).getHex(),IO.x+1.15,.72,IO.z+H-1.9);
 box(interiorGroup,1.1,.22,.7,0xffffff,IO.x+1.15,.82,IO.z+H-2.85);
 box(interiorGroup,1.5,1.15,.18,0x4a2c14,IO.x+1.15,.85,IO.z+H-3.3);
 furniture.push({x:.3,y:H-3.4,w:1.7,h:3});
 // lareira (noroeste) com luz tremulante
 box(interiorGroup,1.9,2.2,.8,new THREE.MeshStandardMaterial({map:stoneTex,roughness:.95}),IO.x+1.35,1.1,IO.z+.55);
 box(interiorGroup,1.1,1.05,.3,0x1a0d05,IO.x+1.35,.62,IO.z+.9);
 const fire=new THREE.Mesh(new THREE.ConeGeometry(.42,1,8),
   new THREE.MeshStandardMaterial({color:0xff7722,emissive:0xff5500,emissiveIntensity:2.4}));
 fire.position.set(IO.x+1.35,.62,IO.z+.95);interiorGroup.add(fire);interiorGroup.userData.fire=fire;
 cyl(interiorGroup,.11,.11,.85,0x4a2c14,IO.x+1.2,.22,IO.z+1,7).rotation.z=Math.PI/2;
 fireLight=new THREE.PointLight(0xff8844,1.5,13);fireLight.position.set(IO.x+1.35,1.3,IO.z+1.5);interiorGroup.add(fireLight);
 furniture.push({x:.3,y:.05,w:2.1,h:1.15});
 // estante com livros (parede leste)
 box(interiorGroup,.55,2.5,2.6,0x5a3a1e,IO.x+W-.42,1.25,cz);
 [0.65,1.3,1.95].forEach(sy=>{box(interiorGroup,.6,.1,2.5,0x6b421f,IO.x+W-.42,sy,cz);
   for(let i=0;i<7;i++)box(interiorGroup,.34,.5,.24,[0xb02a2a,0x2e7b8a,0x7b4aa0,0xc9a227,0x2e7d32][(i+((sy*10)|0))%5],
     IO.x+W-.42,sy+.32,cz-1.05+i*.34);});
 furniture.push({x:W-.85,y:H/2-1.45,w:.8,h:2.9});
 // baú (nordeste) — abre com E
 const chest=new THREE.Group();
 box(chest,1.25,.72,.85,new THREE.MeshStandardMaterial({map:woodTex,roughness:.8}),0,.36,0);
 chestLid=box(chest,1.3,.34,.9,0x7d5028,0,.86,-.08);
 box(chest,.2,.5,.1,0xffc94d,0,.55,.46);
 chest.position.set(IO.x+W-1.6,0,IO.z+1.4);interiorGroup.add(chest);
 if(P.looted.includes(h.id))chestLid.rotation.x=-.9;
 furniture.push({x:W-2.35,y:.85,w:1.5,h:1.1});
 // barris e vasos
 cyl(interiorGroup,.42,.48,1,0x7d5028,IO.x+.75,.5,IO.z+2.6,11);
 cyl(interiorGroup,.36,.42,.85,0x6b421f,IO.x+1.55,.43,IO.z+2.75,11);
 furniture.push({x:.25,y:2.05,w:1.85,h:1.15});
 sph(interiorGroup,.34,0x2e7d32,IO.x+W-.8,.95,IO.z+H-.8);cyl(interiorGroup,.3,.22,.6,0xb8542e,IO.x+W-.8,.3,IO.z+H-.8,10);
 const lamp=new THREE.PointLight(0xffe0b0,.85,16);lamp.position.set(cx,2.7,cz);interiorGroup.add(lamp);}
// minimapa 2D
const mini=document.getElementById('mini'),mg=mini.getContext('2d');
const miniBase=document.createElement('canvas');miniBase.width=176;miniBase.height=124;
(function(){const c=miniBase.getContext('2d');for(let my=0;my<MH;my+=2)for(let mx=0;mx<MW;mx+=2){const t=tiles[my][mx];
 c.fillStyle=t===3?'#1769aa':t===10||t===15?'#dbeafe':t===11?'#e3c878':t===13||t===18?'#c9a227':t===12?'#3d6b35':t===1||t===16?'#14532d':t===8?'#b8542e':'#2f7d32';
 c.fillRect(mx/MW*176,my/MH*124,2,2);}})();
function drawMini(){mg.drawImage(miniBase,0,0);
 mg.fillStyle='#f66';enemies.forEach(e=>{if(Math.hypot(e.x-P.x,e.y-P.y)<24*T)mg.fillRect(e.x/T/MW*176,e.y/T/MH*124,2,2);});
 mg.fillStyle='#fff';const px=inside?inside.x+inside.w/2:P.x/T,py=inside?inside.y+inside.h/2:P.y/T;
 mg.fillRect(px/MW*176-2,py/MH*124-2,5,5);
 mg.fillStyle='#ffc94d';mg.font='bold 10px sans-serif';mg.fillText('MAPA 260×190 3D',6,13);}
// câmera por arrastar + zoom
let drag=null;
renderer.domElement.addEventListener('pointerdown',e=>{drag={x:e.clientX,y:e.clientY};});
addEventListener('pointermove',e=>{if(!drag)return;camYaw-=(e.clientX-drag.x)*.006;
 camDist=Math.max(13,Math.min(36,camDist+(e.clientY-drag.y)*.05));drag={x:e.clientX,y:e.clientY};});
addEventListener('pointerup',()=>drag=null);
renderer.domElement.addEventListener('wheel',e=>{camDist=Math.max(13,Math.min(36,camDist+e.deltaY*.02));},{passive:true});
function resize(){const w=gameEl.clientWidth,h=gameEl.clientHeight;renderer.setSize(w,h,false);
 camera.aspect=w/h;camera.updateProjectionMatrix();}
addEventListener('resize',resize);resize();
const skyDay=new THREE.Color(0x87b5e0),skyNight=new THREE.Color(0x101736),skyTmp=new THREE.Color();
function render(){const px=inside?IO.x+P.x/T:P.x/T,pz=inside?IO.z+P.y/T:P.y/T;
 playerMesh.position.set(px,0,pz);
 playerMesh.rotation.y=Math.atan2(faceX,faceY);
 const u=playerMesh.userData,swing=moving?Math.sin(time*11)*.65:0;
 u.legL.rotation.x=swing;u.legR.rotation.x=-swing;u.armL.rotation.x=-swing;
 u.armR.rotation.x=P.atk>0?-2.2+ (0.22-P.atk)*7:swing;
 playerMesh.position.y=moving?Math.abs(Math.sin(time*11))*.09:Math.sin(time*2)*.03;
 if(playerMesh.userData.sprite)playerMesh.userData.sprite.position.y=moving?Math.abs(Math.sin(time*11))*.14:0;
 drops.forEach(d=>{if(!d.mesh&&atlasTex){d.mesh=new THREE.Sprite(spriteMat(d.kind));
   d.mesh.center.set(.5,0);d.mesh.scale.set(1.15,1.15,1);exteriorGroup.add(d.mesh);}
  if(d.mesh){d.mesh.visible=!inside;d.mesh.position.set(d.x/T,.25+Math.sin(time*4+d.x)*.16,d.y/T);}});
 // NPCs e inimigos
 npcs.forEach(n=>{n.mesh.visible=!inside&&Math.hypot(n.x*T-P.x,n.y*T-P.y)<60*T;
   n.mesh.position.y=Math.sin(time*2+n.x)*.04;});
 enemies.forEach(e=>{const near=!inside&&e.hp>0&&Math.hypot(e.x-P.x,e.y-P.y)<58*T;e.mesh.visible=near;if(!near)return;
   e.mesh.position.set(e.x/T,0,e.y/T);e.mesh.rotation.y=e.face||0;
   const k=kinds[e.kind];
   if(e.kind==='slime')e.mesh.scale.y=1+Math.sin(time*7+e.x)*.16;
   else if(e.kind==='ghost')e.mesh.position.y=.35+Math.sin(time*3+e.x)*.18;
   else if(e.kind==='dragon'){const w=Math.sin(time*4.5)*.4;
     if(e.mesh.userData.wingL)e.mesh.userData.wingL.rotation.z=-.35-w;
     if(e.mesh.userData.wingR)e.mesh.userData.wingR.rotation.z=.35+w;
     e.mesh.position.y=Math.max(0,Math.sin(time*2.2))*.5;}
   else if(e.mesh.userData.legL){const s=Math.sin(time*9+e.x)*.5;
     e.mesh.userData.legL.rotation.x=s;e.mesh.userData.legR.rotation.x=-s;
     e.mesh.userData.armL.rotation.x=-s;e.mesh.userData.armR.rotation.x=s;}
   if(e.mesh.userData.sprite)e.mesh.userData.sprite.material.color.setHex(e.hit>0?0xff7777:0xffffff);
   if(e.mesh.userData.hp)e.mesh.userData.hp.scale.x=1.44*Math.max(0,e.hp/e.maxhp);});
 // tiros
 shots.forEach(s=>{if(!s.mesh){s.mesh=new THREE.Mesh(shotGeo,shotMat);
     const l=new THREE.PointLight(0xff7722,1.1,9);s.mesh.add(l);scene.add(s.mesh);}
   s.mesh.position.set(s.x/T,1.3,s.y/T);s.mesh.scale.setScalar(1+Math.sin(time*24)*.25);});
 for(let i=partPool.length-1;i>=0;i--){const p=partPool[i];p.l-=.016;
   p.m.position.x+=p.vx*.016;p.m.position.y+=p.vy*.016;p.m.position.z+=p.vz*.016;p.vy-=7*.016;
   if(p.l<=0){scene.remove(p.m);partPool.splice(i,1);}}
 // água, lava, lareira, dia/noite
 waterMat.opacity=.66+Math.sin(time*2)*.09;
 lava.material.emissiveIntensity=1.25+Math.sin(time*4)*.35;
 if(inside&&fireLight){fireLight.intensity=1.35+Math.sin(time*11)*.3+Math.random()*.15;
   if(interiorGroup.userData.fire)interiorGroup.userData.fire.scale.y=1+Math.sin(time*13)*.18;}
 const day=.62+.38*Math.cos(time*.021); // ciclo lento
 skyTmp.copy(skyNight).lerp(skyDay,day);scene.background.copy(skyTmp);scene.fog.color.copy(skyTmp);
 sun.intensity=.35+day*.95;hemi.intensity=.45+day*.5;
 winMat.emissiveIntensity=.35+(1-day)*1.5;
 // câmera segue (interior: mais perto e alto)
 const dist=inside?Math.min(camDist,15):camDist;
 const shx=shake?(Math.random()-.5)*shake*.04:0;shake=Math.max(0,shake-.6);
 camera.position.set(px+Math.sin(camYaw)*dist*.78+shx,dist*.66,pz+Math.cos(camYaw)*dist*.78);
 camera.lookAt(px,1.2,pz);
 sun.castShadow=!inside;sun.position.set(px-38,52,pz-26);sun.target.position.set(px,0,pz);
 renderer.render(scene,camera);drawMini();}
function loop(ts){const dt=Math.min(.033,(ts-last)/1000||0);last=ts;if(started)update(dt);render();requestAnimationFrame(loop);}
const keymap={ArrowUp:'up',KeyW:'up',ArrowDown:'down',KeyS:'down',ArrowLeft:'left',KeyA:'left',ArrowRight:'right',KeyD:'right'};
addEventListener('keydown',e=>{if(keymap[e.code]){keys[keymap[e.code]]=true;e.preventDefault();}
 if(!started)return;if(e.code==='KeyX'||e.code==='KeyJ')attack();if(e.code==='KeyC'||e.code==='KeyK')magic();
 if(e.code==='KeyE'||e.code==='Enter')interact();if(e.code==='KeyQ')potion();if(e.code==='Escape')closePanel();
 if(e.code==='KeyR')camYaw+=Math.PI/2;});
addEventListener('keyup',e=>{if(keymap[e.code])keys[keymap[e.code]]=false;});
document.querySelectorAll('[data-k]').forEach(b=>{const k=b.dataset.k;const on=e=>{e.preventDefault();keys[k]=true;},off=e=>{e.preventDefault();keys[k]=false;};
 b.addEventListener('pointerdown',on);b.addEventListener('pointerup',off);b.addEventListener('pointerleave',off);b.addEventListener('pointercancel',off);});
document.querySelectorAll('[data-a]').forEach(b=>b.addEventListener('pointerdown',e=>{e.preventDefault();({atk:attack,mag:magic,use:()=>interact(),pot:potion})[b.dataset.a]();}));
$('start').onclick=()=>{started=true;$('title').style.display='none';beep(523,.2,'triangle');
 log('Mundo 3D aberto! Cidade Central — entre nas casas pela porta, fale com a Anciã Luma.');hud();};
hud();log('H4 Reinos da Miragem 3D — refeito, original.');requestAnimationFrame(loop);
window.__h4={get scene(){return typeof scene!=='undefined'?scene:null},get camera(){return typeof camera!=='undefined'?camera:null},THREE:window.THREE||null,get started(){return started},P,enemies:()=>enemies,houses,enterHouse,exitHouse,
 get inside(){return inside},start:()=>$('start').click(),attack,interact,renderer,drops:()=>drops,dropItem,applyAllSprites,get atlasReady(){return !!atlasTex},texImgs};

