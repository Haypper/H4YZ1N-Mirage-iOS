// H4 Miragem v7.2 — forja/crafting + coleta de materiais (sistema real, salvo em P.mats)
(function(){
function mats(){if(typeof P==='undefined')return null;if(!P.mats)P.mats={ferro:0,madeira:0,cristal:0};return P.mats;}
const RECIPES=[
 {id:'lamina',nome:'⚔️ Lâmina Forjada',custo:{ferro:3,madeira:1},ouro:50,desc:'+6 dano permanente',aplica:()=>{P.dmg+=6;}},
 {id:'armadura',nome:'🛡️ Armadura Reforçada',custo:{ferro:4,madeira:2},ouro:60,desc:'+40 HP máximo',aplica:()=>{P.maxhp+=40;P.hp+=40;}},
 {id:'amuleto',nome:'🔮 Amuleto de Cristal',custo:{cristal:2,ferro:1},ouro:80,desc:'+30 MP máximo',aplica:()=>{P.maxmp+=30;P.mp+=30;}},
 {id:'elixir',nome:'🧪 Elixir da Miragem',custo:{cristal:1,madeira:2},ouro:20,desc:'+5 poções',aplica:()=>{P.pot+=5;}}];
let ultimoColeta=0;
window.h4Coletar=function(){
 const m=mats();if(!m)return;
 const agora=Date.now(),restam=Math.ceil((20000-(agora-ultimoColeta))/1000);
 if(agora-ultimoColeta<20000){log('⏳ Coleta recarregando: '+restam+'s');return;}
 ultimoColeta=agora;
 const tipos=['ferro','madeira','cristal'],t=tipos[Math.floor(Math.random()*tipos.length)],q=1+Math.floor(Math.random()*2);
 m[t]+=q;log('⛏️ Coletou +'+q+' '+t);if(window.beep)beep(740,.12,'triangle');save();window.h4Forja();
};
window.h4Craft=function(id){
 const m=mats();if(!m)return;const r=RECIPES.find(x=>x.id===id);if(!r)return;
 for(const k in r.custo)if((m[k]||0)<r.custo[k]){log('Falta '+k+' pra forjar.');return;}
 if(P.gold<r.ouro){log('Ouro insuficiente pra forjar.');return;}
 for(const k in r.custo)m[k]-=r.custo[k];P.gold-=r.ouro;r.aplica();
 log('⚒️ Forjou: '+r.nome+' ('+r.desc+')');if(window.beep)beep(990,.2,'triangle');hud();save();window.h4Forja();
};
window.h4Forja=function(){
 const m=mats()||{ferro:0,madeira:0,cristal:0};
 const linhas=RECIPES.map(r=>{
  const custo=Object.entries(r.custo).map(([k,v])=>v+' '+k).join(' + ')+' + '+r.ouro+' ouro';
  return `<button onclick="h4Craft('${r.id}')">${r.nome} — ${r.desc}<br><small>${custo}</small></button>`;
 }).join('');
 panel(`<h2>⚒️ Forja da Miragem · v7.2</h2><p>⛏️ Ferro: ${m.ferro} · 🪵 Madeira: ${m.madeira} · 🔮 Cristal: ${m.cristal}<br>🪙 Ouro: ${typeof P!=='undefined'?P.gold:0}</p><button onclick="h4Coletar()">⛏️ Coletar materiais (20s)</button>${linhas}`);
};
const btn=document.createElement('button');btn.id='btnForja';
btn.textContent='⚒️ Forja';
btn.style.cssText='position:absolute;bottom:44px;right:12px;z-index:8;padding:8px 12px;border-radius:999px;background:#140b2bd9;color:#ffd76a;border:1px solid #ffd76a88;font:600 13px system-ui';
btn.onclick=()=>window.h4Forja();
document.getElementById('game').appendChild(btn);
window.__h4craft={recipes:RECIPES.map(r=>r.id)};
})();
