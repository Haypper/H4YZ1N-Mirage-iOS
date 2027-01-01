const fs=require('fs'),vm=require('vm');
function ctx2d(){return new Proxy({measureText:()=>({width:60}),
 createRadialGradient:()=>({addColorStop(){}}),canvas:null},
 {get:(o,k)=>k in o?o[k]:(()=>{}),set:(o,k,v)=>{o[k]=v;return true}});}
function el(id){return{id:id||'',children:[],style:{},dataset:{},firstChild:null,
 classList:{toggle(){},add(){},contains:()=>false},
 appendChild(c){this.children.push(c);return c},insertBefore(c){this.children.unshift(c);return c},
 addEventListener(){},querySelector:()=>el('q'),querySelectorAll:()=>[],
 getContext:()=>ctx2d(),getBoundingClientRect:()=>({left:0,top:0,width:124,height:124}),
 textContent:'',innerHTML:'',title:''};}
const els={};['game','title','vignette','dpad','name','quest'].forEach(id=>els[id]=el(id));
const tiles=[];for(let y=0;y<190;y++){tiles[y]=[];for(let x=0;x<260;x++)tiles[y][x]=(x+y)%20;}
const ctx={console,setInterval:()=>0,performance:{now:()=>1000},
 Image:class{constructor(){this.width=1120;this.height=480;}},
 document:{head:el('head'),body:el('body'),createElement:t=>el(t),
  getElementById:id=>els[id]||null,querySelector:()=>el('tp'),querySelectorAll:()=>[]},
 ATLAS_URI:'data:image/png;base64,x',
 SPR_ORDER:'heroi ancia ferreiro curandeira guarda slime esqueleto orc aranha lobo escorpiao fantasma dragao item_espada item_escudo item_pocao item_ouro item_armadura item_cajado item_bau item_chave'.split(' '),
 T:32,MW:260,MH:190,tiles,inside:null,camYaw:1,moving:true,faceX:1,faceY:0,time:10,logs:['oi'],
 keys:{},furniture:[{x:3,y:2,w:2.7,h:1.8},{x:.3,y:3,w:1.7,h:3},{x:.3,y:.05,w:2.1,h:1.15},{x:7,y:2,w:.8,h:2.9},{x:6,y:.85,w:1.5,h:1.1}],
 houses:[{x:120,y:80,w:9,h:7,c:'#b8542e',doorX:124,doorY:86,id:0}],
 npcs:[{x:126,y:91,n:'Anciã Luma',role:'quest'},{x:135,y:91,n:'Ferreiro Bram',role:'shop'}],
 enemies:[{kind:'dragon',x:140*32,y:90*32,hp:500,maxhp:900,hit:.1},{kind:'slime',x:128*32,y:97*32,hp:20,maxhp:42,hit:0}],
 drops:[{kind:'item_ouro',x:131*32,y:96*32}],shots:[{x:132*32,y:95*32}],
 P:{x:130.5*32,y:95.5*32,hp:100,maxhp:120,mp:50,maxmp:60,lv:12,gold:999,pot:7,dir:1,atk:.1,mmo:{name:'H4YZ1N',killsTotal:42}},
 itemIcon:(n,p)=>'<span>'+n+'</span>',questText:()=>'Derrote slimes 3/8',
 render:()=>{},burst3:()=>{},drawMini:()=>{}};
ctx.window=ctx;vm.createContext(ctx);
vm.runInContext(fs.readFileSync(process.env.HOME+'/workspace/h4-miragem/src/ui/pixelart.js','utf8'),ctx);
const A=(c,m)=>{if(!c)throw new Error('FALHOU '+m);console.log('OK',m)};
A(!!ctx.__h4pix,'modulo pixelart carregou');
ctx.__h4pix.drawWorld();A(true,'drawWorld sem erro (cidade/fonte/casas/npcs/boss)');
A(ctx.camYaw===0,'camera top-down fixa (movimento alinhado a tela)');
ctx.inside={w:9,h:7,c:'#b8542e',id:0};
ctx.__h4pix.drawInterior();A(true,'drawInterior sem erro');
ctx.inside=null;ctx.__h4pix.syncHud();A(true,'syncHud sem erro');
ctx.render();A(true,'render substituido roda');
ctx.burst3(100,100,0xffc94d,5);ctx.render();A(true,'particulas 2D ok');
console.log('TODOS TESTES PIXELART OK');
