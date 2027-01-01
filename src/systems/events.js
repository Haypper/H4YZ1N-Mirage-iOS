// H4 Miragem v7.2 — eventos mundiais, recompensa diaria, FPS
(function(){
const EVENTS=[
 {nome:'🐉 Dragão da Miragem desperta no Vulcão!',bonus:'XP +50% na caça'},
 {nome:'🌕 Lua Cheia: fantasmas no Pântano Verde',bonus:'Loot raro aumentado'},
 {nome:'⚔️ Torneio da Cidade Central',bonus:'Duelo na arena vale ouro'},
 {nome:'❄️ Nevasca nas Terras de Neve',bonus:'Lobos mais fortes, mais XP'},
 {nome:'🏜️ Caravana no Deserto Dourado',bonus:'Preços do mercado -20%'}];
let idx=Math.floor(Date.now()/3600000)%EVENTS.length;
const bar=document.createElement('div');bar.id='eventBar';
bar.style.cssText='position:absolute;top:8px;left:50%;transform:translateX(-50%);z-index:8;padding:6px 14px;border-radius:999px;background:#140b2bd9;color:#ffd76a;border:1px solid #ffd76a88;font:600 13px system-ui;white-space:nowrap;max-width:92vw;overflow:hidden;text-overflow:ellipsis';
function show(){bar.textContent=EVENTS[idx].nome+' · '+EVENTS[idx].bonus;}
show();document.getElementById('game').appendChild(bar);
setInterval(()=>{idx=(idx+1)%EVENTS.length;show();if(window.log)log('📢 Evento: '+EVENTS[idx].nome);},600000);
// recompensa diaria
try{const hoje=new Date().toDateString(),ult=localStorage.getItem('h4daily');
 if(ult!==hoje){localStorage.setItem('h4daily',hoje);
  setTimeout(()=>{if(typeof P!=='undefined'){P.gold+=100;P.pot+=2;if(window.log)log('🎁 Recompensa diária: +100 ouro, +2 poções');}},3000);}}catch(e){}
// FPS
const fps=document.createElement('div');fps.id='fpsHud';
fps.style.cssText='position:absolute;bottom:8px;right:12px;z-index:8;color:#7df9ff;font:600 12px system-ui;text-shadow:0 1px 3px #000';
document.getElementById('game').appendChild(fps);
let frames=0,last=performance.now();
(function loop(t){frames++;if(t-last>=1000){fps.textContent=Math.round(frames*1000/(t-last))+' FPS · v7.2';frames=0;last=t;}requestAnimationFrame(loop);})(performance.now());
window.__h4events={atual:()=>EVENTS[idx]};
})();
