import os
HERE=os.path.dirname(os.path.abspath(__file__))
BODY='''
<div class="stage">
  <div class="bg"></div><div class="bgfx"></div>
  <div class="topbar"><span class="loc">Goblin Forest</span><span class="fl">Floor 2</span><span class="wave">Wave 3</span></div>
  <div class="timeline">
    <span class="tl-lbl">NEXT</span>
    <span class="chip hero now">Mira</span><span class="chip hero">Dao</span><span class="chip foe">Hexer</span><span class="chip foe">Shaman</span><span class="chip hero">Kara</span><span class="chip foe">Mage</span>
  </div>
  <div class="enemies">
    <div class="foe-wrap" style="left:250px"><div class="plate"><div class="pn">Goblin Hexer <i class="lvl">Lv6</i></div><div class="bar hp"><b style="width:100%"></b></div><div class="pips"><s class="on"></s><s></s><s></s></div><div class="intent"><em>⚔</em> Scratch → Mira</div></div><img src="GoblinMinion.png" class="sprite"></div>
    <div class="foe-wrap target" style="left:520px"><div class="plate"><div class="pn">Goblin Shaman <i class="lvl">Lv7</i></div><div class="bar hp"><b style="width:62%"></b></div><div class="pips"><s class="on"></s><s class="on"></s><s></s></div><div class="intent warn"><em>✦</em> Charging: Hex Storm</div></div><img src="GoblinShaman.png" class="sprite"><div class="reticle"></div></div>
    <div class="foe-wrap" style="left:790px"><div class="plate"><div class="pn">Goblin Mage <i class="lvl">Lv6</i></div><div class="bar hp"><b style="width:84%"></b></div><div class="pips"><s></s><s></s><s></s></div><div class="intent"><em>✹</em> Lightning Bolt → Kara</div></div><img src="GoblinMage.png" class="sprite"></div>
  </div>
  <div class="dmg">1,248<small>BREAK!</small></div>
  <div class="turn-banner"><span>Mira's Turn</span></div>
  <div class="command">
    <div class="cmd">Attack</div><div class="cmd">Defend <small>Perfect Guard</small></div><div class="cmd sel">Skills</div><div class="cmd">Items</div><div class="cmd">Orders</div><div class="cmd">Combos</div>
  </div>
  <div class="skills">
    <div class="sk-head">Skills</div>
    <div class="sk sel"><span class="skn">Holy Strike</span><span class="cost mp">52 MP</span><span class="cost sp">39 SP</span><span class="tag">BREAK ×2</span></div>
    <div class="sk"><span class="skn">Divine Shield</span><span class="cost mp">64 MP</span><span class="cost sp">13 SP</span></div>
    <div class="sk"><span class="skn">Aura of Vitality</span><span class="cost mp">77 MP</span></div>
    <div class="sk-desc">Light damage to one foe. Doubles Break damage against a charging enemy.</div>
  </div>
  <div class="link"><span class="ll">LINK</span><div class="lbar"><b style="width:68%"></b></div><span class="lv">68%</span></div>
  <div class="party">
    <div class="card active"><div class="cn">Mira</div><div class="cc">Paladin · Lv7</div>
      <div class="row"><i>HP</i><div class="bar hp"><b style="width:76%"></b></div><span>150/198</span></div>
      <div class="row"><i>MP</i><div class="bar mp"><b style="width:100%"></b></div><span>119/119</span></div>
      <div class="row"><i>SP</i><div class="bar sp"><b style="width:100%"></b></div><span>126/126</span></div></div>
    <div class="card"><div class="cn">Kara</div><div class="cc">Cleric · Lv7</div><div class="auto">AUTO</div>
      <div class="row"><i>HP</i><div class="bar hp"><b style="width:87%"></b></div><span>168/194</span></div>
      <div class="row"><i>MP</i><div class="bar mp"><b style="width:100%"></b></div><span>141/141</span></div>
      <div class="row"><i>SP</i><div class="bar sp"><b style="width:100%"></b></div><span>103/103</span></div><div class="st">POISON 5 · BLEED 1</div></div>
    <div class="card"><div class="cn">Dao</div><div class="cc">Berserker · Lv7</div><div class="auto">AUTO</div>
      <div class="row"><i>HP</i><div class="bar hp"><b style="width:100%"></b></div><span>301/301</span></div>
      <div class="row"><i>MP</i><div class="bar mp"><b style="width:100%"></b></div><span>95/95</span></div>
      <div class="row"><i>SP</i><div class="bar sp"><b style="width:100%"></b></div><span>130/130</span></div></div>
  </div>
  <div class="tag-style">STYLE_NAME</div>
</div>'''
BASE='''
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:1280px;height:720px;overflow:hidden;background:#000}
.stage{position:relative;width:1280px;height:720px;overflow:hidden}
.bg{position:absolute;inset:0;background:url(WaveBackground.png) center/cover;image-rendering:pixelated}
.bgfx{position:absolute;inset:0}
.topbar{position:absolute;left:24px;top:18px;display:flex;gap:0}
.timeline{position:absolute;left:24px;top:70px;display:flex;gap:6px;align-items:center}
.enemies{position:absolute;left:0;top:0;width:100%;height:100%}
.foe-wrap{position:absolute;top:150px;width:230px;display:flex;flex-direction:column;align-items:center}
.sprite{width:150px;height:150px;image-rendering:pixelated;margin-top:30px}
.plate{width:220px}
.bar{height:10px;position:relative;overflow:hidden}
.bar b{position:absolute;left:0;top:0;bottom:0;display:block}
.pips{display:flex;gap:4px;margin-top:4px}.pips s{display:block;width:16px;height:6px;text-decoration:none}
.command{position:absolute;right:24px;top:300px;width:280px}
.skills{position:absolute;left:330px;top:120px;width:470px;display:none}
.party{position:absolute;left:24px;bottom:16px;display:flex;gap:16px}
.card{width:300px;position:relative}
.row{display:flex;align-items:center;gap:8px;margin-top:4px}.row .bar{flex:1}.row i{font-style:normal;width:24px}.row span{width:70px;text-align:right}
.auto{position:absolute;right:12px;top:12px}
.link{position:absolute;left:24px;bottom:160px;display:flex;align-items:center;gap:10px;width:420px}.lbar{flex:1;height:12px;position:relative;overflow:hidden}.lbar b{position:absolute;inset:0 auto 0 0}
.turn-banner{position:absolute}
.dmg{position:absolute;left:560px;top:180px}
.reticle{position:absolute}
.tag-style{position:absolute;right:16px;bottom:8px;font:600 11px Inter;letter-spacing:3px;opacity:.55;color:#fff}
'''
STYLES={}
STYLES['a_crimson_edge']=('CRIMSON EDGE', '''
body{font-family:'Barlow Condensed',sans-serif;color:#fff}
.bg{filter:grayscale(.85) contrast(1.2) brightness(.45)}
.bgfx{background:
  radial-gradient(circle at 70% 40%,rgba(255,30,60,.35),transparent 55%),
  repeating-linear-gradient(115deg,rgba(255,255,255,.035) 0 2px,transparent 2px 14px),
  linear-gradient(115deg,transparent 58%,rgba(220,20,40,.85) 58%,rgba(220,20,40,.85) 61%,transparent 61%),
  linear-gradient(115deg,transparent 61.6%,#0a0a0a 61.6%);}
.topbar{transform:skew(-14deg);left:30px}
.topbar span{font-family:Anton;font-size:26px;letter-spacing:1px;padding:4px 18px;text-transform:uppercase}
.topbar .loc{background:#fff;color:#0a0a0a}
.topbar .fl{background:#e0142c}.topbar .wave{background:#0a0a0a;border:2px solid #fff}
.timeline .tl-lbl{font-family:Anton;font-size:16px;color:#e0142c;letter-spacing:2px}
.chip{transform:skew(-14deg);padding:3px 12px;font-weight:800;font-size:16px;text-transform:uppercase}
.chip.hero{background:#fff;color:#111}.chip.foe{background:#111;color:#ff4458;border:1.5px solid #ff4458}
.chip.now{background:#e0142c;color:#fff;transform:skew(-14deg) scale(1.25);margin-right:8px;box-shadow:4px 4px 0 #000}
.plate{transform:rotate(-3deg);background:#0a0a0a;border-left:6px solid #e0142c;padding:6px 10px;box-shadow:6px 6px 0 rgba(224,20,44,.6)}
.pn{font-family:Anton;font-size:20px;text-transform:uppercase;letter-spacing:.5px}.pn .lvl{font-family:'Barlow Condensed';font-style:normal;color:#ff4458;font-size:15px}
.bar{background:#333;transform:skew(-20deg)}.bar.hp b{background:linear-gradient(90deg,#fff,#ffd4d9)}
.pips s{background:#444;transform:skew(-20deg)}.pips s.on{background:#ffd400}
.intent{font-weight:700;font-size:15px;margin-top:3px;color:#ddd}.intent em{font-style:normal;color:#e0142c}.intent.warn{color:#ffd400;animation:none}
.target .plate{background:#e0142c;border-left-color:#fff;box-shadow:6px 6px 0 #000}
.target .pips s{background:#7a0010}.target .pips s.on{background:#fff}
.target .sprite{filter:drop-shadow(0 0 0 #fff) drop-shadow(3px 0 0 #fff) drop-shadow(-3px 0 0 #fff) drop-shadow(0 3px 0 #fff)}
.reticle{left:40px;top:118px;width:150px;height:150px;border:5px solid #ffd400;transform:rotate(45deg) scale(.82);box-shadow:0 0 0 4px #000}
.dmg{left:640px;top:250px;font-family:Anton;font-size:72px;color:#fff;-webkit-text-stroke:3px #000;text-shadow:6px 6px 0 #e0142c;transform:rotate(-8deg)}
.dmg small{display:block;font-size:30px;color:#ffd400;-webkit-text-stroke:2px #000;text-shadow:4px 4px 0 #000;margin-top:-14px;margin-left:40px}
.turn-banner{right:-20px;top:206px;width:470px;height:70px;background:#fff;transform:skew(-14deg) rotate(-4deg);box-shadow:8px 8px 0 #e0142c}
.turn-banner span{display:block;font-family:Anton;font-size:50px;color:#0a0a0a;text-transform:uppercase;line-height:70px;padding-left:40px;letter-spacing:1px}
.command{top:300px;right:10px}
.cmd{font-family:Anton;font-size:30px;text-transform:uppercase;color:#fff;padding:2px 18px;margin:2px 0;transform:skew(-14deg);background:rgba(0,0,0,.7);border-left:5px solid #555;letter-spacing:1px}
.cmd small{font-family:'Barlow Condensed';font-size:15px;color:#ffd400;letter-spacing:0}
.cmd:nth-child(odd){margin-left:16px}
.cmd.sel{background:#e0142c;border-left-color:#fff;font-size:40px;transform:skew(-14deg) translateX(-30px);box-shadow:8px 6px 0 #000}
.skills{display:block;left:560px;top:302px;width:410px;background:#0a0a0a;border:3px solid #fff;transform:skew(-6deg);padding:10px 14px;box-shadow:10px 10px 0 #e0142c}
.sk-head{font-family:Anton;font-size:18px;color:#e0142c;letter-spacing:3px}
.sk{display:flex;gap:8px;align-items:center;padding:5px 8px;font-weight:700;font-size:20px}
.sk .skn{flex:1;text-transform:uppercase}
.sk.sel{background:#fff;color:#000}
.cost{font-size:14px;padding:0 5px}.cost.mp{background:#2a6cff;color:#fff}.cost.sp{background:#ffd400;color:#000}
.tag{font-size:13px;background:#e0142c;color:#fff;padding:0 5px}
.sk-desc{font-size:15px;color:#bbb;margin-top:6px;border-top:1px solid #444;padding-top:6px}
.link{bottom:176px}.ll{font-family:Anton;font-size:22px;color:#ffd400;letter-spacing:2px}
.lbar{background:#222;transform:skew(-20deg);border:2px solid #fff}.lbar b{background:repeating-linear-gradient(115deg,#ffd400 0 10px,#ffb000 10px 20px)}.lv{font-family:Anton;font-size:22px}
.card{background:#0a0a0a;padding:10px 14px 12px;transform:skew(-8deg);border-top:4px solid #fff;box-shadow:6px 6px 0 rgba(0,0,0,.6)}
.card>*{transform:skew(8deg)}
.card.active{background:#e0142c;border-top-color:#ffd400;transform:skew(-8deg) translateY(-14px);box-shadow:8px 8px 0 #000}
.cn{font-family:Anton;font-size:30px;text-transform:uppercase;line-height:1}.cc{font-weight:700;font-size:15px;opacity:.8;letter-spacing:1px;text-transform:uppercase}
.row{font-weight:700;font-size:14px}.bar.mp b{background:#2a6cff}.bar.sp b{background:#ffd400}.card .bar.hp b{background:#3df07a}
.card.active .bar{background:#7a0010}.card.active .bar.hp b{background:#fff}
.auto{font-family:Anton;font-size:13px;background:#fff;color:#000;padding:1px 8px;letter-spacing:2px}
.st{font-size:13px;color:#b070ff;font-weight:800;margin-top:3px}

.foe-wrap{top:118px}.foe-wrap:nth-child(1){left:150px!important}.foe-wrap:nth-child(2){left:400px!important}.foe-wrap:nth-child(3){left:650px!important}
.turn-banner{top:250px}.command{top:336px}.cmd{font-size:27px}.cmd.sel{font-size:36px}
.skills{left:520px;top:368px;width:400px;padding:8px 12px}.sk{font-size:18px;padding:3px 8px}
.dmg{left:470px;top:170px}
.card.active{transform:skew(-8deg) translateY(-8px)}
''')
STYLES['b_gilded_atlas']=('GILDED ATLAS', '''
body{font-family:'EB Garamond',serif;color:#efe4c8}
.bg{filter:sepia(.35) saturate(.8) brightness(.6)}
.bgfx{background:radial-gradient(ellipse at center,transparent 40%,rgba(6,10,24,.85) 100%)}
.frame{}
.topbar{left:50%;transform:translateX(-50%);top:14px;background:linear-gradient(#18233f,#0e1529);border:1px solid #c9a45a;outline:1px solid #c9a45a;outline-offset:3px;padding:6px 26px;gap:20px}
.topbar span{font-family:Cinzel;font-weight:700;font-size:20px;letter-spacing:3px;color:#f3dfa4}
.topbar .fl,.topbar .wave{color:#c9a45a}
.topbar .fl::before,.topbar .wave::before{content:'❖';margin-right:18px;color:#7d6634;font-size:14px}
.timeline{top:66px;left:50%;transform:translateX(-50%)}
.tl-lbl{font-family:Cinzel;font-size:12px;letter-spacing:3px;color:#c9a45a}
.chip{font-family:Cinzel;font-size:13px;font-weight:700;padding:3px 10px;border:1px solid #7d6634;background:#0e1529;border-radius:2px}
.chip.hero{color:#bfe0ff}.chip.foe{color:#e89a8a}
.chip.now{border-color:#f3dfa4;background:linear-gradient(#3a2f12,#1c170a);color:#fff3c8;box-shadow:0 0 12px rgba(243,223,164,.5)}
.foe-wrap{top:150px}
.plate{background:linear-gradient(#141d36ee,#0b1124ee);border:1px solid #c9a45a;padding:6px 10px 7px;position:relative;border-radius:2px;box-shadow:0 4px 14px #000a}
.plate::before,.plate::after{content:'';position:absolute;width:10px;height:10px;border:2px solid #f3dfa4}
.plate::before{left:-4px;top:-4px;border-right:none;border-bottom:none}.plate::after{right:-4px;bottom:-4px;border-left:none;border-top:none}
.pn{font-family:Cinzel;font-weight:700;font-size:15px;color:#f3dfa4;letter-spacing:1px}.pn .lvl{font-family:'EB Garamond';color:#c9a45a;font-size:14px}
.bar{background:#050812;border:1px solid #5a4a26;height:9px}.bar.hp b{background:linear-gradient(#e0705a,#9e2f22)}
.pips s{width:12px;height:12px;transform:rotate(45deg);border:1px solid #c9a45a;background:#0b1124}.pips s.on{background:#f3dfa4;box-shadow:0 0 6px #f3dfa4}
.intent{font-style:italic;font-size:15px;margin-top:3px;color:#d8cba8}.intent em{font-style:normal;color:#c9a45a}.intent.warn{color:#ffcf6a}
.target .plate{border-color:#f3dfa4;box-shadow:0 0 18px rgba(243,223,164,.45)}
.reticle{left:50%;top:115px;width:170px;height:170px;transform:translateX(-50%);border-radius:50%;border:2px solid rgba(243,223,164,.8);box-shadow:inset 0 0 0 6px rgba(243,223,164,.15),0 0 20px rgba(243,223,164,.3)}
.reticle::after{content:'';position:absolute;inset:14px;border-radius:50%;border:1px dashed rgba(243,223,164,.7)}
.target .sprite{filter:drop-shadow(0 0 10px rgba(255,230,160,.7))}
.dmg{left:672px;top:250px;font-family:Cinzel;font-weight:700;font-size:54px;color:#fff6dc;text-shadow:0 0 14px #c9a45a,0 3px 0 #6b4f1a}
.dmg small{display:block;font-size:22px;letter-spacing:6px;color:#ffcf6a;margin-top:-6px}
.turn-banner{left:0;right:0;top:318px;text-align:center;display:none}
.command{right:28px;top:250px;width:250px;background:linear-gradient(#18233f,#0b1124);border:1px solid #c9a45a;outline:1px solid #7d6634;outline-offset:4px;padding:34px 0 10px}
.command::before{content:"Mira's Turn";position:absolute;top:6px;left:0;right:0;text-align:center;font-family:Cinzel;font-weight:700;font-size:16px;letter-spacing:3px;color:#f3dfa4;border-bottom:1px solid #5a4a26;padding-bottom:6px}
.cmd{font-family:Cinzel;font-size:18px;letter-spacing:2px;padding:6px 22px 6px 40px;color:#d8cba8;position:relative}
.cmd small{font-family:'EB Garamond';font-style:italic;font-size:13px;color:#c9a45a;letter-spacing:0}
.cmd.sel{color:#fff3c8;background:linear-gradient(90deg,rgba(201,164,90,.35),transparent)}
.cmd.sel::before{content:'▶';position:absolute;left:16px;color:#f3dfa4;font-size:14px;top:9px}
.skills{display:block;left:470px;top:400px;width:520px;background:url() ,linear-gradient(#efe1bd,#d9c596);color:#2a1d0a;padding:12px 20px 12px;border:1px solid #6b4f1a;box-shadow:0 0 0 4px #1a1408,0 0 0 5px #c9a45a,0 10px 30px #000;border-radius:2px}
.sk-head{font-family:Cinzel;font-weight:700;font-size:15px;letter-spacing:4px;color:#6b2a14;border-bottom:1px solid #8a6a30;padding-bottom:4px;margin-bottom:4px}
.sk{display:flex;gap:10px;align-items:baseline;padding:3px 8px;font-size:19px;font-weight:600}
.sk .skn{flex:1}.sk.sel{background:rgba(107,42,20,.15);border-left:3px solid #6b2a14}
.cost{font-size:14px;font-style:italic}.cost.mp{color:#1d4f9a}.cost.sp{color:#8a5a00}
.tag{font-family:Cinzel;font-size:11px;color:#fff;background:#6b2a14;padding:1px 6px;letter-spacing:1px}
.sk-desc{font-style:italic;font-size:15px;margin-top:4px;color:#4a3a1c}
.link{left:50%;transform:translateX(-50%);bottom:168px;width:360px}.ll{font-family:Cinzel;font-size:13px;letter-spacing:4px;color:#c9a45a}
.lbar{border:1px solid #c9a45a;background:#050812;height:10px}.lbar b{background:linear-gradient(90deg,#7d6634,#f3dfa4)}.lv{font-family:Cinzel;font-size:14px;color:#f3dfa4}
.party{left:50%;transform:translateX(-50%);gap:18px}
.card{width:300px;background:linear-gradient(#18233f,#0b1124);border:1px solid #7d6634;padding:8px 14px 10px;border-radius:2px}
.card.active{border-color:#f3dfa4;box-shadow:0 0 0 1px #f3dfa4,0 0 22px rgba(243,223,164,.35);transform:translateY(-10px)}
.cn{font-family:Cinzel;font-weight:700;font-size:20px;color:#f3dfa4;letter-spacing:1px}.cc{font-style:italic;font-size:14px;color:#c9a45a}
.row{font-size:14px}.row i{font-family:Cinzel;font-size:11px;color:#c9a45a}.card .bar.hp b{background:linear-gradient(#7ad08a,#2e7a3c)}.bar.mp b{background:linear-gradient(#7ab0f0,#2c5aa0)}.bar.sp b{background:linear-gradient(#f0d070,#a07a1c)}
.auto{font-family:Cinzel;font-size:10px;letter-spacing:2px;border:1px solid #7d6634;color:#c9a45a;padding:1px 6px}
.st{font-size:13px;color:#c89ad8;font-style:italic;margin-top:2px}

.skills{top:352px;left:440px;width:500px}
.link{left:auto;right:28px;bottom:auto;top:528px;width:250px;transform:none}
''')
STYLES['c_arcane_neon']=('ARCANE NEON', '''
body{font-family:Rajdhani,sans-serif;color:#dff6ff;font-weight:500}
.bg{filter:hue-rotate(170deg) saturate(1.4) brightness(.35) blur(1px)}
.bgfx{background:radial-gradient(circle at 50% 40%,rgba(0,220,255,.16),transparent 50%),radial-gradient(circle at 90% 90%,rgba(255,0,170,.18),transparent 45%),repeating-linear-gradient(0deg,rgba(0,0,0,.18) 0 1px,transparent 1px 3px)}
.glass{}
.topbar{gap:10px;top:16px}
.topbar span{font-weight:700;font-size:20px;letter-spacing:4px;text-transform:uppercase;padding:4px 14px;background:rgba(10,20,40,.55);border:1px solid rgba(0,229,255,.5);backdrop-filter:blur(6px);clip-path:polygon(10px 0,100% 0,calc(100% - 10px) 100%,0 100%)}
.topbar .loc{color:#00e5ff;text-shadow:0 0 10px #00e5ff}
.timeline .tl-lbl{font-size:12px;letter-spacing:4px;color:#ff3ec8}
.chip{font-weight:700;font-size:15px;padding:2px 12px;clip-path:polygon(8px 0,100% 0,calc(100% - 8px) 100%,0 100%)}
.chip.hero{background:rgba(0,229,255,.18);color:#7ff3ff}.chip.foe{background:rgba(255,62,200,.18);color:#ff8ee0}
.chip.now{background:#00e5ff;color:#001018;box-shadow:0 0 18px #00e5ff;transform:scale(1.2);margin-right:6px}
.plate{background:rgba(8,16,34,.62);backdrop-filter:blur(8px);border:1px solid rgba(255,62,200,.45);padding:6px 10px;clip-path:polygon(0 0,calc(100% - 14px) 0,100% 14px,100% 100%,14px 100%,0 calc(100% - 14px))}
.pn{font-weight:700;font-size:17px;letter-spacing:2px;text-transform:uppercase;color:#ffd6f4}.pn .lvl{font-style:normal;color:#ff3ec8;font-size:13px}
.bar{background:rgba(255,255,255,.08);height:7px}.bar.hp b{background:linear-gradient(90deg,#ff3ec8,#ff8a5c);box-shadow:0 0 10px #ff3ec8}
.pips s{background:rgba(255,255,255,.12);width:18px;height:4px}.pips s.on{background:#ffe44d;box-shadow:0 0 8px #ffe44d}
.intent{font-size:15px;margin-top:2px;color:#bcd}.intent em{font-style:normal;color:#ff3ec8}.intent.warn{color:#ffe44d;text-shadow:0 0 8px #ffe44d}
.target .plate{border-color:#00e5ff;box-shadow:inset 0 0 20px rgba(0,229,255,.3)}
.target .sprite{filter:drop-shadow(0 0 12px #00e5ff) drop-shadow(0 0 2px #00e5ff)}
.reticle{left:50%;top:112px;width:180px;height:180px;transform:translateX(-50%);border-radius:50%;border:2px solid #00e5ff;box-shadow:0 0 18px #00e5ff,inset 0 0 18px rgba(0,229,255,.4);background:conic-gradient(from 20deg,transparent 0 20%,rgba(0,229,255,.25) 20% 25%,transparent 25% 45%,rgba(0,229,255,.25) 45% 50%,transparent 50% 70%,rgba(0,229,255,.25) 70% 75%,transparent 75%);-webkit-mask:radial-gradient(circle,transparent 62%,#000 63%)}
.dmg{left:680px;top:250px;font-weight:700;font-size:64px;color:#fff;text-shadow:0 0 6px #fff,0 0 22px #00e5ff,0 0 44px #00e5ff;letter-spacing:2px;font-style:italic}
.dmg small{display:block;font-size:24px;letter-spacing:8px;color:#ffe44d;text-shadow:0 0 12px #ffe44d;margin-top:-10px}
.turn-banner{left:0;right:0;top:110px;height:1px;display:none}
.command{right:22px;top:260px;width:270px;padding:12px;background:rgba(8,16,34,.6);backdrop-filter:blur(10px);border:1px solid rgba(0,229,255,.45);clip-path:polygon(0 0,calc(100% - 20px) 0,100% 20px,100% 100%,20px 100%,0 calc(100% - 20px))}
.command::before{content:"MIRA // YOUR TURN";display:block;font-size:13px;letter-spacing:4px;color:#00e5ff;margin-bottom:6px;text-shadow:0 0 8px #00e5ff}
.cmd{font-weight:700;font-size:21px;letter-spacing:3px;text-transform:uppercase;padding:4px 12px;color:#9fc3d6;border-left:2px solid transparent}
.cmd small{font-size:13px;color:#ffe44d;letter-spacing:1px}
.cmd.sel{color:#fff;background:linear-gradient(90deg,rgba(0,229,255,.35),transparent);border-left-color:#00e5ff;text-shadow:0 0 10px #00e5ff}
.skills{display:block;left:540px;top:400px;width:440px;padding:10px 14px;background:rgba(8,16,34,.7);backdrop-filter:blur(10px);border:1px solid rgba(255,62,200,.5);clip-path:polygon(0 0,calc(100% - 18px) 0,100% 18px,100% 100%,18px 100%,0 calc(100% - 18px))}
.sk-head{font-size:13px;letter-spacing:4px;color:#ff3ec8;text-transform:uppercase}
.sk{display:flex;gap:8px;align-items:center;padding:4px 8px;font-size:19px;font-weight:600}
.sk .skn{flex:1}.sk.sel{background:rgba(255,62,200,.2);box-shadow:inset 3px 0 0 #ff3ec8}
.cost{font-size:13px;font-weight:700;padding:0 6px;border-radius:2px}.cost.mp{color:#6fb6ff;border:1px solid #6fb6ff}.cost.sp{color:#ffe44d;border:1px solid #ffe44d}
.tag{font-size:12px;font-weight:700;color:#001018;background:#00e5ff;padding:0 6px;letter-spacing:1px}
.sk-desc{font-size:15px;color:#9fb4c4;margin-top:4px}
.link{bottom:170px;width:460px}.ll{font-size:14px;font-weight:700;letter-spacing:5px;color:#ffe44d;text-shadow:0 0 8px #ffe44d}
.lbar{height:8px;background:rgba(255,255,255,.08)}.lbar b{background:linear-gradient(90deg,#ff3ec8,#ffe44d);box-shadow:0 0 14px #ffe44d}.lv{font-weight:700;color:#ffe44d}
.card{width:300px;background:rgba(8,16,34,.6);backdrop-filter:blur(8px);border:1px solid rgba(0,229,255,.25);padding:8px 14px 10px;clip-path:polygon(0 0,calc(100% - 16px) 0,100% 16px,100% 100%,16px 100%,0 calc(100% - 16px))}
.card.active{border-color:#00e5ff;background:linear-gradient(160deg,rgba(0,229,255,.25),rgba(8,16,34,.6) 60%);box-shadow:inset 0 0 24px rgba(0,229,255,.25)}
.cn{font-weight:700;font-size:24px;letter-spacing:3px;text-transform:uppercase;line-height:1.1}.card.active .cn{color:#00e5ff;text-shadow:0 0 10px #00e5ff}.cc{font-size:14px;color:#8fb0c4;letter-spacing:2px;text-transform:uppercase}
.row{font-size:14px;font-weight:600}.row i{color:#7ff3ff;font-size:12px}.card .bar.hp b{background:linear-gradient(90deg,#00ffa3,#00e5ff);box-shadow:0 0 8px #00ffa3}.bar.mp b{background:#6fb6ff;box-shadow:0 0 8px #6fb6ff}.bar.sp b{background:#ffe44d;box-shadow:0 0 8px #ffe44d}
.auto{font-size:11px;letter-spacing:3px;color:#00e5ff;border:1px solid #00e5ff;padding:0 6px}
.st{font-size:13px;color:#c78bff;font-weight:700;letter-spacing:1px;margin-top:2px}

.skills{top:372px}.sk{padding:3px 8px}
''')
STYLES['d_punk_edge']=('PUNK EDGE', open(os.path.join(HERE,'punk_style.css')).read())
EXTRA={'d_punk_edge': open(os.path.join(HERE,'punk_extra.html')).read()}
for key,(name,css) in STYLES.items():
    body=BODY.replace("STYLE_NAME",name)
    if key in EXTRA:
        body=body.replace('<div class="bgfx"></div>','<div class="bgfx"></div>'+EXTRA[key]).replace('<div class="tag-style">','<div class="grime"></div><div class="tag-style">')
    html=f'<!doctype html><html><head><meta charset="utf-8"><link rel="stylesheet" href="fonts.css"><style>{BASE}{css}</style></head><body>{body}</body></html>'
    open(os.path.join(HERE,key+'.html'),'w').write(html)
print('ok')
