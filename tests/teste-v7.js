// Teste logico headless da expansao v7: node tests/teste-v7.js
const fs=require('fs'),vm=require('vm'),path=require('path');
const el=()=>({style:{},appendChild(){},textContent:'',value:''});
const store={};
const ctx={console,setInterval:()=>0,clearInterval:()=>{},setTimeout:()=>0,Date,Math,JSON,
 btoa:s=>Buffer.from(s,'binary').toString('base64'),
 atob:s=>Buffer.from(s,'base64').toString('binary'),
 escape,unescape,
 document:{createElement:el,getElementById:()=>el(),body:{style:{}}},
 localStorage:{getItem:k=>store[k]||null,setItem:(k,v)=>{store[k]=v;}}};
ctx.window=ctx;ctx.globalThis=ctx;
ctx.T=32;ctx.tiles=Array.from({length:190},()=>Array(260).fill(0));
ctx.P={x:130.5*32,y:95.5*32,hp:100,maxhp:120,mp:50,maxmp:60,xp:0,lv:6,gold:9000,pot:3,dmg:20,
 mats:{ferro:5,madeira:5,cristal:5}};
ctx.landmarks=[{x:130,y:95,n:'Cidade'},{x:45,y:95,n:'Floresta'},{x:150,y:42,n:'Montanha'},
 {x:238,y:28,n:'Vulcao'},{x:222,y:122,n:'Leste'},{x:28,y:158,n:'Porto'},{x:70,y:158,n:'Pantano'},{x:205,y:145,n:'Lago'},{x:215,y:70,n:'Deserto'},{x:130,y:48,n:'Norte'}];
ctx.enemies=[];ctx.inside=null;ctx.started=true;
ctx.log=()=>{};ctx.hud=()=>{};ctx.beep=()=>{};ctx.levelCheck=()=>{};
ctx.save=()=>{store.h4miragem2=JSON.stringify(ctx.P);};
ctx.panel=h=>{ctx._panel=h};ctx.closePanel=()=>{};
ctx.hurt=(e,d)=>{e.hp-=d;};
ctx.spawn=(kind,x,y)=>ctx.enemies.push({kind,x:x*32,y:y*32,hp:100,maxhp:100});
ctx.makeEnemyMesh=()=>({});ctx.atlasTex=null;ctx.EN_SPR={};ctx.applySprite=()=>{};
ctx.potion=()=>{ctx.P.pot--;ctx.P.hp=Math.min(ctx.P.maxhp,ctx.P.hp+70);};
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(path.join(__dirname,'../src/systems/expansao-v7.js'),'utf8'),ctx);
const A=(c,m)=>{if(!c)throw new Error('FALHOU '+m);console.log('OK',m)};
const S=ctx.__h4v7.S;
// codex + cacada via hook hurt
ctx.h4Hunt('slime');
for(let i=0;i<8;i++){const e={kind:'slime',hp:10};ctx.hurt(e,99);}
A(S.kills.slime===8&&S.hunt.prog===8,'codex+cacada 8 slimes');
const g0=ctx.P.gold;ctx.h4HuntClaim();A(ctx.P.gold===g0+250&&S.huntDone===1,'resgate cacada');
// dificuldade afeta spawn
ctx.h4Diff(3);ctx.spawn('orc',10,10);
A(ctx.enemies[ctx.enemies.length-1].hp===200,'inferno dobra HP spawn');
ctx.h4Diff(1);
// encantamento + especializacao + paragon
ctx.h4Enc('dmg');A(ctx.P.dmg===22&&S.enc.dmg===1,'encantamento dano');
ctx.h4Spec('brutal');A(ctx.P.dmg===34,'especializacao brutal +12');
ctx.h4Spec('guardiao');A(ctx.P.dmg===22&&ctx.P.maxhp===240,'troca spec remove bonus antigo');
ctx.h4ParagonBuy();ctx.h4Paragon('hp');A(ctx.P.maxhp===250,'paragon vida');
// culinaria buff
ctx.h4Receita('ensopado');A(ctx.P.dmg===28&&S.buff.dmg===6,'buff ensopado +6 dano');
// masmorra + boss rush spawn
ctx.h4Masmorra();A(ctx.__h4v7.masmorra().ativa&&ctx.enemies.length>=5,'masmorra andar 1');
ctx.h4MasmorraSair();A(!ctx.__h4v7.masmorra().ativa,'saiu masmorra');
ctx.h4BossRush();A(ctx.__h4v7.rush().ativa,'boss rush ativo');
ctx.h4BossRushSair();A(!ctx.__h4v7.rush().ativa,'saiu boss rush');
// tesouro: forca posicao e cava
ctx.h4TesouroNovo();A(!!S.tesouro,'mapa tesouro comprado');
ctx.P.x=(S.tesouro.x+.5)*32;ctx.P.y=(S.tesouro.y+.5)*32;
const g1=ctx.P.gold;ctx.h4Cavar();A(ctx.P.gold>g1&&S.tesouros===1,'tesouro cavado');
// correio: aceita e entrega no destino
ctx.h4Correio();A(!!S.correio,'correio aceito');
const dest=ctx.landmarks[S.correio.dest];ctx.P.x=(dest.x+.5)*32;ctx.P.y=(dest.y+.5)*32;
ctx.h4Correio();A(!S.correio,'correio entregue');
// investimento + juros
ctx.h4Invest(500);A(S.invest===500,'investiu 500');
const g2=ctx.P.gold;ctx.h4InvestJuros();A(ctx.P.gold===g2+25,'juros 5% = 25');
// runas: sequencia forcada
S.runasDia='';ctx.h4RunasNovo();const seq=ctx.__h4v7.runas().seq.slice();
seq.forEach(i=>ctx.h4Runa(i));A(S.runasDia===new Date().toDateString(),'runas vencidas');
// corrida inicia
ctx.h4Corrida();A(ctx.__h4v7.corrida().ativa,'corrida ativa');
// conquista cacador
const g3=ctx.P.gold;ctx.h4Conq('cacador');A(ctx.P.gold===g3+300,'conquista cacador +300');
// backup export/import
ctx.save();ctx.h4SaveExport();A(ctx._panel.includes('Backup'),'export backup');
ctx.h4Lenda('config');A(ctx._panel.includes('Backup do Save')&&!ctx._panel.includes('Multiplayer'),'hub lenda config offline sem servidor');
console.log('TODOS TESTES V7 OK');
