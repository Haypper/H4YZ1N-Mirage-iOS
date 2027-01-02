# v18 sons originais sintetizados (sem sample de terceiro)
import math, random, struct, wave, os
SR=22050; OUT=os.path.join(os.path.dirname(__file__),"..","assets_audio")
random.seed(18)
def save(name,samples):
    samples=[max(-1,min(1,x)) for x in samples]
    with wave.open(os.path.join(OUT,name+".wav"),"wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h",int(x*30000)) for x in samples))
    print(name, round(len(samples)/SR,2),"s")
def tone(dur,f0,f1,vol=.5,wavef="sin",decay=3):
    n=int(dur*SR); out=[]
    ph=0
    for i in range(n):
        t=i/SR; f=f0+(f1-f0)*i/n; ph+=2*math.pi*f/SR
        v=math.sin(ph) if wavef=="sin" else (1 if math.sin(ph)>=0 else -1)*.6 if wavef=="sq" else math.sin(ph)+.4*math.sin(2*ph)+.2*math.sin(3*ph)
        out.append(v*vol*math.exp(-decay*t/dur))
    return out
def noise(dur,vol=.4,decay=4,lp=.2):
    n=int(dur*SR); out=[]; y=0
    for i in range(n):
        y+=lp*(random.uniform(-1,1)-y); out.append(y*vol*math.exp(-decay*i/n))
    return out
def mix(*tracks):
    n=max(len(t) for t in tracks); out=[0]*n
    for t in tracks:
        for i,v in enumerate(t): out[i]+=v
    return out
def seq(notes,note_dur,vol=.35,wavef="tri"):
    out=[]
    for f in notes:
        out+= tone(note_dur,f,f,vol,wavef,1.2) if f else [0]*int(note_dur*SR)
    return out
save("passo",mix(noise(.12,.5,6,.12),tone(.1,90,55,.35)))
save("galope",mix(*[ [0]*int(.13*i*SR)+noise(.1,.55,6,.15) for i in range(4)]))
save("relincho",mix(tone(.7,700,1150,.32,"tri",.8),tone(.7,1050,1600,.16,"sin",.8)))
save("rugido_boss",mix(tone(1.2,85,45,.75,"tri",.7),noise(1.2,.5,1,.05),tone(1.2,170,90,.35,"sq",.9)))
save("critico",mix(tone(.28,900,1800,.45,"tri",2),noise(.2,.3,5,.5)))
save("morte_monstro",mix(tone(.5,320,60,.5,"tri",2),noise(.4,.3,3,.2)))
save("bau",seq([523,659,784,1047],.14,.4))
save("escada",seq([392,330,262,196],.13,.3))
save("vitoria",seq([523,659,784,1047,784,1047],.16,.42))
save("derrota",seq([392,370,349,262],.22,.35))
save("sino_arena",mix(tone(1.0,880,880,.5,"tri",2.5),tone(1.0,1320,1320,.22,"sin",3)))
save("portal",mix(tone(.8,220,880,.35,"sin",.8),tone(.8,330,1320,.18,"sin",.8)))
# musicas 8s loop: baixo + arpejo
def musica(name,root,scale,tempo=.25,vol=.28,bass_vol=.3):
    notes=[]; 
    for rep in range(2):
        for i in scale: notes.append(root*2**(i/12))
    arp=seq(notes,tempo,vol)
    bass=[]
    for i in range(int(8/(tempo*4))):
        bass+=tone(tempo*4,root/2,root/2,bass_vol,"tri",.6)
    out=mix(arp,bass)
    # fade pontas p/ loop sem clique
    for i in range(2000):
        out[i]*=i/2000; out[-1-i]*=i/2000
    save(name,out[:8*SR])
musica("musica_boss",110,[0,3,6,3,0,3,10,6,0,3,6,3,12,10,6,3],.25,.30,.38)
musica("musica_dungeon",98,[0,7,3,10,0,7,5,3,0,7,3,10,12,10,7,5],.5,.24,.30)
musica("musica_arena",147,[0,4,7,12,7,4,0,4,5,9,12,9,7,4,2,0],.25,.28,.32)
