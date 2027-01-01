const fs=require('fs'),vm=require('vm');
function el(id){return{id,children:[],style:{},classList:{_s:new Set(),toggle(c,on){on?this._s.add(c):this._s.delete(c)},contains(c){return this._s.has(c)}},
 appendChild(c){this.children.push(c);c.parent=this;return c},scrollTop:99};}
const els={};['game','title','panel','btnForja','btnReino','btnGalopar','btnLenda'].forEach(id=>els[id]=el(id));
els.title.style.display='';
const ctx={console,setInterval:()=>0,document:{head:el('head'),body:el('body'),
 createElement:()=>el(''),getElementById:id=>els[id]||null},
 panel:h=>{els.panel.innerHTML=h;els.panel.style.display='block';}};
ctx.window=ctx;vm.createContext(ctx);
vm.runInContext(fs.readFileSync(process.env.HOME+'/workspace/h4-miragem/src/ui/hud-fix.js','utf8'),ctx);
const A=(c,m)=>{if(!c)throw new Error('FALHOU '+m);console.log('OK',m)};
A(ctx.__h4hud.quickMenu()===4,'quickMenu com 4 atalhos');
A(!ctx.document.body.classList.contains('playing'),'HUD escondido na tela inicial');
els.title.style.display='none';
// reexecuta sync via novo load nao; testa panel wrap
ctx.panel('<h2>x</h2>');A(els.panel.scrollTop===0,'painel abre do topo');
// geometria das zonas (constantes do CSS) em 844x390 e 667x375
function rects(W,H){return{
 bars:[12,8,186,54],mmoBar:[12,64,7*36+6*5,36],quest:[12,106,W<=760?196:246,44],
 area:[W/2-Math.min(W*.34,300)/2,8,Math.min(W*.34,300),30],event:[W/2-W*.32/2,39,W*.32,23],
 info:[W-(W<=760?102:118)-(W<=760?96:118),10,W<=760?96:118,40],mini:[W-12-(W<=760?82:96),8,W<=760?82:96,W<=760?58:68],
 target:[W-12-152,84,152,54],chip:[W-12-152,144,152,24],
 dpad:[10,H-10-132,132,132],acts:[W-10-150,H-10-132,150,132],
 skills:[W/2-(4*54+3*7)/2,H-10-54,4*54+3*7,54],quick:[W/2-(W<=760?145:162),H-72-32,W<=760?290:324,32]};}
for(const[W,H]of[[844,390],[667,375],[932,430]]){
 const R=rects(W,H),ks=Object.keys(R);let bad=[];
 for(let i=0;i<ks.length;i++)for(let j=i+1;j<ks.length;j++){
  const a=R[ks[i]],b=R[ks[j]];
  if(a[0]<b[0]+b[2]&&b[0]<a[0]+a[2]&&a[1]<b[1]+b[3]&&b[1]<a[1]+a[3])bad.push(ks[i]+'x'+ks[j]);}
 A(bad.length===0,`sem sobreposicao ${W}x${H}`+(bad.length?' '+bad.join(','):''));
}
console.log('TODOS TESTES HUD OK');
