// Mapa gigante original (referência só de escala/organização). Sem assets de terceiros.
// 0 grama 1 árvore 2 pedra 3 água 4 areia 5 rocha 6 flor 7 estrada 8 casa 9 porta 10 neve 11 deserto 12 pântano 13 calçada 14 ponte 15 montanha 16 pinheiro 17 cacto 18 templo 19 lava
for(let y=0;y<MH;y++){tiles[y]=[];for(let x=0;x<MW;x++){let t=0;
 const dLake=Math.hypot(x-205,y-145),dPort=Math.hypot((x-28)/1.5,y-158);
 if(y<34)t=10; else if(x>196&&y<105)t=11; else if(y>138&&x<105)t=12; else if(x<58&&y>45&&y<135)t=0;
 if(dLake<26)t=3;else if(dLake<30)t=4;
 if(dPort<24)t=3;else if(dPort<28)t=4;
 if(Math.abs(x-(178+Math.sin(y*.07)*5))<3&&y>30)t=3;
 if(x<3||y<3||x>=MW-3||y>=MH-3)t=(y<34?15:2);
 else if(t===10&&rnd()<.16)t=16; else if(t===11&&rnd()<.07)t=17; else if(t===12&&rnd()<.13)t=1;
 else if(t===0&&rnd()<.13)t=1; else if(rnd()<.018)t=5; else if(rnd()<.02)t=6;
 if(y<22&&rnd()<.45)t=15; if(x>228&&y<62&&rnd()<.4)t=15;
 if(Math.hypot(x-238,y-28)<11)t=19; if(Math.hypot(x-238,y-28)<6)t=5;
 tiles[y][x]=t;}}
