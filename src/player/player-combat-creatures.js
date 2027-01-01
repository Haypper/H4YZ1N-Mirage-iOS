function interact(keep){
 if(inside){ // baú ou sair
   const cx=inside.w-1.6,cy=1.4;
   if(Math.hypot(P.x/T-cx,P.y/T-cy)<1.7){if(!P.looted.includes(inside.id)){P.looted.push(inside.id);const g=60+((inside.id*37)%120);P.gold+=g;log('🧰 Baú aberto! +'+g+' ouro');beep(990,.25,'triangle');burst3(P.x,P.y,0xffc94d,18);hud();save();}else log('Baú já aberto.');return;}
   if(P.y/T>inside.h-1.0){exitHouse();return;}
   if(!keep)log('Interior: baú no canto, porta ao sul pra sair (E).');return;}
 const n=npcs.find(n=>Math.hypot(n.x*T-P.x,n.y*T-P.y)<58);
 if(!n){const h=houses.find(h=>Math.hypot((h.doorX+.5)*T-P.x,(h.doorY+1.4)*T-P.y)<62);
   if(h){enterHouse(h);return;}
   if(!keep)log('Ninguém perto. NPC, ou porta de casa pra entrar (E).');return;}
 if(n.role==='quest'){if(P.quest===0){P.quest=1;P.kills=0;panel('<h2>🧙‍♀️ Anciã Luma</h2><p>Os slimes invadiram os campos. Derrote 8 e volte aqui.</p>');}
  else if(P.quest===1&&P.kills>=8){P.quest=2;P.gold+=250;P.xp+=80;panel('<h2>🧙‍♀️ Anciã Luma</h2><p>Obrigada! +250 ouro. Agora enfrente o Dragão da Miragem ao nordeste.</p>');levelCheck();}
  else panel('<h2>🧙‍♀️ Anciã Luma</h2><p>'+questText()+'</p>');}
 if(n.role==='shop')panel(`<h2>⚒️ Ferreiro Bram</h2><p>Ouro: ${P.gold}</p><button onclick="buy('sword',180)">${itemIcon('item_espada')} Espada melhor +8 dano · 180</button><button onclick="buy('armor',220)">${itemIcon('item_armadura')} Armadura +30 HP · 220</button><button onclick="buy('pot',60)">${itemIcon('item_pocao')} 3 poções · 60</button><p>${itemIcon('item_escudo',28)}${itemIcon('item_cajado',28)}${itemIcon('item_chave',28)}${itemIcon('item_bau',28)} itens modelados no Blender</p>`);
 if(n.role==='heal'){P.hp=P.maxhp;P.mp=P.maxmp;panel('<h2>💚 Curandeira Nia</h2><p>HP e MP restaurados. Boa jornada!</p>');beep(660,.25,'sine');}
 if(n.role==='guard')panel('<h2>🛡️ Guarda</h2><p>Arraste pra girar a câmera. Entre nas casas pela porta: tem interior 3D com baú. Controle Xbox: analógico move, X ataca, Y magia, A fala/entrar, B poção.</p>');
 hud();save();}
function levelCheck(){while(P.xp>=P.lv*100){P.xp-=P.lv*100;P.lv++;P.maxhp+=18;P.maxmp+=10;P.hp=P.maxhp;P.mp=P.maxmp;P.dmg+=3;log('⭐ Nível '+P.lv+'!');beep(523,.3,'triangle');if(window.__mmoLevel)__mmoLevel();}}
function attack(){if(P.cd>0||inside)return;P.cd=.34;P.atk=.22;beep(220,.07,'sawtooth',.025);
 enemies.forEach(e=>{if(Math.hypot(e.x-P.x,e.y-P.y)<62)hurt(e,P.dmg+Math.random()*8);});}
