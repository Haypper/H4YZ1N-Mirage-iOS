/* H4 Miragem v8 — visual pixel-art top-down (referencia do Felipe) + HUD igual layout.
   Sistemas/mapa/save preservados; troca so a camada visual (canvas 2D) e o HUD. */
(function(){
'use strict';
const game=document.getElementById('game');
/* ---------- canvas pixel-art ---------- */
const cv=document.createElement('canvas');cv.id='pix';cv.width=960;cv.height=540;
game.insertBefore(cv,game.firstChild);
const g=cv.getContext('2d');g.imageSmoothingEnabled=false;
const TS=48; // px por tile na tela (960x540 = 20 x 11.25 tiles, igual referencia)
const hash=(x,y)=>{let h=(x*374761393+y*668265263)^0x5bf03635;h=(h^(h>>13))*1274126177;return ((h^(h>>16))>>>0)/4294967295;};
/* sprites do atlas Blender (personagens/itens) */
const atlas=new Image();let atlasOk=false;atlas.onload=()=>atlasOk=true;atlas.src=ATLAS_URI;
function spr(name,x,y,w,h,flip,flash){
  if(!atlasOk)return false;const i=SPR_ORDER.indexOf(name);if(i<0)return false;
  const cw=atlas.width/7,ch=atlas.height/3,sx=(i%7)*cw,sy=((i/7)|0)*ch;
  g.save();if(flip){g.translate(x+w,y);g.scale(-1,1);x=0;y=0;}
  if(flash)g.filter='brightness(2.2) sepia(1) hue-rotate(-45deg) saturate(4)';
  g.drawImage(atlas,sx,sy,cw,ch,x,y,w,h);g.restore();return true;
}
/* ---------- tiles pixel-art pre-renderizados ---------- */
function tileCanvas(fn){const c=document.createElement('canvas');c.width=c.height=TS;fn(c.getContext('2d'));return c;}
function noise(c,cols,n,s){for(let i=0;i<n;i++){c.fillStyle=cols[(hash(i,s)*cols.length)|0];
  c.fillRect((hash(i,s+7)*TS)|0,(hash(i,s+13)*TS)|0,3,3);}}
function cobble(c,base,dark,light,seed){
  c.fillStyle=dark;c.fillRect(0,0,TS,TS);
  for(let r=0;r<4;r++)for(let col=-1;col<4;col++){
    const x=col*16+(r%2?8:0),y=r*12;
    c.fillStyle=hash(col+seed,r+seed)>.5?base:light;
    c.fillRect(x+1,y+1,14,10);c.fillStyle='rgba(255,255,255,.20)';c.fillRect(x+2,y+2,12,2);
    c.fillStyle='rgba(0,0,0,.22)';c.fillRect(x+2,y+9,12,2);}
  noise(c,[dark,light],14,seed);}
const TILEART={};
TILEART[0]=[0,1,2].map(v=>tileCanvas(c=>{c.fillStyle=['#3f9142','#439a45','#3a8a3e'][v];c.fillRect(0,0,TS,TS);
  noise(c,['#2f7d32','#55b04e','#6cc45e','#357f36'],90,v+3);
  c.fillStyle='#7ed957';for(let i=0;i<16;i++){const x=(hash(i,v)*TS)|0,y=(hash(i,v+9)*TS)|0;c.fillRect(x,y,2,5);c.fillRect(x-2,y+2,2,3);c.fillRect(x+2,y+2,2,3);}}));
TILEART[6]=tileCanvas(c=>{c.drawImage(TILEART[0][0],0,0);
  ['#ff5d8f','#ffd93d','#ffffff','#c77dff'].forEach((col,k)=>{for(let i=0;i<5;i++){
    const x=4+hash(i,k*3)*40,y=4+hash(i,k*7)*40;c.fillStyle=col;
    c.fillRect(x-3,y,3,3);c.fillRect(x+3,y,3,3);c.fillRect(x,y-3,3,3);c.fillRect(x,y+3,3,3);
    c.fillStyle='#ffea00';c.fillRect(x,y,3,3);}});});
TILEART[13]=[0,1].map(v=>tileCanvas(c=>cobble(c,'#9a958c','#5f5a52','#b0aa9e',v+20)));
TILEART[18]=tileCanvas(c=>cobble(c,'#cbb98a','#8a7648','#e2d2a4',40));
TILEART[7]=[0,1].map(v=>tileCanvas(c=>{c.fillStyle='#a9825a';c.fillRect(0,0,TS,TS);
  noise(c,['#8f6b45','#bf9a6b','#77572f','#cbb086'],80,v+50);
  c.fillStyle='rgba(90,64,36,.5)';c.fillRect(0,10,TS,4);c.fillRect(0,34,TS,4);}));
TILEART[3]=[0,1].map(v=>tileCanvas(c=>{c.fillStyle='#1463a8';c.fillRect(0,0,TS,TS);
  noise(c,['#0f4f8a','#1b7ac2','#2b93d8'],40,v+60);
  c.fillStyle='#7fd4ff';for(let i=0;i<7;i++){const x=(hash(i,v)*36)|0,y=((hash(i,v+4)*TS)+(v?10:0))%TS;
    c.fillRect(x,y,10,3);c.fillRect(x+3,y+3,6,2);}}));
TILEART[4]=tileCanvas(c=>{c.fillStyle='#e6cf92';c.fillRect(0,0,TS,TS);noise(c,['#d9bd76','#f4e3ae','#c9a95e'],70,70);});
TILEART[11]=[0,1].map(v=>tileCanvas(c=>{c.fillStyle='#e8c97a';c.fillRect(0,0,TS,TS);
  noise(c,['#d9b45e','#f6dd9a','#c79f47'],60,v+80);
  c.strokeStyle='rgba(160,120,50,.55)';c.lineWidth=3;c.beginPath();
  c.moveTo(0,34+v*6);c.quadraticCurveTo(24,22+v*6,48,36+v*6);c.stroke();}));
TILEART[10]=tileCanvas(c=>{c.fillStyle='#eef6ff';c.fillRect(0,0,TS,TS);noise(c,['#dbeafe','#ffffff','#c3d9f2'],60,90);});
TILEART[12]=tileCanvas(c=>{c.fillStyle='#3d6b35';c.fillRect(0,0,TS,TS);
  noise(c,['#2e5527','#4c7f40','#5d8a3a'],70,100);
  c.fillStyle='#274d4a';c.fillRect(6,26,20,12);c.fillRect(28,8,16,10);
  c.fillStyle='#7fd4c1';c.fillRect(10,29,8,3);c.fillRect(31,11,7,3);});
TILEART[14]=tileCanvas(c=>{c.fillStyle='#7d5028';c.fillRect(0,0,TS,TS);
  for(let i=0;i<4;i++){c.fillStyle=i%2?'#8f5e30':'#6f4520';c.fillRect(0,i*12,TS,11);
    c.fillStyle='rgba(0,0,0,.35)';c.fillRect(0,i*12+10,TS,2);}
  noise(c,['#5a3a1e','#a06a38'],24,110);});
TILEART[19]=[0,1].map(v=>tileCanvas(c=>{c.fillStyle='#8a1c00';c.fillRect(0,0,TS,TS);
  noise(c,['#c93a00','#ff6a00','#ffb300','#5e1200'],80,v+120);}));
TILEART[8]=TILEART[13][0];TILEART[9]=TILEART[13][1];
function groundArt(t,x,y,frame){
  const a=TILEART[t]||TILEART[0];
  if(Array.isArray(a))return a[(t===3||t===19)?frame:((hash(x,y)*a.length)|0)];
  return a;
}
/* ---------- objetos do mapa ---------- */
function px(x,y,w,h,col){g.fillStyle=col;g.fillRect(x,y,w,h);}
function tree(sx,sy,x,y){
  const autumn=hash(x,y)>.78;
  px(sx+20,sy+30,8,16,'#5a3a1e');px(sx+17,sy+42,14,4,'rgba(0,0,0,.25)');
  const cols=autumn?['#c95d1e','#e07b24','#f09a2e','#a8480f']:['#1e6b2e','#2e8a3a','#43a843','#5cc24e'];
  [[24,8,17],[10,20,13],[38,20,13],[24,24,16],[16,12,11],[33,12,11]].forEach(([cx,cy,r],i)=>{
    g.fillStyle=cols[i%4];g.beginPath();g.arc(sx+cx,sy+cy,r,0,7);g.fill();});
  g.fillStyle=autumn?'#ffc46b':'#8fe07a';
  for(let i=0;i<14;i++)g.fillRect(sx+6+hash(i,x+y)*36,sy+hash(i,x*3+y)*30,3,3);
}
function pine(sx,sy){
  px(sx+21,sy+34,6,12,'#4a2c14');px(sx+15,sy+42,18,4,'rgba(0,0,0,.25)');
  [[24,2,26],[12,16,22],[4,30,16]].forEach(([ox,oy,w],i)=>{
    g.fillStyle=['#14532d','#1b6b3a','#23804a'][i];
    g.beginPath();g.moveTo(sx+24,sy+oy);g.lineTo(sx+24-w/2,sy+oy+18);g.lineTo(sx+24+w/2,sy+oy+18);g.fill();});
  g.fillStyle='#eef6ff';g.fillRect(sx+20,sy+2,8,4);g.fillRect(sx+14,sy+18,6,3);g.fillRect(sx+30,sy+30,6,3);
}
function rock(sx,sy,big){
  const s=big?1.25:.8;g.save();g.translate(sx+24,sy+40);g.scale(s,s);
  g.fillStyle='rgba(0,0,0,.25)';g.beginPath();g.ellipse(0,2,20,6,0,0,7);g.fill();
  g.fillStyle='#7a7f87';g.beginPath();g.moveTo(-20,0);g.lineTo(-12,-22);g.lineTo(2,-30);g.lineTo(16,-18);g.lineTo(20,0);g.fill();
  g.fillStyle='#9aa0a8';g.beginPath();g.moveTo(-12,-22);g.lineTo(2,-30);g.lineTo(8,-12);g.lineTo(-4,-6);g.fill();
  g.fillStyle='#c8ccd2';g.fillRect(-6,-26,8,4);g.restore();
}
function mountain(sx,sy,x,y){
  g.fillStyle='#6b7280';g.beginPath();g.moveTo(sx-6,sy+48);g.lineTo(sx+24,sy-14);g.lineTo(sx+54,sy+48);g.fill();
  g.fillStyle='#8b939e';g.beginPath();g.moveTo(sx+24,sy-14);g.lineTo(sx+54,sy+48);g.lineTo(sx+24,sy+48);g.fill();
  g.fillStyle='#ffffff';g.beginPath();g.moveTo(sx+14,sy+2);g.lineTo(sx+24,sy-14);g.lineTo(sx+35,sy+3);
  g.lineTo(sx+29,sy-1);g.lineTo(sx+24,sy+5);g.lineTo(sx+19,sy-1);g.fill();
}
function cactus(sx,sy){
  px(sx+14,sy+42,20,4,'rgba(0,0,0,.2)');
  px(sx+20,sy+8,9,36,'#2e8a4a');px(sx+20,sy+8,3,36,'#43b45e');
  px(sx+8,sy+20,6,16,'#2e8a4a');px(sx+8,sy+20,12,6,'#2e8a4a');
  px(sx+34,sy+14,6,18,'#2e8a4a');px(sx+29,sy+26,11,6,'#2e8a4a');
  px(sx+22,sy+4,5,5,'#ff5d8f');
}
function lamp(sx,sy,frame){
  px(sx+22,sy+16,4,30,'#2b2118');px(sx+16,sy+44,16,4,'rgba(0,0,0,.3)');
  const gl=g.createRadialGradient(sx+24,sy+12,2,sx+24,sy+12,30);
  gl.addColorStop(0,'rgba(255,205,90,.55)');gl.addColorStop(1,'rgba(255,205,90,0)');
  g.fillStyle=gl;g.beginPath();g.arc(sx+24,sy+12,30,0,7);g.fill();
  px(sx+17,sy+4,14,15,'#1c1408');px(sx+19,sy+6,10,11,frame?'#ffd76a':'#ffca4d');
  px(sx+15,sy+1,18,4,'#3a2a16');
}
function banner(sx,sy){
  px(sx+22,sy+2,4,44,'#4a2c14');
  px(sx+8,sy+4,32,38,'#1d4e9e');px(sx+8,sy+4,32,4,'#c9a227');px(sx+8,sy+38,32,4,'#c9a227');
  px(sx+21,sy+10,6,24,'#ffd93d');px(sx+14,sy+16,20,6,'#ffd93d');
}
function fountain(sx,sy,frame){
  g.fillStyle='rgba(0,0,0,.3)';g.beginPath();g.ellipse(sx,sy+16,66,20,0,0,7);g.fill();
  g.fillStyle='#8b939e';g.beginPath();g.ellipse(sx,sy+8,64,24,0,0,7);g.fill();
  g.fillStyle='#aeb6c0';g.beginPath();g.ellipse(sx,sy+4,64,24,0,0,7);g.fill();
  g.fillStyle='#1463a8';g.beginPath();g.ellipse(sx,sy+4,54,18,0,0,7);g.fill();
  g.fillStyle='#2b93d8';g.beginPath();g.ellipse(sx,sy+2,46,14,0,0,7);g.fill();
  g.fillStyle='#7fd4ff';for(let i=0;i<8;i++)g.fillRect(sx-40+((i*13+frame*7)%80),sy-4+((i*5)%12),9,3);
  px(sx-7,sy-26,14,28,'#8b939e');px(sx-12,sy-32,24,8,'#aeb6c0');
  g.fillStyle='#bfeaff';for(let i=0;i<10;i++){const a=i/10*6.28;
    g.fillRect(sx+Math.cos(a)*(14+frame*4)-2,sy-30+Math.abs(Math.sin(a))*16,4,7);}
  px(sx-3,sy-46,6,16,'#dff6ff');
}
function houseArt(h,camX,camY){
  const sx=h.x*TS-camX,sy=h.y*TS-camY,w=h.w*TS,hh=h.h*TS;
  const roofH=hh*.58;
  px(sx+4,sy+hh-6,w-4,10,'rgba(0,0,0,.35)');
  /* parede enxaimel */
  px(sx+6,sy+roofH-8,w-12,hh-roofH+8,'#e8dcc0');
  for(let x=sx+6;x<sx+w-8;x+=34)px(x,sy+roofH-8,5,hh-roofH+8,'#5a3a1e');
  px(sx+6,sy+roofH+16,w-12,5,'#5a3a1e');px(sx+6,sy+hh-8,w-12,8,'#8b7d68');
  /* telhado de telhas vermelhas */
  const cols=['#a83226','#bf4030','#93291d'];
  for(let r=0;r<roofH;r+=9){const inset=Math.abs(r-roofH*.42)*.55;
    px(sx+inset*.4,sy+r,w-inset*.8,9,cols[(r/9)%3|0]);
    g.fillStyle='rgba(0,0,0,.28)';
    for(let x=sx+inset*.4+((r/9)%2)*10;x<sx+w-inset*.4;x+=20)g.fillRect(x,sy+r,3,9);}
  px(sx+w*.18,sy+roofH*.30,w*.64,7,'#7d1f16');
  px(sx+w-52,sy+6,18,34,'#9a958c');px(sx+w-55,sy+2,24,8,'#6f6a60');
  /* janelas acesas + porta */
  const wy=sy+roofH+26;
  [sx+22,sx+w-46].forEach(wx=>{px(wx,wy,24,28,'#4a2c14');px(wx+3,wy+3,18,22,'#ffd76a');
    px(wx+11,wy+3,3,22,'#4a2c14');px(wx+3,wy+13,18,3,'#4a2c14');
    px(wx-3,wy+28,30,6,'#c95d8f');px(wx+2,wy+25,5,5,'#ff5d8f');px(wx+16,wy+25,5,5,'#ffd93d');});
  const dx=sx+w/2-15;px(dx,sy+hh-52,30,52,'#4a2c14');px(dx+4,sy+hh-48,22,48,'#6f4520');
  px(dx+20,sy+hh-28,5,5,'#ffd93d');px(dx-6,sy+hh-58,42,7,'#5a3a1e');
}
function nameTag(x,y,text,col){
  g.font='bold 13px system-ui,Arial';g.textAlign='center';
  g.fillStyle='rgba(0,0,0,.55)';const w=g.measureText(text).width+10;
  g.fillRect(x-w/2,y-13,w,17);g.fillStyle=col||'#fff';g.fillText(text,x,y);
}
function charArt(name,x,y,size,flip,flash,label,labelCol,hpFrac){
  g.fillStyle='rgba(0,0,0,.35)';g.beginPath();g.ellipse(x,y+4,size*.34,7,0,0,7);g.fill();
  if(!spr(name,x-size/2,y-size+8,size,size,flip,flash)){
    px(x-12,y-38,24,34,'#888');px(x-9,y-52,18,16,'#e8b88a');}
  if(label)nameTag(x,y-size-2,label,labelCol);
  if(hpFrac!=null){px(x-22,y-size+10,44,6,'#000');px(x-21,y-size+11,42*Math.max(0,hpFrac),4,hpFrac>.35?'#35d435':'#e11');}
}
/* particulas 2D */
let parts2=[];
window.burst3=function(pxx,pyy,color,n){
  const col='#'+(color>>>0).toString(16).padStart(6,'0');
  for(let i=0;i<(n||10);i++)parts2.push({x:pxx,y:pyy,vx:(Math.random()-.5)*180,vy:-Math.random()*160-30,l:.7,col});
};
/* ---------- render principal ---------- */
let frame=0,lastT=performance.now();
function drawInterior(){
  const W=inside.w,H=inside.h;
  const camX=P.x-480/T*32/1.5,camY=P.y-270/T*32/1.5; // centra (unidades do jogo)
  const ox=480-P.x/T*TS,oy=300-P.y/T*TS;
  px(0,0,960,540,'#17100a');
  for(let y=0;y<H;y++)for(let x=0;x<W;x++){
    const sx=ox+x*TS,sy=oy+y*TS;
    px(sx,sy,TS,TS,(x+y)%2?'#8a5a30':'#7d5028');
    px(sx,sy+TS-3,TS,3,'rgba(0,0,0,.3)');px(sx+((x*7+y*13)%40),sy+8,3,3,'rgba(0,0,0,.25)');}
  px(ox+W*TS*.24,oy+H*TS*.3,W*TS*.52,H*TS*.42,inside.c||'#7b2cff');
  px(ox+W*TS*.24+8,oy+H*TS*.3+8,W*TS*.52-16,H*TS*.42-16,'rgba(255,215,106,.25)');
  /* paredes */
  px(ox-14,oy-40,W*TS+28,44,'#cbb894');px(ox-14,oy-40,W*TS+28,10,'#5a3a1e');
  for(let x=0;x<W;x+=2)px(ox+x*TS,oy-40,6,44,'#5a3a1e');
  px(ox-14,oy-40,16,H*TS+54,'#b8a37e');px(ox+W*TS-2,oy-40,16,H*TS+54,'#b8a37e');
  px(ox+W*TS*.3,oy-30,54,30,'#ffd76a');px(ox+W*TS*.3,oy-30,54,5,'#5a3a1e');
  px(ox+W*TS/2-24,oy+H*TS-4,48,20,'#4a2c14');
  /* moveis */
  furniture.forEach((f,i)=>{
    const sx=ox+f.x*TS,sy=oy+f.y*TS,w=f.w*TS,h=f.h*TS;
    if(i===0){px(sx,sy,w,h,'#6f4520');px(sx+6,sy+6,w-12,h-12,'#8a5a30');
      px(sx+w/2-8,sy+h/2-8,16,16,'#ffc94d');}
    else if(i===1){px(sx,sy,w,h,'#5a3a1e');px(sx+6,sy+22,w-12,h-28,inside.c||'#7b4aa0');
      px(sx+10,sy+6,w-20,20,'#fff');}
    else if(i===2){px(sx,sy,w,h,'#7a7f87');px(sx+w/2-26,sy+h-42,52,40,'#1a0d05');
      px(sx+w/2-14,sy+h-34,28,26,frame?'#ff7722':'#ffb300');px(sx+w/2-7,sy+h-44,14,20,'#ffd93d');}
    else if(i===4){spr('item_bau',sx,sy-8,w,h*.9,false,false)||px(sx,sy,w,h,'#7d5028');}
    else{px(sx,sy,w,h,'#6b421f');for(let b=0;b<6;b++)px(sx+6+b*(w-12)/6,sy+8,(w-12)/6-4,h-16,
      ['#b02a2a','#2e7b8a','#7b4aa0','#c9a227','#2e7d32','#c95d1e'][b]);}
  });
  charArt('heroi',480,300,58,P.dir<0,P.atk>0,(P.mmo&&P.mmo.name)||'H4YZ1N','#7CFC00',null);
}
function drawWorld(){
  frame=(performance.now()/450|0)%2;
  camYaw=0;
  const camX=P.x/T*TS-480,camY=P.y/T*TS-292;
  const x0=Math.floor(camX/TS)-1,y0=Math.floor(camY/TS)-2;
  const x1=x0+23,y1=y0+15;
  for(let y=y0;y<y1;y++)for(let x=x0;x<x1;x++){
    const sx=x*TS-camX,sy=y*TS-camY;
    if(x<0||y<0||x>=MW||y>=MH){g.drawImage(TILEART[3][frame],sx,sy);continue;}
    let t=tiles[y][x];
    const base=(t===1||t===16||t===17||t===2||t===5||t===15)?(y<34?10:x>196&&y<105?11:y>138&&x<105?12:0):t;
    g.drawImage(groundArt(base,x,y,frame),sx,sy);
    if((t===13||t===18)&&hash(x*3,y*5)>.93)px(sx+8,sy+36,5,5,'#5cc24e');
  }
  /* fonte da praca central */
  const fx=130.5*TS-camX,fy=95.5*TS-camY;
  if(fx>-120&&fx<1080&&fy>-80&&fy<620)fountain(fx,fy,frame);
  /* casas */
  houses.forEach(h=>{if(h.x+h.w>x0&&h.x<x1&&h.y+h.h>y0&&h.y<y1)houseArt(h,camX,camY);});
  /* objetos ordenados por Y */
  const objs=[];
  for(let y=y0;y<y1;y++)for(let x=x0;x<x1;x++){
    if(x<0||y<0||x>=MW||y>=MH)continue;const t=tiles[y][x];
    if([1,2,5,15,16,17].includes(t))objs.push({y:y*TS+TS,kind:t,x,sx:x*TS-camX,sy:y*TS-camY});
  }
  /* postes e estandartes na cidade */
  for(let gy=68;gy<126;gy+=14)for(let gx=98;gx<166;gx+=16){
    if(gx>x0&&gx<x1&&gy>y0&&gy<y1)objs.push({y:gy*TS+TS,kind:90,x:gx,sx:gx*TS-camX,sy:gy*TS-camY});}
  [[124,88],[137,88],[124,103],[137,103]].forEach(([gx,gy])=>{
    if(gx>x0&&gx<x1&&gy>y0&&gy<y1)objs.push({y:gy*TS+TS,kind:91,x:gx,sx:gx*TS-camX,sy:gy*TS-camY});});
  drops.forEach(d=>objs.push({y:d.y/T*TS,kind:92,d,sx:d.x/T*TS-camX,sy:d.y/T*TS-camY}));
  npcs.forEach(n=>objs.push({y:n.y*TS,kind:93,n,sx:(n.x+.5)*TS-camX,sy:(n.y+1)*TS-camY}));
  enemies.forEach(e=>{if(e.hp>0&&Math.hypot(e.x-P.x,e.y-P.y)<22*T)
    objs.push({y:e.y/T*TS,kind:94,e,sx:e.x/T*TS-camX,sy:e.y/T*TS-camY});});
  objs.push({y:P.y/T*TS,kind:95,sx:480,sy:292});
  objs.sort((a,b)=>a.y-b.y);
  const npcSpr={'Anciã Luma':'ancia','Ferreiro Bram':'ferreiro','Curandeira Nia':'curandeira'};
  const foeSpr={slime:'slime',skeleton:'esqueleto',orc:'orc',spider:'aranha',wolf:'lobo',
    scorpion:'escorpiao',ghost:'fantasma',dragon:'dragao'};
  objs.forEach(o=>{
    if(o.kind===1)tree(o.sx,o.sy,o.x,o.y/TS);
    else if(o.kind===16)pine(o.sx,o.sy);
    else if(o.kind===17)cactus(o.sx,o.sy);
    else if(o.kind===2||o.kind===5)rock(o.sx,o.sy,o.kind===5);
    else if(o.kind===15)mountain(o.sx,o.sy);
    else if(o.kind===90)lamp(o.sx,o.sy,frame);
    else if(o.kind===91)banner(o.sx,o.sy);
    else if(o.kind===92)spr(o.d.kind,o.sx-17,o.sy-30+Math.sin(performance.now()/300)*3,34,34,false,false);
    else if(o.kind===93){const n=o.n;
      charArt(npcSpr[n.n]||'guarda',o.sx,o.sy,56,false,false,n.n,'#ffd93d',null);
      if(n.role==='shop')nameTag(o.sx,o.sy-72,'Comerciante','#ffd93d');
      if(n.role==='quest')nameTag(o.sx,o.sy-72,'Banco / Missões','#ffd93d');}
    else if(o.kind===94){const e=o.e,big=e.kind==='dragon';
      charArt(foeSpr[e.kind]||'slime',o.sx,o.sy,big?120:54,e.x<P.x,e.hit>0,
        big?'Dragão da Miragem':null,'#ff6666',e.hp/e.maxhp);}
    else if(o.kind===95){
      const bob=moving?Math.abs(Math.sin(performance.now()/110))*5:0;
      charArt('heroi',o.sx,o.sy-bob,60,P.dir<0,P.atk>0,(P.mmo&&P.mmo.name)||'H4YZ1N','#7CFC00',null);
      if(P.atk>0){g.strokeStyle='rgba(255,255,255,.85)';g.lineWidth=5;g.beginPath();
        g.arc(o.sx,o.sy-26,40,faceX<0?2.4:-.7,faceX<0?4.2:1.1);g.stroke();}
    }
  });
  /* tiros */
  shots.forEach(s=>{const sx=s.x/T*TS-camX,sy=s.y/T*TS-camY;
    const gl=g.createRadialGradient(sx,sy,1,sx,sy,18);
    gl.addColorStop(0,'#fff');gl.addColorStop(.4,'#ffb300');gl.addColorStop(1,'rgba(255,80,0,0)');
    g.fillStyle=gl;g.beginPath();g.arc(sx,sy,18,0,7);g.fill();});
  /* dia/noite leve */
  const cyc=(time%240)/240,night=cyc>.55&&cyc<.92?Math.min(1,(cyc-.55)*6)*.34:0;
  if(night>0){g.fillStyle=`rgba(8,10,48,${night})`;g.fillRect(0,0,960,540);}
}
function drawParts(dt){
  parts2=parts2.filter(p=>p.l>0);
  parts2.forEach(p=>{p.l-=dt;p.x+=p.vx*dt;p.y+=p.vy*dt;p.vy+=420*dt;
    const sx=inside?480+(p.x-P.x)/T*TS:p.x/T*TS-(P.x/T*TS-480);
    const sy=inside?300+(p.y-P.y)/T*TS:p.y/T*TS-(P.y/T*TS-292);
    px(sx-3,sy-3,6,6,p.col);});
}
const _drawMini=(typeof drawMini==='function')?drawMini:null;
render=function(){
  const now=performance.now(),dt=Math.min(.05,(now-lastT)/1000);lastT=now;
  camYaw=0;
  if(inside)drawInterior();else drawWorld();
  drawParts(dt);
  if(_drawMini)_drawMini();
};
/* esconde o 3D (engine continua so pros sistemas/interior) */
document.querySelectorAll('#game canvas.webgl').forEach(c=>c.style.display='none');
const vg=document.getElementById('vignette');if(vg)vg.style.display='none';
/* ---------- HUD igual referencia ---------- */
const css=document.createElement('style');css.textContent=`
#pix{position:absolute;inset:0;width:100%;height:100%;display:block;image-rendering:pixelated;z-index:1}
.hud,#mini,#mmoBar,#skillBar,#quickMenu,.touch,#eventBar,#fpsHud,#targetFrame,#chipStatus,#coords,#pixInv,#pixChat{z-index:8!important}
body:not(.playing) #pixInv,body:not(.playing) #pixChat{display:none!important}
#bars{top:6px;left:6px;width:248px;background:rgba(12,10,8,.72);border:2px solid #3a2f22;border-radius:10px;padding:5px 8px 6px 64px;min-height:58px}
#bars:before{content:'';position:absolute;left:5px;top:5px;width:50px;height:50px;border-radius:50%;border:2px solid #8a7648;background:#241a10 url(${ATLAS_URI}) no-repeat;background-size:350px 150px;background-position:0 0}
#bars b{font-size:14px;color:#fff}#bars .bar{height:13px;border:1px solid #000;border-radius:3px;position:relative;background:#2a0d0d}
#hp{background:linear-gradient(#ff6b6b,#c40f0f 55%,#8a0505)}#mp{background:linear-gradient(#6bb8ff,#1450c8 55%,#0a2f7d)}
#xp{display:none}#bars .bar span{position:absolute;inset:0;text-align:center;font:700 10.5px system-ui;color:#fff;text-shadow:0 1px 2px #000;line-height:12px}
#fpsHud{top:8px!important;left:262px!important;right:auto!important;transform:none!important;background:rgba(12,10,8,.65);border-radius:6px;padding:3px 8px;color:#7CFC00;font-weight:800}
#quest{top:74px;left:6px;width:212px;background:rgba(16,13,10,.88);border:2px solid #3a2f22;border-radius:8px;padding:0 10px 9px;font-size:12.5px;color:#f2e8d5}
#quest:before{content:'📜 Missões';display:block;margin:0 -10px 7px;padding:6px 10px;background:linear-gradient(#3a2f22,#241a10);border-bottom:1px solid #8a7648;font-weight:900;color:#ffd93d;border-radius:6px 6px 0 0}
#area{display:none}
#mini{top:6px;right:6px;width:168px;height:96px;border:2px solid #3a2f22;border-radius:8px}
#coords{top:104px!important;bottom:auto!important;right:6px;left:auto!important;background:rgba(12,10,8,.85);border:1px solid #3a2f22;color:#fff;font-weight:700}
#mmoBar{top:8px!important;left:auto!important;right:182px;flex-direction:column;gap:6px}
#mmoBar button{width:38px;height:38px;border-radius:50%!important;background:rgba(20,16,12,.88)!important;border:2px solid #5a4a30!important}
#pixInv{position:absolute;top:132px;right:6px;width:168px;background:rgba(16,13,10,.9);border:2px solid #3a2f22;border-radius:8px;padding:0 7px 7px;color:#f2e8d5;cursor:pointer}
#pixInv h4{margin:0 -7px 6px;padding:5px 9px;background:linear-gradient(#3a2f22,#241a10);border-bottom:1px solid #8a7648;color:#ffd93d;font-size:12.5px;border-radius:6px 6px 0 0}
#pixInv .grid{display:grid;grid-template-columns:repeat(4,1fr);gap:4px}
#pixInv .slot{height:36px;background:#241d15;border:1px solid #4a3b26;border-radius:5px;display:flex;align-items:center;justify-content:center;font:800 11px system-ui;color:#fff;position:relative}
#pixInv .slot small{position:absolute;right:2px;bottom:0;color:#ffd93d}
#targetFrame{top:auto!important;bottom:196px;right:6px;background:rgba(16,13,10,.9)!important;border:2px solid #7d1f16!important}
#chipStatus{top:auto!important;bottom:172px;right:6px;background:rgba(12,10,8,.8);border-radius:6px;padding:3px 8px}
#eventBar{top:6px!important;left:50%;transform:translateX(-50%);background:rgba(16,13,10,.85)!important;border:1px solid #8a7648!important;color:#ffd93d;border-radius:8px!important}
#info{display:none}
#log{display:none!important}
#pixChat{position:absolute;bottom:6px;left:50%;transform:translateX(-50%);width:min(430px,46%);background:rgba(14,12,10,.88);border:2px solid #3a2f22;border-radius:8px;color:#eee;font-size:12px;overflow:hidden}
#pixChat .tabs{display:flex;background:#241a10}
#pixChat .tabs span{flex:1;text-align:center;padding:5px 2px;font-weight:700;color:#cbb894;border-right:1px solid #3a2f22}
#pixChat .tabs span.on{background:#3a2f22;color:#fff}
#pixChat .lines{height:58px;padding:5px 9px;line-height:1.45;overflow:hidden}
#pixChat .lines b{color:#ffd93d}
#pixChat .inp{margin:0 7px 7px;padding:6px 9px;background:#0d0b09;border:1px solid #4a3b26;border-radius:6px;color:#999;cursor:pointer}
#quickMenu{bottom:auto!important;top:40px;left:50%}
#quickMenu button{background:rgba(20,16,12,.88)!important;color:#ffd76a!important;border:1px solid #8a7648!important;padding:5px 10px!important;font-size:11.5px!important}
#dpad{left:14px;bottom:14px;width:124px;height:124px;border-radius:50%;background:radial-gradient(circle,rgba(60,50,38,.55),rgba(16,13,10,.72));border:2px solid rgba(255,255,255,.35)}
#dpad button{background:transparent!important;border:0!important;color:rgba(255,255,255,.75);font-size:20px}
#dpad button[data-k=up]{left:40px!important;top:2px!important}#dpad button[data-k=down]{left:40px!important;top:78px!important}
#dpad button[data-k=left]{left:2px!important;top:40px!important}#dpad button[data-k=right]{left:78px!important;top:40px!important}
#acts{right:12px;bottom:10px;width:190px;height:190px}
#acts button{border-radius:50%!important;background:radial-gradient(circle at 35% 30%,#5a4a30,#241a10)!important;border:2px solid #8a7648!important;color:#fff}
#acts button[data-a=atk]{width:88px;height:88px;font-size:38px;right:0;bottom:0;background:radial-gradient(circle at 35% 30%,#7d6a45,#2c2114)!important}
#acts button[data-a=mag]{width:58px;height:58px;right:96px;bottom:66px;background:radial-gradient(circle at 35% 30%,#7fd4ff,#1450c8)!important}
#acts button[data-a=use]{width:52px;height:52px;right:104px;bottom:4px}
#acts button[data-a=pot]{width:52px;height:52px;right:44px;bottom:104px;background:radial-gradient(circle at 35% 30%,#ff8a8a,#a80f0f)!important}
#skillBar{left:auto!important;right:14px;bottom:212px;transform:none!important;flex-direction:column;gap:8px}
#skillBar button{width:56px;height:56px;border-radius:50%!important;border:2px solid #8a7648!important;background:radial-gradient(circle at 35% 30%,#ffb300,#c93a00)!important;color:#fff;font-size:10px;text-shadow:0 1px 2px #000}
#skillBar button:nth-child(2){background:radial-gradient(circle at 35% 30%,#7fd4ff,#1450c8)!important}
#skillBar button:nth-child(3){background:radial-gradient(circle at 35% 30%,#c77dff,#5a189a)!important}
#skillBar button:nth-child(4){background:radial-gradient(circle at 35% 30%,#5a4a30,#241a10)!important}
#panel{background:#171310f5!important;border:2px solid #8a7648!important;border-radius:10px!important;color:#f2e8d5}
#panel button{background:linear-gradient(#4a3b26,#2c2114)!important;color:#ffd76a!important;border:1px solid #8a7648;border-radius:8px!important}
@media(max-width:760px){#bars{width:206px}#quest{width:176px;font-size:11px}#mini{width:132px;height:76px}
#coords{top:84px!important}#pixInv{top:112px;width:132px}#pixInv .slot{height:30px}
#mmoBar{right:144px}#mmoBar button{width:32px;height:32px}#pixChat{width:42%}#pixChat .lines{height:44px}
#skillBar{bottom:206px}#skillBar button{width:48px;height:48px}}
`;
document.head.appendChild(css);
/* numeros nas barras */
document.querySelectorAll('#bars .bar').forEach((b,i)=>{if(i<2)b.appendChild(document.createElement('span'));});
/* inventario igual referencia */
const inv=document.createElement('div');inv.id='pixInv';inv.title='Inventário';
inv.onclick=()=>{if(window.mmoInv)mmoInv();};
game.appendChild(inv);
/* chat igual referencia */
const chat=document.createElement('div');chat.id='pixChat';
chat.innerHTML='<div class="tabs"><span class="on">Padrão</span><span>Global</span><span>Comércio</span><span>Guild</span><span>Party</span></div>'+
 '<div class="lines"></div><div class="inp">Digite sua mensagem…&nbsp;&nbsp;😊&nbsp;➤</div>';
chat.querySelector('.inp').onclick=()=>{if(window.mmoChat)mmoChat();};
game.appendChild(chat);
/* joystick analogico (arrastar no circulo) */
const dpad=document.getElementById('dpad');
if(dpad){
  const setKeys=(dx,dy)=>{keys.left=dx<-.35;keys.right=dx>.35;keys.up=dy<-.35;keys.down=dy>.35;};
  let joyId=null;
  dpad.addEventListener('pointerdown',e=>{joyId=e.pointerId;});
  dpad.addEventListener('pointermove',e=>{if(e.pointerId!==joyId)return;
    const r=dpad.getBoundingClientRect();
    setKeys((e.clientX-r.left)/r.width*2-1,(e.clientY-r.top)/r.height*2-1);});
  const end=e=>{if(e.pointerId===joyId){joyId=null;setKeys(0,0);}};
  dpad.addEventListener('pointerup',end);dpad.addEventListener('pointercancel',end);
}
/* titulo atualizado */
const tp=document.querySelector('#title p');
if(tp)tp.innerHTML='MMORPG pixel-art top-down original por H4YZ1N: cidade com fonte, casas que dá pra entrar, missões, classes, inventário, mercado e o Dragão da Miragem. Offline, sem servidor.';
/* sincroniza HUD com o jogo real */
function syncHud(){
  const spans=document.querySelectorAll('#bars .bar span');
  if(spans[0])spans[0].textContent=Math.ceil(P.hp)+' / '+P.maxhp;
  if(spans[1])spans[1].textContent=Math.ceil(P.mp)+' / '+P.maxmp;
  const nm=document.getElementById('name');
  if(nm)nm.textContent='Lv. '+P.lv+'  '+((P.mmo&&P.mmo.name)||'H4YZ1N');
  const q=document.getElementById('quest');
  if(q&&typeof questText==='function')
    q.innerHTML='<b style="color:#ffd93d">A Caça ao Dragão</b><br>'+questText()+
      '<br><br><b>Diária: Caçador</b><br>☐ Elimine criaturas ('+((P.mmo&&P.mmo.killsTotal)||0)+')';
  inv.innerHTML='<h4>🎒 Inventário</h4><div class="grid">'+
    ['item_espada','item_armadura','item_escudo','item_cajado','item_chave','item_bau']
      .map(n=>'<div class="slot">'+itemIcon(n,30)+'</div>').join('')+
    '<div class="slot">🧪<small>'+P.pot+'</small></div>'+
    '<div class="slot">🪙<small>'+P.gold+'</small></div></div>';
  const lines=chat.querySelector('.lines');
  const src=(typeof logs!=='undefined'&&logs.length)?logs.slice(0,3).reverse():
    ['alguém para hunt?','vou, qual respawn?','bora em 5 min'];
  lines.innerHTML=src.map((s,i)=>'<b>'+((P.mmo&&P.mmo.name)||'H4YZ1N')+':</b> '+String(s).replace(/</g,'&lt;')).join('<br>');
}
setInterval(syncHud,400);syncHud();
window.__h4pix={canvas:cv,drawWorld,drawInterior,syncHud,version:'8.0.0-pixelart'};
})();