function rect(x,y,w,h,t){for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++)if(tiles[j]&&tiles[j][i]!==undefined)tiles[j][i]=t;}
function roadH(y,x1,x2,w=3,t=7){rect(x1,y-(w>>1),x2-x1,w,t);} function roadV(x,y1,y2,w=3,t=7){rect(x-(w>>1),y1,w,y2-y1,t);}
rect(92,62,76,66,13); rect(118,84,24,22,18); roadH(95,8,252,5); roadV(130,8,182,5);
for(let x=98;x<166;x+=16)roadV(x,62,128,3,13); for(let y=68;y<126;y+=14)roadH(y,92,168,3,13);
roadH(48,30,230,3);roadH(150,35,225,3);roadV(45,35,160,3);roadV(215,35,155,3);roadV(178,95,150,3);
rect(168,93,22,5,14);rect(168,148,22,5,14);rect(126,140,9,20,14);
const houses=[];
function house(x,y,w,h,c){for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++){tiles[j][i]=8;solid.add(key(i,j));}const dx=x+((w/2)|0);tiles[y+h-1][dx]=9;solid.delete(key(dx,y+h-1));houses.push({x,y,w,h,c,doorX:dx,doorY:y+h-1,id:houses.length});}
for(let gy=66;gy<122;gy+=14)for(let gx=96;gx<160;gx+=16){if(Math.abs(gx+5-130)<14&&Math.abs(gy+4-95)<15)continue;if(rnd()<.82)house(gx,gy,9,7,['#b8542e','#7b4aa0','#2e7b8a','#a03a5a','#8a6a2e'][(gx+gy)%5]);}
[[36,52],[52,118],[208,58],[222,122],[62,158],[150,42],[150,158]].forEach(([vx,vy])=>{rect(vx-8,vy-6,20,15,13);for(let i=0;i<5;i++)house(vx-7+(i%3)*7,vy-5+((i/3)|0)*8,6,5,'#8a5a2e');roadH(vy+2,vx-9,vx+13,3,13);});
for(let y=0;y<MH;y++)for(let x=0;x<MW;x++)if([1,2,3,5,15,16,17,19].includes(tiles[y][x]))solid.add(key(x,y));
for(let y=86;y<106;y++)for(let x=119;x<142;x++){if(tiles[y][x]!==8){tiles[y][x]=(x>121&&x<139&&y>88&&y<103)?18:13;solid.delete(key(x,y));}}
const landmarks=[{x:130,y:95,n:'🏰 Cidade Central da Miragem'},{x:130,y:48,n:'❄️ Estrada do Norte'},{x:45,y:95,n:'🌲 Floresta Antiga'},{x:215,y:70,n:'🏜️ Deserto Dourado'},{x:70,y:158,n:'🐸 Pântano Verde'},{x:28,y:158,n:'⚓ Porto da Névoa'},{x:205,y:145,n:'🌊 Lago Espelho'},{x:238,y:28,n:'🌋 Vulcão da Miragem'},{x:222,y:122,n:'🏘️ Vila do Leste'},{x:150,y:42,n:'🏔️ Vila da Montanha'}];
function areaName(px,py){if(inside)return '🏠 Interior da casa';const x=px/T,y=py/T;let best=landmarks[0],bd=1e9;landmarks.forEach(l=>{const d=Math.hypot(l.x-x,l.y-y);if(d<bd){bd=d;best=l;}});return bd<42?best.n:(y<34?'❄️ Terras de Neve':x>196&&y<105?'🏜️ Deserto Dourado':y>138&&x<105?'🐸 Pântano Verde':x<58?'🌲 Floresta Antiga':'🌿 Campos da Miragem');}
let P={x:130.5*T,y:95.5*T,hp:120,maxhp:120,mp:60,maxmp:60,xp:0,lv:1,gold:80,pot:3,dmg:16,dir:1,atk:0,cd:0,quest:0,kills:0,boss:false,looted:[]};
try{const s=JSON.parse(localStorage.getItem('h4miragem2'));if(s&&s.lv)P={...P,...s};}catch(e){}
if(!Array.isArray(P.looted))P.looted=[];
const npcs=[{x:126,y:91,n:'Anciã Luma',e:'🧙‍♀️',c:'#c9a7ff',role:'quest'},{x:135,y:91,n:'Ferreiro Bram',e:'⚒️',c:'#ffb36b',role:'shop'},{x:130,y:101,n:'Curandeira Nia',e:'💚',c:'#8dffb0',role:'heal'},{x:112,y:95,n:'Guarda Rook',e:'🛡️',c:'#9fd0ff',role:'guard'},{x:45,y:92,n:'Guarda da Floresta',e:'🛡️',c:'#9fd0ff',role:'guard'},{x:215,y:68,n:'Guarda do Deserto',e:'🛡️',c:'#ffd28a',role:'guard'},{x:30,y:150,n:'Guarda do Porto',e:'🛡️',c:'#9fd0ff',role:'guard'}];
const kinds={slime:{e:'🟢',hp:42,dmg:7,xp:18,gold:14,sp:55,c:0x35d435},skeleton:{e:'💀',hp:75,dmg:12,xp:32,gold:24,sp:68,c:0xe8e8e0},orc:{e:'👹',hp:125,dmg:17,xp:55,gold:45,sp:62,c:0x4a7d2e},spider:{e:'🕷️',hp:65,dmg:14,xp:40,gold:30,sp:105,c:0x2a2a3a},wolf:{e:'🐺',hp:95,dmg:15,xp:48,gold:36,sp:118,c:0x8a8f98},scorpion:{e:'🦂',hp:85,dmg:16,xp:46,gold:52,sp:92,c:0xc9862e},ghost:{e:'👻',hp:110,dmg:19,xp:70,gold:65,sp:82,c:0xdfe8ff},dragon:{e:'🐲',hp:900,dmg:30,xp:500,gold:600,sp:72,c:0xb02a2a}};
let enemies=[];
function blocked(x,y){return solid.has(key(Math.floor(x/T),Math.floor(y/T)));}
function spawn(kind,x,y){const k=kinds[kind];enemies.push({kind,x:x*T,y:y*T,hp:k.hp,maxhp:k.hp,cd:0,hit:0,home:[x*T,y*T],face:0});}
for(let i=0;i<46;i++)spawn('slime',8+rnd()*240,38+rnd()*140);
for(let i=0;i<28;i++)spawn('skeleton',90+rnd()*150,8+rnd()*80);
for(let i=0;i<24;i++)spawn('orc',8+rnd()*240,120+rnd()*60);
for(let i=0;i<24;i++)spawn('spider',8+rnd()*90,45+rnd()*125);
for(let i=0;i<22;i++)spawn('wolf',8+rnd()*180,6+rnd()*55);
for(let i=0;i<22;i++)spawn('scorpion',198+rnd()*54,38+rnd()*65);
for(let i=0;i<20;i++)spawn('ghost',8+rnd()*100,135+rnd()*48);
enemies=enemies.filter(e=>Math.hypot(e.x-P.x,e.y-P.y)>10*T&&!blocked(e.x,e.y));
if(!P.boss)spawn('dragon',232,42);
let shots=[],parts=[],started=false,keys={},padPrev={},last=0,time=0,shake=0;
let inside=null,insideGrace=0,outsidePos=null,faceX=0,faceY=1,camYaw=0,camDist=23,moving=false;
const $=id=>document.getElementById(id);let logs=[];
