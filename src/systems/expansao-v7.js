// H4 Miragem v7.0 — expansao maxima offline (~100% do offline):
// masmorra procedural, boss rush, codex/cacadas, encantamento, especializacao,
// culinaria/buffs, mapa do tesouro, exploracao, minigames (runas/corrida),
// correio, investimento, paragon, dificuldade, auto-pocao, backup de save.
// Tudo real e salvo em P.v7 (save existente preservado, nada removido).
// Multiplayer real continua dependendo de hospedar server/ws_server.py em WSS.
(function(){
'use strict';
function st(){if(typeof P==='undefined')return null;
 if(!P.v7||typeof P.v7!=='object')P.v7={};
 const d={kills:{},hunt:null,huntDone:0,enc:{dmg:0,hp:0,mp:0},spec:null,specBonus:{dmg:0,hp:0,mp:0},
  buff:{dmg:0,until:0},visited:{},exploreClaimed:false,tesouro:null,tesouros:0,
  correio:null,correioDia:'',invest:0,investDia:'',paragon:{pts:0,dmg:0,hp:0,mp:0},
  diff:1,autoPot:false,fonteGrande:false,masmorraBest:0,bossRushBest:0,runasDia:'',corridaBest:0,conq:{}};
 for(const k in d)if(P.v7[k]===undefined)P.v7[k]=d[k];
 if(!P.mats)P.mats={ferro:0,madeira:0,cristal:0};
 return P.v7;}
const S=st();if(!S)return;
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
function done(msg){if(msg)log(msg);if(window.hud)hud();if(window.save)save();}
const hoje=()=>new Date().toDateString();
const KINDS={slime:'🟢 Slime',skeleton:'💀 Esqueleto',orc:'👹 Orc',spider:'🕷️ Aranha',wolf:'🐺 Lobo',scorpion:'🦂 Escorpião',ghost:'👻 Fantasma',dragon:'🐲 Dragão'};
/* buff expirado enquanto estava offline: remove o dano aplicado */
if(S.buff.dmg&&Date.now()>S.buff.until){P.dmg-=S.buff.dmg;S.buff={dmg:0,until:0};}
/* ---------- codex + cacadas + dificuldade (hooks reais) ---------- */
if(typeof hurt==='function'&&!window.__h4v7hurt){window.__h4v7hurt=true;const _hurt=hurt;
 hurt=function(e,d){const was=e&&e.hp>0;_hurt(e,d);
  if(was&&e.hp<=0){S.kills[e.kind]=(S.kills[e.kind]||0)+1;
   if(S.hunt&&S.hunt.kind===e.kind&&S.hunt.prog<S.hunt.goal){S.hunt.prog++;
    if(S.hunt.prog>=S.hunt.goal)log('🎯 Caçada completa! Resgata no 🌌 Lenda.');}
   if(S.diff>1){const b=Math.round(10*(S.diff-1));P.gold+=b;}
   if(window.save)save();}};}
if(typeof spawn==='function'&&!window.__h4v7spawn){window.__h4v7spawn=true;const _spawn=spawn;
 spawn=function(kind,x,y){_spawn(kind,x,y);const e=enemies[enemies.length-1];
  if(e&&S.diff>1){e.hp=Math.round(e.hp*(1+.5*(S.diff-1)));e.maxhp=e.hp;}};}
window.h4Hunt=function(kind){if(!KINDS[kind])return;
 if(S.hunt&&S.hunt.prog<S.hunt.goal){log('🎯 Já tem caçada ativa: '+KINDS[S.hunt.kind]+' '+S.hunt.prog+'/'+S.hunt.goal);return;}
 const goal=kind==='dragon'?1:8;S.hunt={kind,goal,prog:0};
 done('🎯 Caçada aceita: derrotar '+goal+'x '+KINDS[kind]);window.h4Lenda('codex');};
window.h4HuntClaim=function(){if(!S.hunt||S.hunt.prog<S.hunt.goal){log('🎯 Caçada ainda incompleta.');return;}
 const g=S.hunt.kind==='dragon'?1500:250,xp=S.hunt.kind==='dragon'?600:150;
 P.gold+=g;P.xp+=xp;S.huntDone++;S.hunt=null;if(window.levelCheck)levelCheck();
 done('🎯 Caçada entregue! +'+g+' ouro +'+xp+' XP');window.h4Lenda('codex');};
window.h4Diff=function(n){S.diff=Math.max(1,Math.min(3,n|0));
 done('⚔️ Dificuldade: '+['','Normal','Pesadelo (+50% HP inimigo, +ouro)','Inferno (+100% HP, ++ouro)'][S.diff]+' (vale pros próximos spawns)');window.h4Lenda('config');};
/* ---------- masmorra procedural + boss rush ---------- */
function spawnElite7(kind,tx,ty,mult){spawn(kind,tx,ty);const e=enemies[enemies.length-1];
 e.hp=Math.round(e.hp*mult);e.maxhp=e.hp;e.elite=true;
 if(typeof makeEnemyMesh==='function'){e.mesh=makeEnemyMesh(e);
  if(typeof atlasTex!=='undefined'&&atlasTex&&typeof applySprite==='function')applySprite(e.mesh,EN_SPR[kind],3);}
 return e;}
let masm={ativa:false,andar:0,refs:[],timer:null};
function andar(n){masm.andar=n;masm.refs=[];
 const kinds=['skeleton','ghost','spider','orc','wolf','scorpion'];
 const qtd=Math.min(4+n,12);
 for(let i=0;i<qtd;i++){const a=(i/qtd)*Math.PI*2;
  masm.refs.push(spawnElite7(kinds[(n*2+i)%kinds.length],P.x/T+Math.cos(a)*8,P.y/T+Math.sin(a)*8,1+n*.4));}
 log('🕳️ Masmorra — Andar '+n+': '+qtd+' criaturas!');if(window.beep)beep(330,.25,'sawtooth',.05);}
window.h4Masmorra=function(){if(masm.ativa){window.h4Lenda('masmorra');return;}
 if(typeof inside!=='undefined'&&inside&&window.exitHouse)exitHouse();
 P.x=70*T;P.y=158*T;closePanel();masm.ativa=true;andar(1);
 done('🕳️ Masmorra da Miragem: desce o máximo que der! Recorde: andar '+S.masmorraBest);
 clearInterval(masm.timer);
 masm.timer=setInterval(()=>{if(!masm.ativa){clearInterval(masm.timer);return;}
  if(masm.refs.length&&masm.refs.every(e=>e.hp<=0)){masm.refs=[];
   const ouro=80*masm.andar,xp=55*masm.andar;P.gold+=ouro;P.xp+=xp;
   if(masm.andar>S.masmorraBest)S.masmorraBest=masm.andar;
   if(window.levelCheck)levelCheck();
   done('🏆 Andar '+masm.andar+' limpo! +'+ouro+' ouro +'+xp+' XP — próximo andar em 3s (sai pelo 🌌 Lenda)');
   setTimeout(()=>{if(masm.ativa)andar(masm.andar+1);},3000);}},700);};
window.h4MasmorraSair=function(){masm.ativa=false;clearInterval(masm.timer);masm.refs=[];
 P.x=130.5*T;P.y=95.5*T;closePanel();done('🕳️ Saiu da masmorra. Recorde: andar '+S.masmorraBest);};
let rush={ativa:false,idx:0,ref:null,timer:null};
const RUSH=['orc','ghost','scorpion','wolf','dragon'];
function rushSpawn(){const kind=RUSH[rush.idx];
 rush.ref=spawnElite7(kind,P.x/T+6,P.y/T,kind==='dragon'?1.2:2.2+rush.idx*.5);
 log('👑 Boss Rush '+(rush.idx+1)+'/5: '+KINDS[kind]+'!');if(window.beep)beep(262,.3,'sawtooth',.06);}
window.h4BossRush=function(){if(rush.ativa){window.h4Lenda('masmorra');return;}
 if(P.lv<5){log('👑 Boss Rush pede nível 5+.');return;}
 if(typeof inside!=='undefined'&&inside&&window.exitHouse)exitHouse();
 P.x=215*T;P.y=70*T;closePanel();rush.ativa=true;rush.idx=0;rushSpawn();
 done('👑 BOSS RUSH: 5 chefes seguidos, sem pausa!');
 clearInterval(rush.timer);
 rush.timer=setInterval(()=>{if(!rush.ativa){clearInterval(rush.timer);return;}
  if(rush.ref&&rush.ref.hp<=0){const ouro=200*(rush.idx+1);P.gold+=ouro;P.xp+=120*(rush.idx+1);
   if(rush.idx+1>S.bossRushBest)S.bossRushBest=rush.idx+1;
   if(window.levelCheck)levelCheck();
   done('👑 Chefe '+(rush.idx+1)+' derrotado! +'+ouro+' ouro');rush.idx++;
   if(rush.idx>=5){rush.ativa=false;clearInterval(rush.timer);P.gold+=2000;P.pot+=5;
    done('🏆 BOSS RUSH CONQUISTADO! +2000 ouro +5 poções');return;}
   setTimeout(()=>{if(rush.ativa)rushSpawn();},2500);}},700);};
window.h4BossRushSair=function(){rush.ativa=false;clearInterval(rush.timer);rush.ref=null;
 P.x=130.5*T;P.y=95.5*T;closePanel();done('👑 Saiu do Boss Rush. Recorde: '+S.bossRushBest+'/5');};
/* ---------- encantamento + especializacao + paragon ---------- */
const ENC={dmg:{n:'⚔️ Encantar dano +2',cristal:2,ouro:150,aplica:()=>{P.dmg+=2;}},
 hp:{n:'❤️ Encantar vida +25 HP máx',cristal:2,ouro:150,aplica:()=>{P.maxhp+=25;P.hp+=25;}},
 mp:{n:'🔮 Encantar mana +20 MP máx',cristal:2,ouro:150,aplica:()=>{P.maxmp+=20;P.mp+=20;}}};
window.h4Enc=function(id){const e=ENC[id];if(!e)return;
 if(S.enc[id]>=10){log('✨ Encantamento no máximo (10).');return;}
 if(P.mats.cristal<e.cristal||P.gold<e.ouro){log('✨ Precisa '+e.cristal+' cristais + '+e.ouro+' ouro.');return;}
 P.mats.cristal-=e.cristal;P.gold-=e.ouro;S.enc[id]++;e.aplica();
 if(window.beep)beep(1046,.25,'sine');
 done('✨ '+e.n+' aplicado (Nv '+S.enc[id]+'/10)');window.h4Lenda('poder');};
const SPECS={brutal:{n:'🪓 Brutal',desc:'+12 dano',dmg:12,hp:0,mp:0},
 guardiao:{n:'🛡️ Guardião',desc:'+120 HP máx',dmg:0,hp:120,mp:0},
 arcano:{n:'🔮 Arcano',desc:'+80 MP máx, +4 dano',dmg:4,hp:0,mp:80}};
window.h4Spec=function(id){const s=SPECS[id];if(!s)return;
 if(S.spec===id){log(s.n+' já é tua especialização.');return;}
 if(S.spec&&P.gold<500){log('Trocar especialização custa 500 ouro.');return;}
 if(S.spec)P.gold-=500;
 P.dmg-=S.specBonus.dmg;P.maxhp-=S.specBonus.hp;P.maxmp-=S.specBonus.mp;
 S.spec=id;S.specBonus={dmg:s.dmg,hp:s.hp,mp:s.mp};
 P.dmg+=s.dmg;P.maxhp+=s.hp;P.maxmp+=s.mp;P.hp=Math.min(P.maxhp,P.hp+s.hp);
 done(s.n+' — especialização ativa ('+s.desc+')');window.h4Lenda('poder');};
window.h4ParagonBuy=function(){if(P.gold<500){log('⭐ Ponto Paragon custa 500 ouro.');return;}
 P.gold-=500;S.paragon.pts++;done('⭐ +1 ponto Paragon (total livre: '+S.paragon.pts+')');window.h4Lenda('poder');};
window.h4Paragon=function(id){if(S.paragon.pts<1){log('⭐ Sem pontos Paragon. Compra por 500 ouro.');return;}
 if(!['dmg','hp','mp'].includes(id))return;S.paragon.pts--;S.paragon[id]++;
 if(id==='dmg')P.dmg+=1;if(id==='hp'){P.maxhp+=10;P.hp+=10;}if(id==='mp'){P.maxmp+=8;P.mp+=8;}
 done('⭐ Paragon '+id.toUpperCase()+' Nv '+S.paragon[id]);window.h4Lenda('poder');};
/* ---------- culinaria / alquimia (buffs reais com tempo) ---------- */
const RECEITAS={ensopado:{n:'🍲 Ensopado do Herói',mat:{madeira:2},desc:'+6 dano por 5 min',buff:6,min:5},
 elixir:{n:'🧪 Elixir Arcano',mat:{cristal:1},desc:'MP cheio + 2 poções',buff:0,min:0},
 banquete:{n:'🍖 Banquete Real',mat:{ferro:1,madeira:2,cristal:1},desc:'HP/MP cheios +10 dano por 8 min',buff:10,min:8}};
window.h4Receita=function(id){const r=RECEITAS[id];if(!r)return;
 for(const k in r.mat)if((P.mats[k]||0)<r.mat[k]){log(r.n+' precisa: '+Object.entries(r.mat).map(([k,v])=>v+' '+k).join(', '));return;}
 for(const k in r.mat)P.mats[k]-=r.mat[k];
 if(id==='elixir'){P.mp=P.maxmp;P.pot+=2;}
 if(id==='banquete'){P.hp=P.maxhp;P.mp=P.maxmp;}
 if(r.buff){if(S.buff.dmg)P.dmg-=S.buff.dmg;
  S.buff={dmg:r.buff,until:Date.now()+r.min*60000};P.dmg+=r.buff;}
 if(window.beep)beep(784,.2,'triangle');
 done(r.n+' consumido: '+r.desc);window.h4Lenda('poder');};
setInterval(()=>{if(S.buff.dmg&&Date.now()>S.buff.until){P.dmg-=S.buff.dmg;S.buff={dmg:0,until:0};
 log('🍲 Buff de comida acabou.');if(window.hud)hud();if(window.save)save();}
 if(S.autoPot&&typeof started!=='undefined'&&started&&P.hp>0&&P.hp<P.maxhp*.3&&P.pot>0){
  if(typeof potion==='function')potion();else{P.pot--;P.hp=Math.min(P.maxhp,P.hp+70);}}},2000);
/* ---------- exploracao + tesouro + correio ---------- */
function pertoLandmark(l,raio){return Math.hypot((l.x+.5)*T-P.x,(l.y+.5)*T-P.y)<raio*T;}
setInterval(()=>{if(typeof started!=='undefined'&&!started)return;
 landmarks.forEach(l=>{if(!S.visited[l.n]&&pertoLandmark(l,9)){S.visited[l.n]=1;
  P.gold+=60;P.xp+=40;if(window.levelCheck)levelCheck();
  log('🧭 Região descoberta: '+l.n+' (+60 ouro +40 XP)');if(window.save)save();}});
 if(corrida.ativa){const l=landmarks[corrida.idx];
  if(l&&pertoLandmark(l,7)){corrida.idx++;
   if(corrida.idx>=corrida.rota.length){const seg=Math.round((Date.now()-corrida.inicio)/1000);
    corrida.ativa=false;const premio=Math.max(150,900-seg*3);P.gold+=premio;
    if(!S.corridaBest||seg<S.corridaBest)S.corridaBest=seg;
    done('🏁 Corrida completa em '+seg+'s! +'+premio+' ouro (recorde: '+S.corridaBest+'s)');}
   else log('🏁 Checkpoint! Próximo: '+landmarks[corrida.rota[corrida.idx]].n);}}
},1200);
window.h4ExploreClaim=function(){const n=Object.keys(S.visited).length;
 if(n<landmarks.length){log('🧭 Descobre todas as '+landmarks.length+' regiões ('+n+'/'+landmarks.length+').');return;}
 if(S.exploreClaimed){log('🧭 Bônus de exploração já resgatado.');return;}
 S.exploreClaimed=true;P.gold+=1500;P.xp+=500;if(window.levelCheck)levelCheck();
 done('🧭 EXPLORADOR TOTAL! +1500 ouro +500 XP');window.h4Lenda('mundo');};
window.h4TesouroNovo=function(){if(S.tesouro){log('🗺️ Já tem mapa ativo: perto de '+S.tesouro.n);return;}
 if(P.gold<100){log('🗺️ Mapa do tesouro custa 100 ouro.');return;}
 P.gold-=100;const l=landmarks[1+Math.floor(Math.random()*(landmarks.length-1))];
 S.tesouro={x:l.x+Math.floor(Math.random()*9)-4,y:l.y+Math.floor(Math.random()*9)-4,n:l.n};
 done('🗺️ Mapa comprado! Tesouro enterrado perto de '+l.n+' — vai até lá e cava.');window.h4Lenda('mundo');};
window.h4Cavar=function(){if(!S.tesouro){log('🗺️ Sem mapa do tesouro.');return;}
 const d=Math.hypot((S.tesouro.x+.5)*T-P.x,(S.tesouro.y+.5)*T-P.y)/T;
 if(d>3){log('🗺️ Longe do X ('+Math.round(d)+' casas). Dica: perto de '+S.tesouro.n);return;}
 const g=400+Math.floor(Math.random()*500);P.gold+=g;P.pot+=2;P.mats.cristal+=2;
 S.tesouro=null;S.tesouros++;
 done('💰 TESOURO! +'+g+' ouro +2 poções +2 cristais (total: '+S.tesouros+')');window.h4Lenda('mundo');};
window.h4Correio=function(){if(S.correio){const l=landmarks[S.correio.dest];
  if(pertoLandmark(l,8)){P.gold+=S.correio.premio;const p=S.correio.premio;S.correio=null;S.correioDia=hoje();
   done('📬 Encomenda entregue em '+l.n+'! +'+p+' ouro');}
  else log('📬 Entrega a encomenda em '+l.n);window.h4Lenda('mundo');return;}
 if(S.correioDia===hoje()){log('📬 Correio de hoje já feito. Volta amanhã.');return;}
 const dest=1+Math.floor(Math.random()*(landmarks.length-1));
 S.correio={dest,premio:200+dest*30};
 done('📬 Encomenda aceita: entregar em '+landmarks[dest].n+' (prêmio '+S.correio.premio+' ouro)');window.h4Lenda('mundo');};
/* ---------- investimento ---------- */
window.h4Invest=function(v){v=v|0;
 if(v>0){const d=Math.min(v,P.gold);if(d<=0){log('💹 Sem ouro pra investir.');return;}
  P.gold-=d;S.invest+=d;done('💹 Investiu '+d+' ouro (total '+S.invest+')');}
 else{const d=Math.min(-v,S.invest);if(d<=0){log('💹 Nada investido.');return;}
  S.invest-=d;P.gold+=d;done('💹 Resgatou '+d+' ouro');}
 window.h4Lenda('mundo');};
window.h4InvestJuros=function(){if(S.invest<100){log('💹 Juros pedem 100+ investidos.');return;}
 if(S.investDia===hoje()){log('💹 Juros de hoje já coletados.');return;}
 S.investDia=hoje();const j=Math.min(500,Math.round(S.invest*.05));P.gold+=j;
 done('💹 Juros do dia: +'+j+' ouro (5% do investido)');window.h4Lenda('mundo');};
/* ---------- minigames: runas + corrida ---------- */
let runas={seq:[],prog:0};
window.h4RunasNovo=function(){if(S.runasDia===hoje()){log('🔮 Runas de hoje já vencidas.');return;}
 runas.seq=Array.from({length:5},()=>Math.floor(Math.random()*4));runas.prog=0;
 log('🔮 Memoriza: '+runas.seq.map(i=>'🔴🟢🔵🟡'.slice(i*2,i*2+2)).join(' '));
 window.h4Lenda('jogos');};
window.h4Runa=function(i){if(!runas.seq.length){log('🔮 Começa um jogo de runas primeiro.');return;}
 if(i===runas.seq[runas.prog]){runas.prog++;if(window.beep)beep(520+runas.prog*90,.12,'sine');
  if(runas.prog>=runas.seq.length){runas.seq=[];S.runasDia=hoje();P.gold+=350;P.mats.cristal+=1;
   done('🔮 Runas perfeitas! +350 ouro +1 cristal');}}
 else{runas.seq=[];runas.prog=0;log('🔮 Errou a sequência! Tenta de novo.');}
 window.h4Lenda('jogos');};
let corrida={ativa:false,rota:[],idx:0,inicio:0};
window.h4Corrida=function(){if(corrida.ativa){log('🏁 Corrida em andamento: próximo '+landmarks[corrida.rota[corrida.idx]].n);return;}
 corrida.rota=[2,9,7,8,0].filter(i=>landmarks[i]);corrida.idx=0;corrida.inicio=Date.now();corrida.ativa=true;
 closePanel();done('🏁 CORRIDA! Passa pelos checkpoints: '+corrida.rota.map(i=>landmarks[i].n).join(' → '));};
/* ---------- conquistas v7 ---------- */
const CONQ=[['cacador','🎯 Caçador (1 caçada entregue)',()=>S.huntDone>=1,300],
 ['masmorra5','🕳️ Profundezas (andar 5)',()=>S.masmorraBest>=5,600],
 ['rush3','👑 Matador de Chefes (rush 3/5)',()=>S.bossRushBest>=3,600],
 ['tesouro1','💰 Caça-Tesouros (1 tesouro)',()=>S.tesouros>=1,300],
 ['enc5','✨ Encantador (5 encantamentos)',()=>(S.enc.dmg+S.enc.hp+S.enc.mp)>=5,500],
 ['explorador','🧭 Explorador (5 regiões)',()=>Object.keys(S.visited).length>=5,400],
 ['paragon5','⭐ Paragon (5 pontos gastos)',()=>(S.paragon.dmg+S.paragon.hp+S.paragon.mp)>=5,500]];
window.h4Conq=function(id){const c=CONQ.find(x=>x[0]===id);if(!c)return;
 if(S.conq[id]){log('🏆 Já resgatada.');return;}
 if(!c[2]()){log('🏆 Ainda não: '+c[1]);return;}
 S.conq[id]=1;P.gold+=c[3];done('🏆 Conquista: '+c[1]+' +'+c[3]+' ouro');window.h4Lenda('codex');};
/* ---------- config + backup de save ---------- */
window.h4AutoPot=function(){S.autoPot=!S.autoPot;done('🧪 Auto-poção '+(S.autoPot?'LIGADA (usa abaixo de 30% HP)':'desligada'));window.h4Lenda('config');};
window.h4Fonte=function(){S.fonteGrande=!S.fonteGrande;
 if(document.body)document.body.style.fontSize=S.fonteGrande?'18px':'';
 done('🔤 Fonte '+(S.fonteGrande?'grande':'normal'));window.h4Lenda('config');};
if(S.fonteGrande&&document.body)document.body.style.fontSize='18px';
window.h4SaveExport=function(){try{if(window.save)save();
  const raw=localStorage.getItem('h4miragem2')||JSON.stringify(P);
  const code=btoa(unescape(encodeURIComponent(raw)));
  panel('<h2>💾 Backup do save</h2><p>Copia esse código e guarda. Pra restaurar, cola no campo de importar.</p><textarea id="h4savecode" rows="6" style="width:100%">'+esc(code)+'</textarea><button onclick="h4Lenda(\'config\')">Voltar</button>');
 }catch(e){log('💾 Falhou exportar: '+e.message);}};
window.h4SaveImport=function(){try{const el=document.getElementById('h4savein');
  const raw=decodeURIComponent(escape(atob((el.value||'').trim())));
  const s=JSON.parse(raw);if(!s||!s.lv)throw new Error('código inválido');
  localStorage.setItem('h4miragem2',raw);
  panel('<h2>💾 Save restaurado!</h2><p>Fecha e abre o jogo pra carregar o personagem restaurado.</p>');
 }catch(e){log('💾 Importar falhou: '+e.message);}};
/* ---------- hub Lenda ---------- */
window.h4Lenda=function(sec){
 const nav=[['masmorra','🕳️ Masmorra/Rush'],['codex','📖 Codex/Caçadas'],['poder','✨ Poder'],
  ['mundo','🧭 Mundo'],['jogos','🎲 Minigames'],['config','⚙️ Config/Save']]
  .map(([k,n])=>`<button onclick="h4Lenda('${k}')">${n}</button>`).join(' ');
 let body='';
 if(sec==='masmorra'){body=`<h3>🕳️ Masmorra Procedural</h3><p>Andares infinitos de criaturas elite no Pântano. Recorde: andar ${S.masmorraBest}. ${masm.ativa?'Andar atual: '+masm.andar:''}</p>
  <button onclick="h4Masmorra()">▶ ${masm.ativa?'Continuar':'Entrar na Masmorra'}</button>
  ${masm.ativa?'<button onclick="h4MasmorraSair()">🚪 Sair</button>':''}
  <h3>👑 Boss Rush (Nv 5+)</h3><p>5 chefes seguidos no Deserto. Recorde: ${S.bossRushBest}/5. ${rush.ativa?'Chefe atual: '+(rush.idx+1)+'/5':''}</p>
  <button onclick="h4BossRush()">▶ ${rush.ativa?'Continuar':'Entrar no Boss Rush'}</button>
  ${rush.ativa?'<button onclick="h4BossRushSair()">🚪 Desistir</button>':''}`;}
 else if(sec==='codex'){body='<h3>📖 Codex de Criaturas</h3>'+Object.entries(KINDS).map(([k,n])=>
   `<p>${n} — derrotados: <b>${S.kills[k]||0}</b> <button onclick="h4Hunt('${k}')">🎯 Caçar ${k==='dragon'?'1':'8'}</button></p>`).join('')
  +`<p>Caçada ativa: ${S.hunt?KINDS[S.hunt.kind]+' '+S.hunt.prog+'/'+S.hunt.goal:'nenhuma'} · entregues: ${S.huntDone}
     <button onclick="h4HuntClaim()">Resgatar caçada</button></p><h3>🏆 Conquistas</h3>`
  +CONQ.map(c=>`<p>${c[1]} · +${c[3]} ouro ${S.conq[c[0]]?'✅':c[2]()?`<button onclick="h4Conq('${c[0]}')">Resgatar</button>`:'🔒'}</p>`).join('');}
 else if(sec==='poder'){body='<h3>✨ Encantamentos (2 cristais + 150 ouro, máx 10)</h3>'
  +Object.entries(ENC).map(([id,e])=>`<p>${e.n} · Nv ${S.enc[id]}/10 <button onclick="h4Enc('${id}')">Encantar</button></p>`).join('')
  +'<h3>🎖️ Especialização</h3>'+Object.entries(SPECS).map(([id,s])=>
   `<p>${s.n} — ${s.desc} ${S.spec===id?'(ativa)':`<button onclick="h4Spec('${id}')">Escolher${S.spec?' (500)':''}</button>`}</p>`).join('')
  +`<h3>⭐ Paragon</h3><p>Pontos livres: ${S.paragon.pts} · Dano Nv ${S.paragon.dmg} · Vida Nv ${S.paragon.hp} · Mana Nv ${S.paragon.mp}</p>
   <button onclick="h4ParagonBuy()">Comprar ponto (500 ouro)</button>
   <button onclick="h4Paragon('dmg')">+1 dano</button><button onclick="h4Paragon('hp')">+10 HP</button><button onclick="h4Paragon('mp')">+8 MP</button>
   <h3>🍲 Culinária & Alquimia</h3>`
  +Object.entries(RECEITAS).map(([id,r])=>`<p>${r.n} — ${r.desc} · custo ${Object.entries(r.mat).map(([k,v])=>v+' '+k).join(', ')} <button onclick="h4Receita('${id}')">Preparar</button></p>`).join('')
  +(S.buff.dmg?`<p>🍲 Buff ativo: +${S.buff.dmg} dano até ${new Date(S.buff.until).toLocaleTimeString()}</p>`:'');}
 else if(sec==='mundo'){const n=Object.keys(S.visited).length;
  body=`<h3>🧭 Exploração</h3><p>Regiões descobertas: ${n}/${landmarks.length} (+60 ouro cada, bônus total 1500)</p>
   <p>${landmarks.map(l=>(S.visited[l.n]?'✅':'⬜')+' '+esc(l.n)).join('<br>')}</p>
   <button onclick="h4ExploreClaim()">Resgatar bônus explorador total</button>
   <h3>🗺️ Mapa do Tesouro</h3><p>${S.tesouro?'X perto de '+esc(S.tesouro.n)+' — vai até lá e cava.':'Sem mapa. Custa 100 ouro, tesouro 400-900.'} Achados: ${S.tesouros}</p>
   <button onclick="h4TesouroNovo()">Comprar mapa (100)</button><button onclick="h4Cavar()">⛏️ Cavar aqui</button>
   <h3>📬 Correio da Miragem</h3><p>${S.correio?'Entregar em '+esc(landmarks[S.correio.dest].n)+' · prêmio '+S.correio.premio:'Encomenda diária de entrega entre regiões.'}</p>
   <button onclick="h4Correio()">${S.correio?'Entregar encomenda':'Aceitar encomenda do dia'}</button>
   <h3>💹 Investimento</h3><p>Investido: ${S.invest} ouro · juros 5%/dia (máx 500)</p>
   <button onclick="h4Invest(100)">Investir 100</button><button onclick="h4Invest(500)">Investir 500</button>
   <button onclick="h4Invest(-100)">Resgatar 100</button><button onclick="h4InvestJuros()">Coletar juros do dia</button>`;}
 else if(sec==='jogos'){body=`<h3>🔮 Memória das Runas</h3><p>Memoriza a sequência de 5 cores e repete. Prêmio diário: 350 ouro + 1 cristal. ${S.runasDia===hoje()?'✅ Hoje já vencido.':''}</p>
   <button onclick="h4RunasNovo()">▶ Novo jogo</button>
   <p><button onclick="h4Runa(0)">🔴</button><button onclick="h4Runa(1)">🟢</button><button onclick="h4Runa(2)">🔵</button><button onclick="h4Runa(3)">🟡</button>
   Progresso: ${runas.prog}/${runas.seq.length||5}</p>
   <h3>🏁 Corrida das Regiões</h3><p>Checkpoints: Floresta → Vila da Montanha → Vulcão → Vila do Leste → Cidade. Prêmio por tempo. Recorde: ${S.corridaBest?S.corridaBest+'s':'—'}</p>
   <button onclick="h4Corrida()">▶ Começar corrida</button>`;}
 else if(sec==='config'){body=`<h3>⚙️ Configurações</h3>
   <p>⚔️ Dificuldade atual: ${['','Normal','Pesadelo','Inferno'][S.diff]}
   <button onclick="h4Diff(1)">Normal</button><button onclick="h4Diff(2)">Pesadelo</button><button onclick="h4Diff(3)">Inferno</button></p>
   <p><button onclick="h4AutoPot()">🧪 Auto-poção: ${S.autoPot?'LIGADA':'desligada'}</button>
   <button onclick="h4Fonte()">🔤 Fonte: ${S.fonteGrande?'grande':'normal'}</button></p>
   <h3>💾 Backup do Save</h3>
   <button onclick="h4SaveExport()">Exportar código do save</button>
   <p><textarea id="h4savein" rows="4" style="width:100%" placeholder="Cola aqui o código do backup"></textarea>
   <button onclick="h4SaveImport()">Importar save</button></p>
   <p><small>🌐 Multiplayer real: servidor WebSocket pronto no repo (server/ws_server.py), mas precisa hospedar em WSS público pra conectar jogadores de verdade. Offline segue completo.</small></p>`;}
 else body='<p>Escolhe um sistema acima. Tudo salvo no aparelho.</p>';
 panel(`<h2>🌌 Lenda da Miragem · v7.0 (máximo offline)</h2><p>${nav}</p>${body}`);};
const btn=document.createElement('button');
btn.textContent='🌌 Lenda';
btn.style.cssText='position:absolute;bottom:88px;left:12px;z-index:8;padding:8px 12px;border-radius:999px;background:#140b2bd9;color:#ffd76a;border:1px solid #ffd76a88;font:600 13px system-ui';
btn.onclick=()=>window.h4Lenda('masmorra');
document.getElementById('game').appendChild(btn);
window.__h4v7={S,masmorra:()=>({ativa:masm.ativa,andar:masm.andar,best:S.masmorraBest}),
 rush:()=>({ativa:rush.ativa,idx:rush.idx,best:S.bossRushBest}),runas:()=>runas,corrida:()=>corrida};
})();
