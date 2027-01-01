// H4 Miragem v7.2 — HUD organizado em zonas, sem sobreposicao (iPhone landscape).
// Esquerda: barras + menus + missao. Centro topo: area + evento + FPS.
// Direita: minimapa + ouro + alvo + status. Centro baixo: atalhos + skills.
// Cantos baixo: D-pad e acoes. Painel sempre centralizado com fundo escuro.
(function(){
'use strict';
const game=document.getElementById('game');
const css=document.createElement('style');
css.textContent=
'#eventBar{top:39px!important;max-width:32%!important;font-size:11.5px!important;padding:4px 12px!important;z-index:6!important}'+
'#fpsHud{top:70px!important;bottom:auto!important;right:auto!important;left:50%!important;transform:translateX(-50%);font-size:10.5px!important;opacity:.85;z-index:6!important}'+
'#chipStatus{top:144px!important;right:12px!important;max-width:152px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:11px!important}'+
'#targetFrame .bar{width:100%!important}'+
'@media(max-width:760px){#eventBar{max-width:32%!important;font-size:10.5px!important}#chipStatus{top:138px!important;max-width:138px}#targetFrame{top:74px;width:138px}}';
document.head.appendChild(css);
// vinheta pra dar profundidade (nao bloqueia toque)
const vg=document.createElement('div');vg.id='vignette';game.appendChild(vg);
// atalhos Forja/Reino/Galopar/Lenda numa fileira so, acima das skills
const qm=document.createElement('div');qm.id='quickMenu';game.appendChild(qm);
['btnForja','btnReino','btnGalopar','btnLenda'].forEach(id=>{
 const b=document.getElementById(id);if(b){b.style.cssText='';qm.appendChild(b);}});
// HUD so aparece depois da tela inicial (antes ficava por cima do titulo)
function syncPlaying(){
 const t=document.getElementById('title');
 const playing=!t||t.style.display==='none';
 document.body.classList.toggle('playing',playing);
}
syncPlaying();setInterval(syncPlaying,300);
// painel abre sempre do topo
if(typeof panel==='function'){
 const _panel=panel;
 panel=function(html){_panel(html);const p=document.getElementById('panel');if(p)p.scrollTop=0;};
}
window.__h4hud={quickMenu:()=>qm.children.length};
})();