function magic(){if(inside)return;if(P.mp<12){log('MP insuficiente.');return;}P.mp-=12;shots.push({x:P.x,y:P.y,vx:faceX*380,vy:faceY*380,l:1.2,mesh:null});beep(740,.18,'sine');hud();}
function potion(){if(P.pot<=0){log('Sem poções. Compre no ferreiro.');return;}P.pot--;P.hp=Math.min(P.maxhp,P.hp+70);burst3(P.x,P.y,0xff6666,12);beep(440,.2,'sine');hud();save();}
function hurt(e,d){e.hp-=d;e.hit=.15;burst3(e.x,e.y,0xffcc33,8);beep(160,.06);
 if(e.hp<=0){const k=kinds[e.kind];P.gold+=k.gold;P.xp+=k.xp;if(e.kind==='slime'&&P.quest===1)P.kills++;log(`${k.e} derrotado! +${k.gold} ouro +${k.xp} XP`);burst3(e.x,e.y,0xffffff,24);
  if(e.kind==='dragon'){P.boss=true;P.quest=3;panel('<h2>🏆 DRAGÃO DERROTADO!</h2><p>Você salvou os Reinos da Miragem. Obrigado por jogar!</p>');}
  dropItem(e);levelCheck();hud();save();}}
function dropItem(e){const roll=Math.random();
 const kind=e.kind==='dragon'?'item_bau':roll<.3?'item_pocao':roll<.38?'item_chave':'item_ouro';
 drops.push({kind,x:e.x,y:e.y,t:0,mesh:null,gold:20+((Math.random()*40)|0)});}
function moveEnt(e,dx,dy){if(!blocked(e.x+dx,e.y))e.x+=dx;if(!blocked(e.x,e.y+dy))e.y+=dy;}
// ---------- interiores ----------
const furniture=[]; // AABBs em tiles do interior atual
function enterHouse(h){inside=h;outsidePos={x:P.x,y:P.y};insideGrace=1.2;
 P.x=(h.w/2)*T;P.y=(h.h-1.45)*T;faceX=0;faceY=-1;buildInterior(h);beep(392,.18,'triangle');
 log('🏠 Você entrou na casa. Baú no canto nordeste, E na porta pra sair.');hud();}
function exitHouse(){if(!inside)return;const h=inside;inside=null;interiorGroup.visible=false;exteriorGroup.visible=true;
 P.x=(h.doorX+.5)*T;P.y=(h.doorY+1.6)*T;faceX=0;faceY=1;insideGrace=1.2;beep(330,.15,'triangle');log('Você saiu da casa.');hud();save();}
function movePlayer(dx,dy){
 if(inside){let nx=P.x+dx,ny=P.y+dy;
  const hit=(x,y)=>{const tx=x/T,ty=y/T;if(tx<.55||ty<.55||tx>inside.w-.55||ty>inside.h-.35)return true;
   return furniture.some(f=>tx>f.x-.32&&tx<f.x+f.w+.32&&ty>f.y-.32&&ty<f.y+f.h+.32);};
  if(!hit(nx,P.y))P.x=nx; if(!hit(P.x,ny))P.y=ny; return;}
 moveEnt(P,dx,dy);}
