
/* H4 Miragem v4 MMORPG — sistemas reais offline + cliente de servidor opcional.
   Nao finge multiplayer: party/guild/chat locais sao NPCs rotulados; online real
   so com servidor configurado (server/server.py) respondendo. */
(function(){
'use strict';
const CLASSES={
 guerreiro:{n:'Guerreiro',hp:150,mp:40,dmg:20,desc:'Dano corpo a corpo e giro',skills:[['Golpe Brutal',8,3],['Giro de Aço',16,7],['Fúria',24,14]]},
 cavaleiro:{n:'Cavaleiro',hp:190,mp:45,dmg:16,desc:'Tanque, escudo e provocação',skills:[['Escudada',8,3],['Muralha',16,10],['Juramento',24,16]]},
 arqueiro:{n:'Arqueiro',hp:115,mp:60,dmg:18,desc:'Ataque à distância e armadilha',skills:[['Tiro Certeiro',8,3],['Chuva de Flechas',18,8],['Armadilha',14,10]]},
 mago:{n:'Mago',hp:100,mp:120,dmg:15,desc:'Magia de área devastadora',skills:[['Bola de Fogo',12,3],['Nova Arcana',26,8],['Meteoro',40,16]]},
 druida:{n:'Druida',hp:125,mp:100,dmg:14,desc:'Cura, veneno e natureza',skills:[['Cura Natural',14,4],['Espinhos',16,7],['Bênção da Floresta',28,15]]},
 paladino:{n:'Paladino',hp:165,mp:80,dmg:17,desc:'Luz, cura e defesa',skills:[['Golpe Sagrado',10,3],['Luz Curativa',18,7],['Aura Divina',26,15]]}};
const ITEMS={
 espada_curta:{n:'Espada Curta',slot:'arma',dmg:4,preco:90,peso:3,rar:'comum',icon:'item_espada'},
 espada_miragem:{n:'Espada da Miragem',slot:'arma',dmg:14,preco:650,peso:4,rar:'raro',icon:'item_espada'},
 cajado_runico:{n:'Cajado Rúnico',slot:'arma',dmg:11,mp:30,preco:520,peso:2,rar:'raro',icon:'item_cajado'},
 arco_longo:{n:'Arco Longo',slot:'arma',dmg:12,preco:480,peso:2,rar:'raro',icon:'item_cajado'},
 elmo_ferro:{n:'Elmo de Ferro',slot:'elmo',hp:25,preco:220,peso:3,rar:'comum',icon:'item_armadura'},
 armadura_placas:{n:'Armadura de Placas',slot:'armadura',hp:70,preco:700,peso:9,rar:'raro',icon:'item_armadura'},
 calca_couro:{n:'Calça de Couro',slot:'calca',hp:20,preco:160,peso:2,rar:'comum',icon:'item_armadura'},
 botas_vento:{n:'Botas do Vento',slot:'botas',hp:12,preco:240,peso:1,rar:'raro',icon:'item_armadura'},
 escudo_torre:{n:'Escudo Torre',slot:'escudo',hp:55,preco:430,peso:7,rar:'raro',icon:'item_escudo'},
 anel_vida:{n:'Anel da Vida',slot:'anel',hp:35,preco:380,peso:0,rar:'raro',icon:'item_chave'},
 amuleto_mana:{n:'Amuleto de Mana',slot:'amuleto',mp:45,preco:380,peso:0,rar:'raro',icon:'item_chave'},
 pocao_vida:{n:'Poção de Vida',uso:'hp',preco:35,peso:1,rar:'comum',icon:'item_pocao'},
 pocao_mana:{n:'Poção de Mana',uso:'mp',preco:35,peso:1,rar:'comum',icon:'item_pocao'},
 pele_lobo:{n:'Pele de Lobo',preco:28,peso:1,rar:'comum',icon:'item_ouro'},
 ossos:{n:'Ossos Antigos',preco:22,peso:1,rar:'comum',icon:'item_ouro'},
 gosma:{n:'Gosma Viva',preco:18,peso:1,rar:'comum',icon:'item_pocao'},
 ferrão:{n:'Ferrão de Escorpião',preco:46,peso:1,rar:'raro',icon:'item_chave'},
 ectoplasma:{n:'Ectoplasma',preco:60,peso:1,rar:'raro',icon:'item_pocao'},
 escama_dragao:{n:'Escama de Dragão',preco:900,peso:3,rar:'lendário',icon:'item_bau'},
 chave_dourada:{n:'Chave Dourada',preco:120,peso:0,rar:'raro',icon:'item_chave'}};
const LOOT={slime:'gosma',skeleton:'ossos',orc:'ossos',spider:'gosma',wolf:'pele_lobo',scorpion:'ferrão',ghost:'ectoplasma',dragon:'escama_dragao'};
const NPC_AV=['Lyra (arqueira NPC)','Thom (cavaleiro NPC)','Mira (druida NPC)','Kael (mago NPC)'];
function defM(){return{created:false,name:'H4',cls:'guerreiro',look:'#2e7b8a',inv:{pocao_vida:2,pocao_mana:1},equip:{},bonus:{dmg:0,hp:0,mp:0},
 bank:0,skillPts:1,skills:{},cd:{},quests:{},ach:{},killsTotal:0,deaths:[],discovered:{},guild:'',party:[],friends:[],blocked:[],
 chat:[],title:'Aventureiro',weather:'sol',vol:{mus:50,sfx:80,ui:80},quality:'alta',server:'',online:false,duelWins:0,arena:0};}
if(!P.mmo||typeof P.mmo!=='object')P.mmo=defM(); else P.mmo=Object.assign(defM(),P.mmo);
const M=P.mmo; M.inv=M.inv||{};M.equip=M.equip||{};M.bonus=M.bonus||{dmg:0,hp:0,mp:0};
let target=null,shieldUntil=0,buffUntil=0,duel=null,companions=[],weatherT=0;
const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const cls=()=>CLASSES[M.cls]||CLASSES.guerreiro;
function addItem(id,q){q=q||1;M.inv[id]=(M.inv[id]||0)+q;}
function weight(){let w=0;for(const id in M.inv)w+=(ITEMS[id]?.peso||1)*M.inv[id];return w;}
function cap(){return 60+P.lv*10;}
function ach(id,n){if(M.ach[id])return;M.ach[id]=Date.now();log('🏆 Conquista: '+n);beep(880,.3,'triangle');}
function qprog(id,n){const q=M.quests[id];if(q&&!q.done){q.prog=Math.min(q.goal,(q.prog||0)+(n||1));if(q.prog>=q.goal)log('📜 Missão pronta pra entregar: '+q.n);}}
/* ---------- UI ---------- */
const css=document.createElement('style');css.textContent=
'#mmoBar{position:absolute;top:52px;left:14px;z-index:7;display:flex;gap:6px;flex-wrap:wrap;max-width:62%}'+
'#mmoBar button{padding:8px 10px;font-size:13px;border-radius:10px;background:#140b2bd9;color:#ffc94d;border:1px solid #ffc94d88}'+
'#skillBar{position:absolute;bottom:14px;left:50%;transform:translateX(-50%);z-index:7;display:flex;gap:8px}'+
'#skillBar button{width:58px;height:58px;border-radius:14px;font-size:11px;padding:4px;background:#140b2bd9;color:#fff;border:2px solid #7b2cff}'+
'#targetFrame{position:absolute;top:52px;right:14px;z-index:7;background:#000b;border:1px solid #f66;border-radius:10px;padding:7px 10px;display:none;font-size:13px}'+
'#coords{position:absolute;bottom:14px;left:14px;z-index:6;background:#0008;border-radius:8px;padding:5px 8px;font-size:12px}'+
'.invGrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(104px,1fr));gap:8px;max-height:46vh;overflow:auto}'+
'.invItem{background:#ffffff14;border:1px solid #ffc94d55;border-radius:12px;padding:8px;font-size:12px}'+
'#panel{max-height:82vh;overflow:auto}input,select{background:#000;color:#fff;border:1px solid #ffc94d;border-radius:8px;padding:9px;margin:4px}'+
'@media(pointer:coarse){#mmoBar{top:96px;max-width:96%}#skillBar{bottom:178px}#coords{display:none}}';
document.head.appendChild(css);
const game=document.getElementById('game');
const bar=document.createElement('div');bar.id='mmoBar';
bar.innerHTML=[['🎒','mmoInv'],['📜','mmoQuests'],['👥','mmoSocial'],['💬','mmoChat'],['🏦','mmoMarket'],['🌀','mmoPortals'],['⚙️','mmoSettings']]
 .map(([t,f])=>`<button onclick="${f}()">${t}</button>`).join('');
game.appendChild(bar);
const sb=document.createElement('div');sb.id='skillBar';game.appendChild(sb);
const tf=document.createElement('div');tf.id='targetFrame';game.appendChild(tf);
const co=document.createElement('div');co.id='coords';game.appendChild(co);
function skillBar(){sb.innerHTML=cls().skills.map((s,i)=>`<button onclick="mmoSkill(${i})">${i+1}<br>${esc(s[0].split(' ')[0])}<br><small>${s[1]} MP</small></button>`).join('')
 +`<button onclick="mmoTarget()">🎯<br>Alvo</button>`;}
/* ---------- personagem / classes ---------- */
window.mmoCreate=function(){panel(`<h2>🧙 Criar personagem</h2>
 <p>Classe muda HP/MP/dano e habilidades de verdade. Progresso antigo é mantido.</p>
 <input id="mmoName" maxlength="16" placeholder="Nome" value="${esc(M.name)}"><br>
 <select id="mmoCls">${Object.entries(CLASSES).map(([k,c])=>`<option value="${k}" ${M.cls===k?'selected':''}>${c.n} — ${c.desc}</option>`).join('')}</select><br>
 <label>Cor <input id="mmoLook" type="color" value="${esc(M.look)}"></label><br>
 <button onclick="mmoCreateGo()">Criar / aplicar</button>`);};
window.mmoCreateGo=function(){const old=cls();M.name=(document.getElementById('mmoName').value||'H4').slice(0,16);
 M.cls=document.getElementById('mmoCls').value;M.look=document.getElementById('mmoLook').value;const c=cls();
 if(!M.created){P.maxhp=c.hp;P.hp=c.hp;P.maxmp=c.mp;P.mp=c.mp;P.dmg=c.dmg;addItem('espada_curta');}
 else{P.maxhp+=c.hp-old.hp;P.maxmp+=c.mp-old.mp;P.dmg+=c.dmg-old.dmg;P.hp=Math.min(P.maxhp,Math.max(1,P.hp));}
 M.created=true;M.title=c.n+' da Miragem';closePanel();hud();save();skillBar();
 log('🧙 '+M.name+' · '+c.n+' criado!');ach('char','Personagem criado');};
const startBtn=document.getElementById('start');
if(startBtn)startBtn.addEventListener('click',e=>{if(!M.created){e.stopImmediatePropagation();e.preventDefault();
 document.getElementById('title').style.display='none';started=true;mmoCreate();log('Crie teu personagem pra começar.');hud();}},true);
const title=document.getElementById('title');
if(title){const b=document.createElement('button');b.textContent='🧙 PERSONAGEM / CLASSE';b.style.marginTop='10px';
 b.onclick=()=>{title.style.display='none';started=true;mmoCreate();};title.appendChild(b);
 const p=document.createElement('p');p.innerHTML='<small>v4 MMORPG: classes, inventário, equipamentos, mercado, banco, party NPC, guild local, chat local, portais, clima, PvP arena e cliente de servidor opcional. Online real só com servidor hospedado.</small>';title.appendChild(p);}
/* ---------- alvo / combate / skills ---------- */
window.mmoTarget=function(){let best=null,bd=1e18;enemies.forEach(e=>{if(e.hp>0){const d=Math.hypot(e.x-P.x,e.y-P.y);if(d<bd){bd=d;best=e;}}});
 target=best;if(target)log('🎯 Alvo: '+target.kind+' ('+Math.round(bd/T)+' tiles)');else log('Sem alvo perto.');return target;};
function nearest(r){if(target&&target.hp>0&&Math.hypot(target.x-P.x,target.y-P.y)<r)return target;
 let best=null,bd=r;enemies.forEach(e=>{if(e.hp>0){const d=Math.hypot(e.x-P.x,e.y-P.y);if(d<bd){bd=d;best=e;}}});return best;}
function aoe(r,mult,status){let n=0;enemies.slice().forEach(e=>{if(e.hp>0&&Math.hypot(e.x-P.x,e.y-P.y)<r){if(status)e['st_'+status]=Date.now()+4000;hurt(e,(P.dmg*mult)+Math.random()*10);n++;}});
 burst3(P.x,P.y,0xffc94d,22);return n;}
window.mmoSkill=function(i){if(inside){log('Habilidade só fora de casa.');return;}
 const s=cls().skills[i];if(!s)return;const now=Date.now();
 if((M.cd[i]||0)>now){log('⏳ '+s[0]+' em recarga.');return;}
 if(P.mp<s[1]){log('MP insuficiente pra '+s[0]+'.');return;}
 P.mp-=s[1];M.cd[i]=now+s[2]*1000;beep(620+i*140,.22,'sine');
 const t=nearest(240);
 if(i===0){if(M.cls==='druida'){P.hp=Math.min(P.maxhp,P.hp+55+P.lv*4);log('💚 Cura Natural +HP');burst3(P.x,P.y,0x66ff99,18);}
  else if(t)hurt(t,P.dmg*1.7+Math.random()*12);else log('Sem alvo pra '+s[0]+'.');}
 else if(i===1){if(M.cls==='cavaleiro'){shieldUntil=now+6000;log('🛡️ Muralha: dano reduzido por 6s');}
  else if(M.cls==='paladino'){P.hp=Math.min(P.maxhp,P.hp+70+P.lv*5);log('✨ Luz Curativa');}
  else aoe(M.cls==='mago'?150:120,1.5,M.cls==='druida'?'poison':M.cls==='mago'?'burn':null);}
 else{if(M.cls==='guerreiro'){buffUntil=now+8000;log('🔥 Fúria: +dano por 8s');}
  else if(M.cls==='cavaleiro'||M.cls==='paladino'){shieldUntil=now+9000;P.hp=Math.min(P.maxhp,P.hp+45);log('✨ Aura protetora ativa');}
  else if(M.cls==='druida'){P.hp=P.maxhp;log('🌿 Bênção da Floresta: HP cheio');}
  else if(M.cls==='arqueiro'){const e=nearest(200);if(e){e.st_stun=now+3500;hurt(e,P.dmg*1.4);}log('🪤 Armadilha ativada');}
  else aoe(190,2.6,'burn');}
 hud();save();};
const _attack=attack;
attack=function(){if(duel&&duel.hp>0&&Math.hypot(duel.x-P.x,duel.y-P.y)<90){if(P.cd>0)return;P.cd=.34;P.atk=.22;
  duel.hp-=P.dmg+Math.random()*8;burst3(duel.x,duel.y,0xffcc33,10);beep(200,.07,'sawtooth');
  if(duel.hp<=0)winDuel();return;}
 if((M.cls==='arqueiro'||M.cls==='mago')&&!inside){const t=nearest(230);
  if(t&&Math.hypot(t.x-P.x,t.y-P.y)>62){if(P.cd>0)return;P.cd=.4;P.atk=.22;faceX=(t.x-P.x)/Math.hypot(t.x-P.x,t.y-P.y);faceY=(t.y-P.y)/Math.hypot(t.x-P.x,t.y-P.y);
   shots.push({x:P.x,y:P.y,vx:faceX*460,vy:faceY*460,l:1.4,mesh:null});beep(500,.08,'square');return;}}
 _attack();};
const _hurt=hurt;
hurt=function(e,d){const was=e.hp>0;if(Date.now()<buffUntil)d*=1.35;if(Math.random()<.12){d*=1.8;log('💥 Crítico!');}
 _hurt(e,d);if(was&&e.hp<=0){M.killsTotal++;const loot=LOOT[e.kind];
  if(loot&&Math.random()<(e.kind==='dragon'?1:.55)){addItem(loot);log('🎒 Loot: '+ITEMS[loot].n);}
  if(Math.random()<.18)addItem(Math.random()<.5?'pocao_vida':'pocao_mana');
  qprog('daily_kills');qprog('weekly_kills');qprog('kill_'+e.kind);
  if(M.killsTotal>=25)ach('k25','25 criaturas derrotadas');if(e.kind==='dragon')ach('dragon','Dragão derrotado');
  const kind=e.kind,home=e.home.slice();
  setTimeout(()=>{if(kind==='dragon')return;spawn(kind,home[0]/T,home[1]/T);
   const ne=enemies[enemies.length-1];if(ne&&!ne.mesh){ne.mesh=makeEnemyMesh(ne);if(atlasTex)applySprite(ne.mesh,EN_SPR[kind],2.5);}},30000);
  save();}};
/* ---------- inventário / equipamentos ---------- */
function recalcEquip(){P.dmg-=M.bonus.dmg;P.maxhp-=M.bonus.hp;P.maxmp-=M.bonus.mp;M.bonus={dmg:0,hp:0,mp:0};
 for(const slot in M.equip){const it=ITEMS[M.equip[slot]];if(!it)continue;M.bonus.dmg+=it.dmg||0;M.bonus.hp+=it.hp||0;M.bonus.mp+=it.mp||0;}
 P.dmg+=M.bonus.dmg;P.maxhp+=M.bonus.hp;P.maxmp+=M.bonus.mp;P.hp=Math.min(P.hp,P.maxhp);P.mp=Math.min(P.mp,P.maxmp);}
window.mmoInv=function(){const eq=Object.entries(M.equip).map(([s,id])=>`${s}: <b>${esc(ITEMS[id]?.n||id)}</b> <button onclick="mmoUnequip('${s}')">tirar</button>`).join('<br>')||'nada equipado';
 const items=Object.entries(M.inv).filter(([,q])=>q>0).map(([id,q])=>{const it=ITEMS[id]||{n:id,preco:10,peso:1,rar:'comum',icon:'item_ouro'};
  return `<div class="invItem" draggable="true">${itemIcon(it.icon||'item_ouro',40)}<br><b>${esc(it.n)}</b> x${q}<br>${it.rar} · ${it.peso}kg · ${it.preco}🪙<br>
  ${it.slot?`<button onclick="mmoEquip('${id}')">Equipar</button>`:''}${it.uso?`<button onclick="mmoUse('${id}')">Usar</button>`:''}
  <button onclick="mmoSell('${id}')">Vender</button></div>`;}).join('')||'<p>Mochila vazia. Derrote criaturas pra loot.</p>';
 panel(`<h2>🎒 ${esc(M.name)} · ${cls().n}</h2><p>${esc(M.title)} · Nv ${P.lv} · ⚔ ${P.dmg} · HP ${Math.ceil(P.hp)}/${P.maxhp} · MP ${Math.ceil(P.mp)}/${P.maxmp}<br>
 Peso ${weight()}/${cap()}kg · Banco ${M.bank}🪙 · Pontos de habilidade: ${M.skillPts} <button onclick="mmoTree()">Árvore</button></p>
 <h3>Equipamentos</h3><p>${eq}</p><div class="invGrid">${items}</div>`);};
window.mmoEquip=function(id){const it=ITEMS[id];if(!it||!it.slot||!M.inv[id])return;
 if(M.equip[it.slot])addItem(M.equip[it.slot]);M.inv[id]--;if(M.inv[id]<=0)delete M.inv[id];
 M.equip[it.slot]=id;recalcEquip();log('⚔ Equipado: '+it.n);hud();save();mmoInv();};
window.mmoUnequip=function(slot){if(!M.equip[slot])return;addItem(M.equip[slot]);delete M.equip[slot];recalcEquip();hud();save();mmoInv();};
window.mmoUse=function(id){if(!M.inv[id])return;const it=ITEMS[id];
 if(it.uso==='hp')P.hp=Math.min(P.maxhp,P.hp+90);if(it.uso==='mp')P.mp=Math.min(P.maxmp,P.mp+70);
 M.inv[id]--;if(M.inv[id]<=0)delete M.inv[id];beep(520,.2,'sine');hud();save();mmoInv();};
window.mmoSell=function(id){if(!M.inv[id])return;const v=Math.max(1,Math.round((ITEMS[id]?.preco||10)*.55));
 M.inv[id]--;if(M.inv[id]<=0)delete M.inv[id];P.gold+=v;log('🪙 Vendido por '+v);hud();save();mmoInv();};
window.mmoTree=function(){panel(`<h2>🌳 Árvore de habilidades</h2><p>Pontos: ${M.skillPts}. Cada ponto: +2 dano, +12 HP ou +10 MP permanente.</p>
 <button onclick="mmoSpend('dmg')">+2 Dano</button><button onclick="mmoSpend('hp')">+12 HP</button><button onclick="mmoSpend('mp')">+10 MP</button>
 <p>${cls().skills.map(s=>esc(s[0])+' — '+s[1]+' MP, recarga '+s[2]+'s').join('<br>')}</p>`);};
window.mmoSpend=function(w){if(M.skillPts<=0){log('Sem pontos. Suba de nível.');return;}M.skillPts--;
 if(w==='dmg')P.dmg+=2;if(w==='hp'){P.maxhp+=12;P.hp+=12;}if(w==='mp'){P.maxmp+=10;P.mp+=10;}hud();save();mmoTree();};
/* ---------- quests ---------- */
function ensureQuests(){const today=new Date().toISOString().slice(0,10),week=today.slice(0,4)+'-W'+Math.ceil(new Date().getDate()/7);
 const add=(id,n,goal,reward,period)=>{if(!M.quests[id]||(period&&M.quests[id].period!==period))
  M.quests[id]={n,goal,prog:0,reward,period:period||'',done:false,claimed:false};};
 add('daily_kills','Diária: derrote 12 criaturas',12,180,today);
 add('weekly_kills','Semanal: derrote 60 criaturas',60,900,week);
 add('kill_wolf','Caça: derrote 6 lobos',6,260);add('kill_ghost','Caça: derrote 5 fantasmas',5,420);
 add('kill_scorpion','Caça: derrote 6 escorpiões',6,340);add('explore','Exploração: descubra 6 regiões',6,300);
 M.quests.explore.prog=Object.keys(M.discovered).length;}
window.mmoQuests=function(){ensureQuests();
 panel('<h2>📜 Missões</h2>'+Object.entries(M.quests).map(([id,q])=>
 `<p><b>${esc(q.n)}</b> — ${Math.min(q.prog||0,q.goal)}/${q.goal} · recompensa ${q.reward}🪙
 ${(q.prog||0)>=q.goal&&!q.claimed?`<button onclick="mmoClaim('${id}')">Entregar</button>`:q.claimed?'✅':''}</p>`).join('')
 +`<p>Principal atual: ${esc(questText())}</p><h3>Conquistas</h3><p>${Object.keys(M.ach).join(', ')||'nenhuma ainda'}</p>`);};
window.mmoClaim=function(id){ensureQuests();const q=M.quests[id];if(!q||q.claimed||(q.prog||0)<q.goal)return;
 q.claimed=true;q.done=true;P.gold+=q.reward;P.xp+=60;levelCheck();log('📜 +'+q.reward+' ouro da missão');hud();save();mmoQuests();};
/* ---------- mercado / banco / trade NPC ---------- */
window.mmoMarket=function(){const daySeed=[...new Date().toISOString().slice(0,10)].reduce((a,c)=>a+c.charCodeAt(0),0);
 const offers=['espada_miragem','cajado_runico','arco_longo','armadura_placas','escudo_torre','anel_vida','amuleto_mana','pocao_vida','pocao_mana']
 .map(id=>{const it=ITEMS[id],price=Math.round(it.preco*(0.85+((daySeed+id.length*7)%40)/100));
  return `<div class="invItem">${itemIcon(it.icon,40)}<br><b>${it.n}</b><br>${it.rar} · ${price}🪙<br><button onclick="mmoBuyItem('${id}',${price})">Comprar</button></div>`;}).join('');
 panel(`<h2>🏦 Mercado e Banco</h2><p>Ouro ${P.gold} · Banco ${M.bank} (protegido da morte)</p>
 <button onclick="mmoBank(100)">Depositar 100</button><button onclick="mmoBank(-100)">Sacar 100</button>
 <button onclick="mmoBank(999999)">Depositar tudo</button><h3>Ofertas do dia (preço varia por dia)</h3><div class="invGrid">${offers}</div>
 <p><small>Vender: na mochila 🎒. Troca com aventureiro NPC no Social 👥.</small></p>`);};
window.mmoBuyItem=function(id,price){if(weight()+(ITEMS[id].peso||0)>cap()){log('Mochila pesada demais.');return;}
 if(P.gold<price){log('Ouro insuficiente.');return;}P.gold-=price;addItem(id);log('🛒 Comprou '+ITEMS[id].n);hud();save();mmoMarket();};
window.mmoBank=function(v){if(v>0){const d=Math.min(v,P.gold);P.gold-=d;M.bank+=d;}else{const d=Math.min(-v,M.bank);M.bank-=d;P.gold+=d;}
 hud();save();mmoMarket();};
/* ---------- social: party NPC, guild, amigos, PvP arena ---------- */
function spawnCompanion(name,color){const mesh=makeChar(color,'hood');scene.add(mesh);
 const c={name,x:P.x+40,y:P.y+40,mesh,cd:0};companions.push(c);return c;}
window.mmoSocial=function(){panel(`<h2>👥 Social (offline = NPCs)</h2>
 <p>Party: ${M.party.join(', ')||'sozinho'}<br>Guild: ${esc(M.guild||'nenhuma')}<br>Amigos: ${M.friends.join(', ')||'nenhum'}<br>Vitórias PvP arena: ${M.duelWins}</p>
 ${NPC_AV.map((n,i)=>`<p>${esc(n)} <button onclick="mmoParty(${i})">${M.party.includes(n)?'Sair':'Convidar'}</button>
 <button onclick="mmoFriend(${i})">Amigo</button> <button onclick="mmoTrade(${i})">Trocar</button></p>`).join('')}
 <input id="guildName" maxlength="24" placeholder="Nome da guild" value="${esc(M.guild)}">
 <button onclick="mmoGuild()">Criar guild local</button><br>
 <button onclick="mmoDuel()">⚔ PvP Arena vs Kael (NPC)</button>
 <button onclick="mmoRanking()">🏆 Ranking local</button>
 <p><small>Jogadores reais exigem servidor hospedado — ver ⚙️ Servidor.</small></p>`);};
window.mmoParty=function(i){const n=NPC_AV[i];const ix=M.party.indexOf(n);
 if(ix>=0){M.party.splice(ix,1);const c=companions.find(c=>c.name===n);if(c){scene.remove(c.mesh);companions=companions.filter(x=>x!==c);}}
 else{if(M.party.length>=3){log('Party cheia (3).');return;}M.party.push(n);spawnCompanion(n,[0x2e7b8a,0xb8542e,0x2e7d32,0x7b4aa0][i]);log('👥 '+n+' entrou na party e te segue/ajuda.');}
 save();mmoSocial();};
window.mmoFriend=function(i){const n=NPC_AV[i];if(!M.friends.includes(n))M.friends.push(n);save();mmoSocial();};
window.mmoGuild=function(){M.guild=document.getElementById('guildName').value.slice(0,24)||'H4YZ1N';
 ach('guild','Guild criada');log('🏰 Guild '+M.guild+' criada (local).');save();mmoSocial();};
window.mmoTrade=function(i){const offer=[['pocao_vida',40],['anel_vida',330],['chave_dourada',95]][i%3];
 panel(`<h2>🤝 Troca com ${esc(NPC_AV[i])}</h2><p>Ele oferece <b>${ITEMS[offer[0]].n}</b> por ${offer[1]}🪙.</p>
 <button onclick="mmoBuyItem('${offer[0]}',${offer[1]});mmoSocial()">Aceitar troca</button>`);};
window.mmoRanking=function(){const rows=[['Lyra (NPC)',4200],['Kael (NPC)',3600],[M.name+' (você)',P.lv*500+M.killsTotal*25+P.gold],['Thom (NPC)',2100]]
 .sort((a,b)=>b[1]-a[1]);panel('<h2>🏆 Ranking local</h2>'+rows.map((r,i)=>`<p>${i+1}. ${esc(r[0])} — ${r[1]} pts</p>`).join(''));};
window.mmoDuel=function(){if(duel){log('Duelo já rolando.');return;}closePanel();
 P.x=130.5*T;P.y=88*T;const mesh=makeChar(0x7b4aa0,'cone');scene.add(mesh);
 duel={name:'Kael (NPC)',x:P.x+5*T,y:P.y,hp:260+P.lv*25,maxhp:260+P.lv*25,mesh,cd:0};
 log('⚔ PvP Arena: derrote Kael! Ataque X / habilidades 1-3.');};
function winDuel(){M.duelWins++;P.gold+=300;P.xp+=120;levelCheck();ach('pvp','Vitória na arena');
 panel('<h2>🏆 Vitória PvP!</h2><p>+300 ouro +120 XP. Vitórias: '+M.duelWins+'</p>');
 scene.remove(duel.mesh);duel=null;hud();save();}
/* ---------- chat local + servidor ---------- */
function chatAdd(ch,who,msg){M.chat.push({ch,who,msg,t:Date.now()});M.chat=M.chat.slice(-60);save();}
window.mmoChat=function(){const lines=M.chat.slice(-18).map(c=>`<p><small>[${esc(c.ch)}]</small> <b>${esc(c.who)}:</b> ${esc(c.msg)}</p>`).join('')||'<p>Sem mensagens. NPCs respondem aqui (offline).</p>';
 panel(`<h2>💬 Chat ${M.online?'🟢 servidor':'⚪ local NPC'}</h2><div style="max-height:40vh;overflow:auto">${lines}</div>
 <select id="chatCh"><option>global</option><option>proximidade</option><option>guild</option></select>
 <input id="chatMsg" maxlength="120" placeholder="Mensagem"><button onclick="mmoSendChat()">Enviar</button>`);};
window.mmoSendChat=function(){const msg=document.getElementById('chatMsg').value.trim();if(!msg)return;
 const ch=document.getElementById('chatCh').value;chatAdd(ch,M.name,msg);
 if(M.online&&M.server)fetch(M.server.replace(/\/$/,'')+'/chat',{method:'POST',headers:{'Content-Type':'application/json'},
  body:JSON.stringify({name:M.name,ch,msg})}).catch(()=>{});
 setTimeout(()=>{const reply=/drag/i.test(msg)?'O dragão fica no vulcão, nordeste. Leva poção!':
  /oi|olá|ola/i.test(msg)?'Oi! Bora caçar nos campos?':/guild/i.test(msg)?(M.guild?'Nossa guild '+M.guild+' tá crescendo!':'Cria uma guild no Social 👥'):
  'Entendido. Te vejo na Cidade Central!';
  chatAdd(ch,NPC_AV[Math.floor(Math.random()*NPC_AV.length)],reply);
  if(document.getElementById('panel').style.display==='block')mmoChat();},700);
 mmoChat();};
/* ---------- portais / teleporte / masmorra ---------- */
window.mmoPortals=function(){panel('<h2>🌀 Portais (50🪙, cidade grátis)</h2>'+landmarks.map((l,i)=>
 `<p>${esc(l.n)} <button onclick="mmoTeleport(${i})">Teleportar</button></p>`).join('')
 +`<button onclick="mmoDungeon()">💀 Masmorra do Vulcão (elite)</button>`);};
window.mmoTeleport=function(i){const l=landmarks[i];const cost=i===0?0:50;
 if(P.gold<cost){log('Ouro insuficiente pro portal.');return;}P.gold-=cost;
 if(inside)exitHouse();P.x=(l.x+.5)*T;P.y=(l.y+2.5)*T;M.discovered[l.n]=1;closePanel();
 log('🌀 Teleportou: '+l.n);burst3(P.x,P.y,0x7b2cff,26);hud();save();};
window.mmoDungeon=function(){if(inside)exitHouse();P.x=226*T;P.y=48*T;closePanel();
 for(let i=0;i<6;i++){spawn(['skeleton','ghost','orc'][i%3],222+Math.random()*10,44+Math.random()*10);
  const e=enemies[enemies.length-1];e.hp*=1.8;e.maxhp=e.hp;e.elite=true;e.mesh=makeEnemyMesh(e);
  if(atlasTex)applySprite(e.mesh,EN_SPR[e.kind],3);}
 log('💀 Masmorra do Vulcão: elites! Loot melhor.');ach('dungeon','Entrou na masmorra');};
/* ---------- settings / servidor ---------- */
window.mmoSettings=function(){panel(`<h2>⚙️ Configurações e Servidor</h2>
 <p>Qualidade: <button onclick="mmoQuality('alta')">Alta</button><button onclick="mmoQuality('leve')">Leve (FPS)</button> atual ${M.quality}<br>
 Som efeitos: <input type="range" min="0" max="100" value="${M.vol.sfx}" onchange="mmoVol(this.value)"></p>
 <h3>🌐 Servidor MMORPG (opcional)</h3>
 <p><small>Sem servidor hospedado o jogo roda offline completo. Com <b>server/server.py</b> rodando num host HTTPS, cola a URL: sincroniza posição/chat e valida movimento no servidor.</small></p>
 <input id="srvUrl" style="width:88%" placeholder="https://teu-servidor" value="${esc(M.server)}">
 <button onclick="mmoConnect()">Conectar / testar</button>
 <p>Status: ${M.online?'🟢 conectado':'⚪ offline'}</p>
 <button onclick="mmoCreate()">🧙 Trocar personagem/classe</button>`);};
window.mmoQuality=function(q){M.quality=q;renderer.setPixelRatio(q==='leve'?1:Math.min(devicePixelRatio||1,2));
 renderer.shadowMap.enabled=q!=='leve';save();log('Qualidade: '+q);mmoSettings();};
window.mmoVol=function(v){M.vol.sfx=+v;save();beep(660,.15,'sine');};
const _beep=beep;beep=function(f,d,type,v){_beep(f,d,type,(v==null?.04:v)*(M.vol.sfx/80));};
window.mmoConnect=async function(){M.server=document.getElementById('srvUrl').value.trim();save();
 if(!M.server){M.online=false;mmoSettings();return;}
 try{const r=await fetch(M.server.replace(/\/$/,'')+'/health');const j=await r.json();
  M.online=!!j.ok;log(M.online?'🟢 Servidor conectado: '+(j.players??0)+' online':'Servidor respondeu sem ok');}
 catch(e){M.online=false;log('🔴 Servidor não respondeu (precisa HTTPS acessível). Offline continua.');}
 save();mmoSettings();};
/* morte / level hooks chamados pelo código original editado */
window.__mmoDeath=function(){M.deaths.push({t:Date.now(),lv:P.lv,area:areaName(P.x,P.y)});M.deaths=M.deaths.slice(-20);
 panel(`<h2>💀 Você caiu</h2><p>Renasceu na Cidade Central. Penalidade: 40🪙 (banco protegido: ${M.bank}🪙).<br>Mortes: ${M.deaths.length}</p>`);save();};
window.__mmoLevel=function(){M.skillPts++;log('🌳 +1 ponto de habilidade (🎒 > Árvore)');};
/* portais 3D visuais */
try{[[130,90],[215,64],[28,152],[130,42]].forEach(([x,y])=>{
 const ring=new THREE.Mesh(new THREE.TorusGeometry(1.7,.16,10,28),
  new THREE.MeshStandardMaterial({color:0x7b2cff,emissive:0x7b2cff,emissiveIntensity:1.6}));
 ring.position.set(x+.5,2,y+.5);exteriorGroup.add(ring);});}catch(e){}
/* clima: chuva de partículas */
let rain=null;try{const g=new THREE.BufferGeometry();const pts=[];
 for(let i=0;i<700;i++)pts.push((Math.random()-.5)*60,Math.random()*25,(Math.random()-.5)*60);
 g.setAttribute('position',new THREE.Float32BufferAttribute(pts,3));
 rain=new THREE.Points(g,new THREE.PointsMaterial({color:0x9fd0ff,size:.14,transparent:true,opacity:.75}));
 rain.visible=false;scene.add(rain);}catch(e){}
/* loop de sistemas (companions, duelo, status, clima, coords, sync) */
setInterval(()=>{if(!started)return;const now=Date.now();
 M.discovered[areaName(P.x,P.y)]=1;
 co.textContent=`📍 ${Math.floor(P.x/T)},${Math.floor(P.y/T)} · ${M.weather==='chuva'?'🌧️':M.weather==='neblina'?'🌫️':'☀️'} ${M.weather} · ${M.online?'🟢 online':'⚪ offline'}`;
 if(target&&target.hp>0){tf.style.display='block';
  tf.innerHTML=`🎯 <b>${target.kind}</b> HP ${Math.ceil(target.hp)}/${target.maxhp}<div class="bar" style="width:150px"><div class="fill" style="background:#e11;width:${Math.max(0,target.hp/target.maxhp*100)}%"></div></div>`;}
 else tf.style.display='none';
 enemies.forEach(e=>{if(e.hp<=0)return;
  if(e.st_poison&&e.st_poison>now&&Math.random()<.25)_hurt(e,3);
  if(e.st_burn&&e.st_burn>now&&Math.random()<.25)_hurt(e,4);
  if(e.st_stun&&e.st_stun>now){e.cd=Math.max(e.cd,.3);}});
 companions.forEach((c,i)=>{const tx=P.x+(i-1)*46,ty=P.y+52,d=Math.hypot(tx-c.x,ty-c.y);
  if(d>24){c.x+=(tx-c.x)*.08;c.y+=(ty-c.y)*.08;}
  c.mesh.visible=!inside;c.mesh.position.set(c.x/T,Math.abs(Math.sin(now/180+i))*.08,c.y/T);
  c.mesh.rotation.y=Math.atan2(P.x-c.x,P.y-c.y);c.cd-=0.12;
  const e=nearest(150);if(e&&c.cd<=0&&Math.hypot(e.x-c.x,e.y-c.y)<170){c.cd=1.3;hurt(e,9+P.lv*1.5);}});
 if(duel&&duel.hp>0){const d=Math.hypot(P.x-duel.x,P.y-duel.y);
  if(d>52){duel.x+=(P.x-duel.x)/d*150*.12;duel.y+=(P.y-duel.y)/d*150*.12;}
  duel.mesh.position.set(duel.x/T,0,duel.y/T);duel.mesh.rotation.y=Math.atan2(P.x-duel.x,P.y-duel.y);
  duel.cd-=0.12;if(d<58&&duel.cd<=0){duel.cd=1;let dmg=11+P.lv*1.4;if(now<shieldUntil)dmg*=.35;
   P.hp-=dmg;burst3(P.x,P.y,0xff3333,8);log('⚔ Kael te acertou -'+Math.round(dmg));hud();
   if(P.hp<=0){P.hp=P.maxhp;P.x=130.5*T;P.y=95.5*T;scene.remove(duel.mesh);duel=null;log('💀 Perdeu o duelo. Sem penalidade.');}}}
 weatherT+=0.12;if(weatherT>90){weatherT=0;M.weather=['sol','chuva','neblina'][Math.floor(Math.random()*3)];
  log('🌦️ Clima: '+M.weather);save();}
 if(rain){rain.visible=M.weather==='chuva'&&!inside;
  rain.position.set(P.x/T,0,P.y/T);rain.rotation.y=now/9000;}
 try{scene.fog.near=M.weather==='neblina'?18:55;scene.fog.far=M.weather==='neblina'?62:150;}catch(e){}
 const dr=enemies.find(e=>e.kind==='dragon'&&e.hp>0);
 if(dr&&dr.hp<dr.maxhp*.5&&!dr.enraged){dr.enraged=true;kinds.dragon.dmg=42;kinds.dragon.sp=95;
  log('🐲 O Dragão enfureceu! Fase 2: mais rápido e forte.');}
 if(M.online&&M.server&&Math.random()<.12)fetch(M.server.replace(/\/$/,'')+'/move',{method:'POST',
  headers:{'Content-Type':'application/json'},body:JSON.stringify({name:M.name,x:P.x/T,y:P.y/T,lv:P.lv,cls:M.cls})}).catch(()=>{M.online=false;});
},120);
M.party.slice().forEach((n,i)=>{if(!companions.find(c=>c.name===n))spawnCompanion(n,[0x2e7b8a,0xb8542e,0x2e7d32,0x7b4aa0][NPC_AV.indexOf(n)]||0x888888);});
skillBar();ensureQuests();
addEventListener('keydown',e=>{if(!started)return;if(e.code==='Digit1')mmoSkill(0);if(e.code==='Digit2')mmoSkill(1);
 if(e.code==='Digit3')mmoSkill(2);if(e.code==='Tab'){e.preventDefault();mmoTarget();}
 if(e.code==='KeyI')mmoInv();if(e.code==='KeyM')mmoPortals();});
const _hud=hud;hud=function(){_hud();const nm=document.getElementById('name');
 if(nm)nm.textContent=`${M.name} · ${cls().n} Nv ${P.lv} · ⚔ ${P.dmg}`;};
hud();
window.__mmo={M,CLASSES,ITEMS,skill:window.mmoSkill,inv:window.mmoInv,target:window.mmoTarget};
})();

