// H4 Miragem v7.2 — expansao v6: profissoes, torre de ondas, pet/montaria,
// leilao NPC (rotulado), faccoes/contratos, casa propria, titulos, chefe mundial.
// Sistemas reais offline, salvos em P.v6 (save existente preservado).
(function(){
'use strict';
function st(){if(typeof P==='undefined')return null;
 if(!P.v6||typeof P.v6!=='object')P.v6={};
 const d={prof:{mineracao:{lv:1,xp:0},lenhador:{lv:1,xp:0},herbalismo:{lv:1,xp:0},pesca:{lv:1,xp:0}},
  pet:null,petLv:1,petBonus:{dmg:0,hp:0},mount:false,fac:null,rep:{},casa:-1,
  torre:{best:0},titulos:[],titulo:'',contratoDia:'',bossKills:0};
 for(const k in d)if(P.v6[k]===undefined)P.v6[k]=d[k];
 if(!P.mats)P.mats={ferro:0,madeira:0,cristal:0};
 return P.v6;}
const S=st();if(!S)return;
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
function done(msg){if(msg)log(msg);if(window.hud)hud();if(window.save)save();chip();}
/* ---------- chip de status (pet/titulo) ---------- */
const chipEl=document.createElement('div');chipEl.id='chipStatus';
chipEl.style.cssText='position:absolute;top:52px;right:12px;z-index:8;padding:5px 10px;border-radius:999px;background:#140b2bd9;color:#ffd76a;border:1px solid #ffd76a88;font:600 12px system-ui;display:none';
document.getElementById('game').appendChild(chipEl);
function chip(){const p=S.pet?PETS[S.pet]:null;
 const t=[S.titulo?'👑 '+S.titulo:'',p?p.e+' '+p.n+' Nv '+S.petLv:'',S.mount?'🐴 Montaria':''].filter(Boolean).join(' · ');
 chipEl.textContent=t;chipEl.style.display=t?'block':'none';}
/* ---------- profissoes ---------- */
const PROFS={
 mineracao:{n:'⛏️ Mineração',tiles:[2,5,15],dica:'perto de pedra/montanha',mat:'ferro'},
 lenhador:{n:'🪓 Lenhador',tiles:[1,16],dica:'perto de árvores/pinheiros',mat:'madeira'},
 herbalismo:{n:'🌿 Herbalismo',tiles:[0,6,12],dica:'na grama/flores/pântano',mat:'cristal'},
 pesca:{n:'🎣 Pesca',tiles:[3],dica:'na beira da água',mat:null}};
let profCd=0;
function pertoTiles(tipos){const px=Math.floor(P.x/T),py=Math.floor(P.y/T);
 for(let y=py-2;y<=py+2;y++)for(let x=px-2;x<=px+2;x++)
  if(tiles[y]&&tipos.includes(tiles[y][x]))return true;return false;}
window.h4Prof=function(id){const pr=PROFS[id];if(!pr)return;
 const agora=Date.now();if(agora<profCd){log('⏳ Descansa '+Math.ceil((profCd-agora)/1000)+'s');return;}
 if(typeof inside!=='undefined'&&inside){log('Profissão só fora de casa.');return;}
 if(!pertoTiles(pr.tiles)){log(pr.n+': precisa estar '+pr.dica+'.');return;}
 profCd=agora+5000;const p=S.prof[id];
 const q=1+(p.lv>=3?1:0)+(Math.random()<.3?1:0);
 let ganho='';
 if(pr.mat){P.mats[pr.mat]+=q;ganho='+'+q+' '+pr.mat;}
 else{const g=15*q+Math.floor(Math.random()*20);P.gold+=g;ganho='+'+g+' ouro (peixe vendido)';
  if(Math.random()<.25){P.pot++;ganho+=' +1 poção';}}
 p.xp+=12;let up='';
 if(p.xp>=p.lv*50){p.xp-=p.lv*50;p.lv++;up=' ⭐ '+pr.n+' Nv '+p.lv+'!';}
 if(window.beep)beep(660,.12,'triangle');
 done(pr.n+' '+ganho+' (+12 XP profissão)'+up);window.h4Reino('prof');};
/* ---------- torre de ondas ---------- */
let torreAtiva=false,torreOnda=0,torreRefs=[],torreTimer=null;
function spawnElite(kind,tx,ty,mult){spawn(kind,tx,ty);
 const e=enemies[enemies.length-1];e.hp=Math.round(e.hp*mult);e.maxhp=e.hp;e.elite=true;
 e.mesh=makeEnemyMesh(e);if(typeof atlasTex!=='undefined'&&atlasTex)applySprite(e.mesh,EN_SPR[kind],3);
 return e;}
function onda(n){torreOnda=n;torreRefs=[];
 const kindsOnda=['slime','skeleton','spider','wolf','orc','scorpion','ghost'];
 const qtd=Math.min(3+n,10);
 for(let i=0;i<qtd;i++){const a=(i/qtd)*Math.PI*2;
  torreRefs.push(spawnElite(kindsOnda[(n+i)%kindsOnda.length],
   P.x/T+Math.cos(a)*7,P.y/T+Math.sin(a)*7,1+n*.35));}
 log('🏯 Torre — Onda '+n+': '+qtd+' criaturas!');if(window.beep)beep(392,.25,'sawtooth',.05);}
window.h4Torre=function(){if(torreAtiva){window.h4Reino('torre');return;}
 if(typeof inside!=='undefined'&&inside)exitHouse();
 P.x=226*T;P.y=48*T;closePanel();torreAtiva=true;onda(1);done('🏯 Torre de Ondas: sobreviva! Recorde: onda '+S.torre.best);
 clearInterval(torreTimer);
 torreTimer=setInterval(()=>{if(!torreAtiva){clearInterval(torreTimer);return;}
  if(torreRefs.length&&torreRefs.every(e=>e.hp<=0)){torreRefs=[];
   const ouro=60*torreOnda,xp=40*torreOnda;P.gold+=ouro;P.xp+=xp;
   if(torreOnda>S.torre.best)S.torre.best=torreOnda;
   if(window.levelCheck)levelCheck();
   done('🏆 Onda '+torreOnda+' vencida! +'+ouro+' ouro +'+xp+' XP');
   if(torreOnda>=10){torreAtiva=false;clearInterval(torreTimer);
    P.gold+=1000;done('👑 TORRE CONQUISTADA! +1000 ouro bônus');return;}
   setTimeout(()=>{if(torreAtiva)onda(torreOnda+1);},3000);}},700);};
window.h4TorreSair=function(){torreAtiva=false;clearInterval(torreTimer);torreRefs=[];
 P.x=130.5*T;P.y=95.5*T;closePanel();done('🏯 Saiu da Torre. Recorde: onda '+S.torre.best);};
/* ---------- pet e montaria ---------- */
const PETS={
 slime:{n:'Slimezinho',e:'🟢',preco:300,desc:'regenera HP aos poucos',dmg:0,hp:20},
 lobo:{n:'Lobo Fiel',e:'🐺',preco:800,desc:'+5 dano',dmg:5,hp:0},
 dragaozinho:{n:'Dragãozinho',e:'🐲',preco:2500,desc:'+10 dano, +40 HP',dmg:10,hp:40}};
window.h4Pet=function(id){const p=PETS[id];if(!p)return;
 if(S.pet===id){log(p.e+' já é teu pet ativo.');return;}
 if(P.gold<p.preco){log('Ouro insuficiente pro pet ('+p.preco+').');return;}
 P.gold-=p.preco;
 P.dmg-=S.petBonus.dmg;P.maxhp-=S.petBonus.hp;
 S.pet=id;S.petLv=1;S.petBonus={dmg:p.dmg,hp:p.hp};
 P.dmg+=p.dmg;P.maxhp+=p.hp;P.hp=Math.min(P.maxhp,P.hp+p.hp);
 if(window.beep)beep(880,.25,'triangle');
 done(p.e+' '+p.n+' agora te acompanha! ('+p.desc+')');window.h4Reino('pet');};
window.h4PetFeed=function(){if(!S.pet){log('Sem pet ainda.');return;}
 const custo=50*S.petLv;if(P.gold<custo){log('Alimentar custa '+custo+' ouro.');return;}
 P.gold-=custo;S.petLv++;P.dmg+=1;S.petBonus.dmg+=1;
 done(PETS[S.pet].e+' Pet Nv '+S.petLv+'! +1 dano');window.h4Reino('pet');};
window.h4Mount=function(){if(!S.mount){
  if(P.gold<1500){log('Montaria custa 1500 ouro.');return;}
  P.gold-=1500;S.mount=true;done('🐴 Montaria comprada! Botão Galopar avança rápido.');}
 window.h4Reino('pet');};
let galopeCd=0;
window.h4Galope=function(){if(!S.mount)return;
 const agora=Date.now();if(agora<galopeCd){log('🐴 Galope recarregando…');return;}
 if(typeof inside!=='undefined'&&inside){log('Sem galope dentro de casa.');return;}
 galopeCd=agora+4000;
 for(let i=0;i<6;i++){const nx=P.x+faceX*T,ny=P.y+faceY*T;
  if(blocked(nx,ny))break;P.x=nx;P.y=ny;}
 if(window.beep)beep(520,.15,'triangle');done('🐴 Galopou!');};
setInterval(()=>{if(S.pet==='slime'&&P.hp>0&&P.hp<P.maxhp){P.hp=Math.min(P.maxhp,P.hp+2);if(window.hud)hud();}},4000);
/* ---------- leilao NPC (rotulado, nao e jogador real) ---------- */
function seedDia(){const d=new Date();return d.getFullYear()*372+(d.getMonth()+1)*31+d.getDate();}
function lotes(){const s=seedDia();const base=[
 {n:'🧪 Kit 5 poções',preco:120,aplica:()=>{P.pot+=5;}},
 {n:'⛏️ 6 ferro + 4 madeira',preco:150,aplica:()=>{P.mats.ferro+=6;P.mats.madeira+=4;}},
 {n:'🔮 4 cristais',preco:220,aplica:()=>{P.mats.cristal+=4;}},
 {n:'⚔️ Pergaminho de dano +3',preco:500,aplica:()=>{P.dmg+=3;}},
 {n:'❤️ Elixir de vida +30 HP máx',preco:450,aplica:()=>{P.maxhp+=30;P.hp+=30;}}];
 return base.map((l,i)=>({...l,preco:Math.round(l.preco*(0.8+((s*(i+3))%50)/100))}));}
window.h4Lote=function(i){const l=lotes()[i];if(!l)return;
 if(P.gold<l.preco){log('Ouro insuficiente pro lote.');return;}
 P.gold-=l.preco;l.aplica();done('🔨 Lote arrematado: '+l.n);window.h4Reino('leilao');};
window.h4VenderMat=function(mat){if((P.mats[mat]||0)<1){log('Sem '+mat+' pra vender.');return;}
 const preco={ferro:18,madeira:12,cristal:35}[mat];
 const mult=0.8+(seedDia()%50)/100,g=Math.round(preco*mult);
 P.mats[mat]--;P.gold+=g;done('💰 Vendeu 1 '+mat+' por '+g+' ouro (preço do dia)');window.h4Reino('leilao');};
/* ---------- faccoes e contratos ---------- */
const FACS={luz:{n:'☀️ Ordem da Luz'},sombras:{n:'🌑 Clã das Sombras'},natureza:{n:'🌲 Guardiões da Natureza'}};
window.h4Fac=function(id){if(!FACS[id])return;S.fac=id;S.rep[id]=S.rep[id]||0;
 done(FACS[id].n+' — você entrou pra facção!');window.h4Reino('fac');};
window.h4Contrato=function(){if(!S.fac){log('Entre numa facção primeiro.');return;}
 const hoje=new Date().toDateString();
 if(S.contratoDia===hoje){log('Contrato de hoje já entregue. Volta amanhã.');return;}
 const entrega={ferro:2,madeira:2,cristal:1};
 for(const k in entrega)if((P.mats[k]||0)<entrega[k]){log('Contrato pede 2 ferro, 2 madeira, 1 cristal. Coleta nas profissões/forja.');return;}
 for(const k in entrega)P.mats[k]-=entrega[k];
 S.contratoDia=hoje;S.rep[S.fac]=(S.rep[S.fac]||0)+25;
 const recomp=150+S.rep[S.fac];P.gold+=recomp;P.xp+=60;if(window.levelCheck)levelCheck();
 done('📜 Contrato entregue! Reputação '+S.rep[S.fac]+' · +'+recomp+' ouro +60 XP');window.h4Reino('fac');};
/* ---------- casa propria ---------- */
function casaPerto(){return houses.find(h=>Math.hypot((h.doorX+.5)*T-P.x,(h.doorY+1.4)*T-P.y)<130);}
window.h4CasaComprar=function(){const h=casaPerto();
 if(!h){log('Fica perto da porta de uma casa pra comprar (1000 ouro).');return;}
 if(S.casa===h.id){log('Essa já é tua casa.');return;}
 if(P.gold<1000){log('Casa custa 1000 ouro.');return;}
 P.gold-=1000;S.casa=h.id;done('🏠 Casa comprada! Descansa nela pra recuperar tudo.');window.h4Reino('casa');};
window.h4CasaIr=function(){if(S.casa<0){log('Sem casa própria ainda.');return;}
 const h=houses[S.casa];if(!h)return;
 if(typeof inside!=='undefined'&&inside)exitHouse();
 P.x=(h.doorX+.5)*T;P.y=(h.doorY+1.6)*T;closePanel();done('🏠 Chegou em casa.');};
window.h4CasaDescansar=function(){if(S.casa<0){log('Sem casa própria ainda.');return;}
 P.hp=P.maxhp;P.mp=P.maxmp;if(window.beep)beep(660,.3,'sine');
 done('🛏️ Descansou em casa: HP/MP cheios!');window.h4Reino('casa');};
window.h4CasaVender=function(){if(S.casa<0)return;S.casa=-1;P.gold+=500;
 done('🏠 Casa vendida por 500 ouro.');window.h4Reino('casa');};
/* ---------- titulos ---------- */
function titulosDisp(){const t=[];
 if(P.lv>=5)t.push('Veterano');if(P.lv>=10)t.push('Lenda Viva');
 if(S.torre.best>=3)t.push('Escalador da Torre');if(S.torre.best>=10)t.push('Conquistador da Torre');
 if(Object.values(S.prof).some(p=>p.lv>=3))t.push('Mestre Artesão');
 if(S.bossKills>=1)t.push('Matador de Chefes');
 if(S.fac&&(S.rep[S.fac]||0)>=50)t.push('Campeão da Facção');
 if(S.pet)t.push('Amigo dos Bichos');if(S.casa>=0)t.push('Proprietário');
 return t;}
window.h4Titulo=function(t){if(!titulosDisp().includes(t))return;S.titulo=t;
 done('👑 Título equipado: '+t);window.h4Reino('titulos');};
/* ---------- chefe mundial (a cada 15 min, perto de um marco) ---------- */
let bossRef=null;
function chefe(){if(bossRef&&bossRef.hp>0)return;
 const l=landmarks[1+Math.floor(Math.random()*(landmarks.length-1))];
 bossRef=spawnElite('orc',l.x+3,l.y+3,6);bossRef.bossV6=true;
 log('👹 CHEFE MUNDIAL apareceu perto de '+l.n+'! Loot grande.');
 if(window.beep)beep(196,.4,'sawtooth',.06);}
setTimeout(chefe,180000);setInterval(chefe,900000);
setInterval(()=>{if(bossRef&&bossRef.hp<=0&&!bossRef.pago){bossRef.pago=true;S.bossKills++;
 P.gold+=800;P.xp+=300;P.pot+=3;if(window.levelCheck)levelCheck();
 done('👹 CHEFE DERROTADO! +800 ouro +300 XP +3 poções');}},800);
/* ---------- hub Reino ---------- */
window.h4Reino=function(sec){
 const nav=[['prof','⛏️ Profissões'],['torre','🏯 Torre'],['pet','🐺 Pet/Montaria'],
  ['leilao','🔨 Leilão'],['fac','🏳️ Facções'],['casa','🏠 Casa'],['titulos','👑 Títulos']]
  .map(([k,n])=>`<button onclick="h4Reino('${k}')">${n}</button>`).join(' ');
 let body='';
 if(sec==='prof'){body='<h3>⛏️ Profissões (coleta real pelo terreno, 5s)</h3>'+Object.entries(PROFS).map(([id,pr])=>{
   const p=S.prof[id];return `<p>${pr.n} Nv ${p.lv} (${p.xp}/${p.lv*50} XP) — ${pr.dica} <button onclick="h4Prof('${id}')">Coletar</button></p>`;}).join('')
  +`<p>Materiais: ⛏️ ${P.mats.ferro} ferro · 🪵 ${P.mats.madeira} madeira · 🔮 ${P.mats.cristal} cristal</p>`;}
 else if(sec==='torre'){body=`<h3>🏯 Torre de Ondas</h3><p>10 ondas de criaturas elite no Vulcão. Recorde: onda ${S.torre.best}. ${torreAtiva?'Onda atual: '+torreOnda:''}</p>
  <button onclick="h4Torre()">▶ ${torreAtiva?'Continuar':'Entrar na Torre'}</button>
  ${torreAtiva?'<button onclick="h4TorreSair()">🚪 Desistir e voltar à cidade</button>':''}`;}
 else if(sec==='pet'){body='<h3>🐺 Pet & Montaria</h3>'+Object.entries(PETS).map(([id,p])=>
   `<p>${p.e} ${p.n} — ${p.desc} · ${p.preco} ouro ${S.pet===id?'(ativo Nv '+S.petLv+')':`<button onclick="h4Pet('${id}')">Comprar</button>`}</p>`).join('')
  +(S.pet?`<button onclick="h4PetFeed()">🍖 Alimentar pet (${50*S.petLv} ouro, +1 dano)</button>`:'')
  +`<p>🐴 Montaria: ${S.mount?'tua! Galope avança 6 casas (4s).':'1500 ouro'} <button onclick="h4Mount()">${S.mount?'OK':'Comprar'}</button></p>`;}
 else if(sec==='leilao'){body='<h3>🔨 Leilão da Miragem</h3><p><small>Lotes de NPCs mercadores (offline, preço muda por dia) — não são jogadores reais.</small></p>'
  +lotes().map((l,i)=>`<p>${l.n} · ${l.preco} ouro <button onclick="h4Lote(${i})">Arrematar</button></p>`).join('')
  +`<p>Vender material: <button onclick="h4VenderMat('ferro')">ferro (${P.mats.ferro})</button>
     <button onclick="h4VenderMat('madeira')">madeira (${P.mats.madeira})</button>
     <button onclick="h4VenderMat('cristal')">cristal (${P.mats.cristal})</button></p>`;}
 else if(sec==='fac'){body='<h3>🏳️ Facções & Contratos</h3>'+Object.entries(FACS).map(([id,f])=>
   `<p>${f.n} · reputação ${S.rep[id]||0} ${S.fac===id?'(tua facção)':`<button onclick="h4Fac('${id}')">Entrar</button>`}</p>`).join('')
  +'<p>📜 Contrato diário: entregar 2 ferro + 2 madeira + 1 cristal → reputação + ouro/XP.</p><button onclick="h4Contrato()">Entregar contrato</button>';}
 else if(sec==='casa'){body=`<h3>🏠 Casa Própria</h3><p>${S.casa>=0?'Tua casa fica no mapa (casa nº '+(S.casa+1)+'). Descansar recupera HP/MP.':'Fica perto da porta de qualquer casa e compra por 1000 ouro.'}</p>
  <button onclick="h4CasaComprar()">Comprar casa perto de mim (1000)</button>
  ${S.casa>=0?'<button onclick="h4CasaIr()">Ir pra casa</button><button onclick="h4CasaDescansar()">🛏️ Descansar</button><button onclick="h4CasaVender()">Vender (500)</button>':''}`;}
 else if(sec==='titulos'){const t=titulosDisp();
  body='<h3>👑 Títulos</h3>'+(t.length?t.map(x=>`<p>👑 ${esc(x)} ${S.titulo===x?'(equipado)':`<button onclick="h4Titulo('${esc(x)}')">Equipar</button>`}</p>`).join('')
   :'<p>Nenhum título ainda: sobe de nível, vence ondas da Torre, upa profissão…</p>');}
 else body='<p>Escolhe um sistema acima. Tudo salvo no aparelho.</p>';
 panel(`<h2>🏰 Reino da Miragem · v7.2 (~100% offline)</h2><p>${nav}</p>${body}`);};
const btn=document.createElement('button');btn.id='btnReino';
btn.textContent='🏰 Reino';
btn.style.cssText='position:absolute;bottom:88px;right:12px;z-index:8;padding:8px 12px;border-radius:999px;background:#140b2bd9;color:#ffd76a;border:1px solid #ffd76a88;font:600 13px system-ui';
btn.onclick=()=>window.h4Reino('prof');
document.getElementById('game').appendChild(btn);
const btnG=document.createElement('button');btnG.id='btnGalopar';
btnG.textContent='🐴 Galopar';
btnG.style.cssText='position:absolute;bottom:132px;right:12px;z-index:8;padding:8px 12px;border-radius:999px;background:#140b2bd9;color:#ffd76a;border:1px solid #ffd76a88;font:600 13px system-ui';
btnG.onclick=()=>window.h4Galope();
document.getElementById('game').appendChild(btnG);
chip();
window.__h4v6={S,profs:Object.keys(PROFS),pets:Object.keys(PETS),titulos:titulosDisp,
 torre:()=>({ativa:torreAtiva,onda:torreOnda,best:S.torre.best})};
})();