function update(dt){time+=dt;insideGrace=Math.max(0,insideGrace-dt);P.cd=Math.max(0,P.cd-dt);P.atk=Math.max(0,P.atk-dt);P.mp=Math.min(P.maxmp,P.mp+dt*3);
 let ix=(keys.right?1:0)-(keys.left?1:0),iy=(keys.down?1:0)-(keys.up?1:0);
 const gp=navigator.getGamepads&&[...navigator.getGamepads()].find(Boolean);
 if(gp){const ax=gp.axes[0]||0,ay=gp.axes[1]||0;if(Math.abs(ax)>.18)ix=ax;if(Math.abs(ay)>.18)iy=ay;
  const rx=gp.axes[2]||0;if(Math.abs(rx)>.2)camYaw-=rx*dt*2.2;
  const btn=(i,a)=>{const v=!!gp.buttons[i]?.pressed;if(v&&!padPrev[i])a();padPrev[i]=v;};
  btn(2,attack);btn(3,magic);btn(0,()=>interact());btn(1,potion);
  if(gp.buttons[14]?.pressed)ix=-1;if(gp.buttons[15]?.pressed)ix=1;if(gp.buttons[12]?.pressed)iy=-1;if(gp.buttons[13]?.pressed)iy=1;}
 const m=Math.hypot(ix,iy);moving=m>.1;
 if(moving){ix/=Math.max(m,1);iy/=Math.max(m,1);
  // relativo à câmera: cima = pra longe da câmera
  const s=Math.sin(camYaw),c=Math.cos(camYaw);
  const dx=(ix*c+iy*s),dy=(-ix*s+iy*c);
  const mm=Math.hypot(dx,dy)||1;faceX=dx/mm;faceY=dy/mm;if(faceX)P.dir=Math.sign(faceX);
  movePlayer(dx*205*dt,dy*205*dt);}
 if(!inside&&insideGrace<=0){const tx=Math.floor(P.x/T),ty=Math.floor(P.y/T);
  const h=houses.find(h=>h.doorX===tx&&h.doorY===ty);if(h)enterHouse(h);}
 if(inside&&insideGrace<=0&&P.y/T>inside.h-.55)exitHouse();
 if(!inside){drops=drops.filter(d=>{d.t+=dt;if(Math.hypot(d.x-P.x,d.y-P.y)<42){
   if(d.kind==='item_pocao'){P.pot++;log('🧪 Poção coletada!');}
   else if(d.kind==='item_chave'){P.gold+=90;log('🗝️ Chave dourada vendida: +90 ouro');}
   else if(d.kind==='item_bau'){P.gold+=400;P.pot+=3;log('🧰 Baú do dragão: +400 ouro +3 poções');}
   else{P.gold+=d.gold;log('🪙 +'+d.gold+' ouro');}
   beep(990,.18,'triangle');burst3(P.x,P.y,0xffc94d,10);hud();save();
   if(d.mesh)exteriorGroup.remove(d.mesh);return false;}return d.t<90;});
  enemies=enemies.filter(e=>e.hp>0);
  enemies.forEach(e=>{e.cd-=dt;e.hit=Math.max(0,e.hit-dt);const d=Math.hypot(P.x-e.x,P.y-e.y),k=kinds[e.kind];
   if(d<270&&d>40){e.face=Math.atan2(P.x-e.x,P.y-e.y);moveEnt(e,(P.x-e.x)/d*k.sp*dt,(P.y-e.y)/d*k.sp*dt);}
   else if(d>=270&&Math.hypot(e.home[0]-e.x,e.home[1]-e.y)>20)moveEnt(e,(e.home[0]-e.x)*dt*.4,(e.home[1]-e.y)*dt*.4);
   if(d<46&&e.cd<=0){e.cd=.9;P.hp-=k.dmg;shake=6;burst3(P.x,P.y,0xff3333,10);beep(90,.15,'sawtooth',.06);log(`${k.e} te acertou -${k.dmg} HP`);hud();
    if(P.hp<=0){P.hp=P.maxhp;P.mp=P.maxmp;P.gold=Math.max(0,P.gold-40);P.x=130.5*T;P.y=95.5*T;log('Você caiu e renasceu na Cidade Central (-40 ouro).');if(window.__mmoDeath)__mmoDeath();save();}}});
  shots=shots.filter(s=>{if(s.l<=0&&s.mesh)scene.remove(s.mesh);return s.l>0;});shots.forEach(s=>{s.l-=dt;s.x+=s.vx*dt;s.y+=s.vy*dt;enemies.forEach(e=>{if(s.l>0&&Math.hypot(e.x-s.x,e.y-s.y)<32){s.l=0;hurt(e,26+P.lv*3);}});});}
 if(((time*2)|0)!==(((time-dt)*2)|0))hud();}
