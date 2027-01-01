/* H4 Miragem multiplayer real: cliente WebSocket (servidor autoritativo).
   Sem servidor configurado/hospedado, jogo segue offline; nada aqui simula jogadores. */
(function(){'use strict';
const H=window.__h4,P=H&&H.P; if(!P)return;
let ws=null,me=null,remotes=new Map(),meshes=new Map(),lastSend=0,retry=0;
const saved=()=>{try{return JSON.parse(localStorage.getItem('h4ws')||'{}')}catch(e){return{}}};
function status(t){const e=document.getElementById('wsStatus');if(e)e.textContent=t; if(window.log)log('🌐 '+t);}
function meshFor(r){const sc=H.scene,T=H.THREE||window.THREE;if(!sc||!T)return null;
 let m=meshes.get(r.id);if(m)return m;
 const g=new T.Group(),body=new T.Mesh(new T.CapsuleGeometry?new T.CapsuleGeometry(.28,.7,4,8):new T.CylinderGeometry(.28,.32,1.2,10),
  new T.MeshStandardMaterial({color:new T.Color(r.look||'#7b2cff')}));body.position.y=.85;g.add(body);
 const head=new T.Mesh(new T.SphereGeometry(.26,12,10),new T.MeshStandardMaterial({color:0xf2c49b}));head.position.y=1.65;g.add(head);
 sc.add(g);meshes.set(r.id,g);return g;}
function syncMeshes(){const seen=new Set();
 for(const r of remotes.values()){seen.add(r.id);const m=meshFor(r);if(m)m.position.set(r.x,0,r.y);}
 for(const [id,m] of meshes)if(!seen.has(id)){H.scene&&H.scene.remove(m);meshes.delete(id);}}
function send(o){if(ws&&ws.readyState===1)ws.send(JSON.stringify(o));}
window.h4WsPanel=function(){const c=saved();
 panel(`<h2>🌐 Multiplayer real (WebSocket)</h2><p id="wsStatus">${ws&&ws.readyState===1?'Conectado':'Desconectado — precisa hospedar server/ws_server.py em WSS público.'}</p>
 <input id="wsUrl" style="width:92%" placeholder="wss://seu-servidor/ws" value="${(c.url||'').replace(/"/g,'&quot;')}"><br>
 <input id="wsUser" maxlength="24" placeholder="Usuário" value="${(c.user||'').replace(/"/g,'&quot;')}">
 <input id="wsPass" type="password" placeholder="Senha"><br>
 <button onclick="h4WsGo('login')">Entrar</button> <button onclick="h4WsGo('register')">Criar conta</button>
 <button onclick="h4WsChat()">Chat global</button><p>Personagem, posição, combate, inventário e ouro são validados no servidor.</p>`);};
window.h4WsGo=function(action){const url=document.getElementById('wsUrl').value.trim(),
 user=document.getElementById('wsUser').value.trim(),pass=document.getElementById('wsPass').value;
 if(!/^wss?:\/\//.test(url)){status('URL precisa começar com ws:// ou wss://');return;}
 localStorage.setItem('h4ws',JSON.stringify({url,user}));
 try{ws&&ws.close()}catch(e){}
 ws=new WebSocket(url);status('Conectando…');
 ws.onopen=()=>send({t:action,user,pass,name:(P.mmo&&P.mmo.name)||user,cls:(P.mmo&&P.mmo.cls)||'guerreiro',look:(P.mmo&&P.mmo.look)||'#7b2cff'});
 ws.onmessage=ev=>{let d;try{d=JSON.parse(ev.data)}catch(e){return}
  if(d.t==='welcome'){me=d.you;status('Online como '+me.name+' — '+d.online+' jogador(es)');closePanel();}
  else if(d.t==='snapshot'){remotes=new Map(d.players.filter(p=>!me||p.id!==me.id).map(p=>[p.id,p]));syncMeshes();
   if(d.you){me=d.you;}}
  else if(d.t==='chat')log('💬 ['+d.ch+'] '+d.from+': '+d.msg);
  else if(d.t==='loot')log('🎁 Servidor: +'+d.xp+' XP, +'+d.gold+' ouro'+(d.item?', '+d.item:''));
  else if(d.t==='error')status('Erro: '+d.msg);};
 ws.onclose=()=>{status('Desconectado');remotes.clear();syncMeshes();};
 ws.onerror=()=>status('Falha de conexão (servidor/WSS)');};
window.h4WsChat=function(){const msg=prompt('Mensagem global:');if(msg)send({t:'chat',ch:'global',msg});};
setInterval(()=>{const now=Date.now();if(!ws||ws.readyState!==1||!me||now-lastSend<200)return;lastSend=now;
 send({t:'move',x:P.x/32,y:P.y/32});},200);
window.__h4ws={send,get online(){return !!(ws&&ws.readyState===1)},remotes:()=>[...remotes.values()]};
// botão no HUD
const b=document.createElement('button');b.textContent='🌐 Online';b.onclick=window.h4WsPanel;
b.style.cssText='position:absolute;top:52px;right:14px;z-index:8;padding:8px 10px;border-radius:10px;background:#140b2bd9;color:#7df9ff;border:1px solid #7df9ff88';
document.getElementById('game').appendChild(b);
})();
