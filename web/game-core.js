// Sonic: Shattered Reality — pure simulation core (no DOM).
// Mirrors the iOS SpriteKit game numbers; used by web/index.html and the
// Node bot playtest (playtest/bot.js) so Muse can actually play it.
'use strict';
const W = 1334, H = 750;
const ROOM = { x: 150, y: 105, w: 1034, h: 555 };
ROOM.maxX = ROOM.x + ROOM.w; ROOM.maxY = ROOM.y + ROOM.h;
ROOM.midX = ROOM.x + ROOM.w / 2; ROOM.midY = ROOM.y + ROOM.h / 2;

function RNG(seed) {
  let s = (seed >>> 0) || 0x9E3779B9;
  const next = () => { s ^= s << 13; s ^= s >>> 17; s ^= s << 5; s >>>= 0; return s; };
  return {
    next, int: n => n <= 0 ? 0 : next() % n,
    range: (lo, hi) => lo + (next() % Math.max(1, hi - lo + 1)),
    double: () => (next() % 100000) / 100000,
    chance: p => (next() % 100000) / 100000 < p,
    pick: a => a.length ? a[next() % a.length] : null,
  };
}
const ITEMS = [
  ['power','Power Sneakers','+damage',15],['rapid','Rapid Rings','+fire rate',15],
  ['speed','Tailwind Charm','+move speed',10],['twin','Twin Halo','+1 projectile',30],
  ['pierce','Crystal Quill','shots pierce',20],['homing','Seeker Shard','shots home',25],
  ['heart','Heart Container','+1 max heart, heal',20],['magnet','Ring Magnet','pickups fly to you',12],
  ['shield','Bubble Shield','blocks a hit, recharges',20],['big','Giant Ring Core','bigger, stronger shots',18],
  ['dash','Phase Boots','faster dash recharge',12],['luck','Lucky Chao Bell','more drops',12],
  ['bounce','Bounce Pads','shots bounce off walls',22],['orbit','Orbit Rings','2 orbiting guards',26],
  ['vamp','Vampire Fang','kills sometimes heal',24],['glass','Glass Cannon','+2 dmg, -1 heart',28],
  ['boots','Spike Boots','dash hurts more, longer',16],['echo','Echo Bell','every 5th shot triple',26],
  ['crit','Deadeye Emerald','crit chance, crits hit harder',18],
  ['chain','Storm Conductor','shots arc to a nearby enemy',24],
  ['frost','Frost Shard','shots slow enemies',20],
  ['ember','Ember Core','shots set enemies burning',20],
  ['sniper','Longshot Lens','faster, longer, stronger shots',22],
  ['regen','Regen Ring','heal slowly over time',24],
  ['armor','Iron Quill Mail','chance to shrug off a hit',20],
  ['greed','Greed Idol','rings often count double',16],
  ['bombbag','Bomb Bag','+3 bombs, bigger blasts',14],
  ['keyring','Master Keyring','+2 keys, treasure opens free',14],
  ['chao','Chao Buddy','a chao familiar shoots for you',28],
  ['supercharge','Supercharge Cell','special charges faster, blasts harder',26],
].map(([id,name,desc,price]) => ({id,name,desc,price}));
const ENEMY_STATS = {
  chaser:[3,28,118], shooter:[3,27,82], dasher:[2.5,26,95], tank:[12,44,55],
  splitter:[4,32,90], orbiter:[3,27,105], mini:[1.5,19,140],
  turret:[5,30,0], weaver:[3,26,150], bomber:[2,26,130], healer:[4,27,95],
  sniper:[3,26,72], lancer:[4,27,88], spawner:[6.5,34,58],
  phantom:[3.5,26,112], triad:[5,30,92], warden:[11,42,62],
};
const CHARACTERS = {
  sonic:    {name:'Sonic',    hp:6, damage:0,    fire:1,    speed:300, dashCd:1,    dashDamage:1,   crit:0,    specialGain:1},
  tails:    {name:'Tails',    hp:6, damage:-0.1, fire:0.82, speed:288, dashCd:0.8,  dashDamage:0.8, crit:0.05, specialGain:1.1},
  knuckles: {name:'Knuckles', hp:8, damage:0.4,  fire:1.18, speed:272, dashCd:1.15, dashDamage:1.7, crit:0,    specialGain:0.9},
  shadow:   {name:'Shadow',   hp:5, damage:0.2,  fire:0.95, speed:316, dashCd:0.9,  dashDamage:1.1, crit:0.12, specialGain:1.35},
};
const DIFFICULTIES = {
  normal:{name:'Normal', enemyHp:1,    enemySpeed:1,    eliteChance:0.03, dropMult:1},
  hard:  {name:'Hard',   enemyHp:1.35, enemySpeed:1.12, eliteChance:0.05, dropMult:0.8},
};
const ROOM_TYPES = ['start','normal','boss','treasure','shop','challenge','devil','arcade'];
const BOSS_PATTERNS = ['charge','spiral','wall'];
function dailySeed(date){
  const d = date instanceof Date ? date : (date ? new Date(date) : new Date());
  const n = d.getFullYear()*10000 + (d.getMonth()+1)*100 + d.getDate();
  let h = (n ^ 0x9E3779B9) >>> 0;
  h = Math.imul(h ^ (h>>>16), 0x45d9f3b) >>> 0;
  h = Math.imul(h ^ (h>>>16), 0x45d9f3b) >>> 0;
  return (h ^ (h>>>16)) >>> 0;
}
const CHAPTERS = ['GREEN SHATTER','CLOCKWORK RUIN','THE VOID EGG'];
const BOSSES = ['CRACKED GOLEM','GEAR SERPENT','VOID WARDEN',
  'CLOCKWORK HYDRA','RAZOR LANTERN','THE GEAR SAINT',
  'NULL SERAPH','SHADOW HEDGEHOG','EGG ABYSS CORE'];
const dist = (a,b) => Math.hypot(a.x-b.x, a.y-b.y);
const norm = v => { const l = Math.hypot(v.x,v.y); return l ? {x:v.x/l,y:v.y/l} : {x:0,y:0}; };
const key = p => p.x + ',' + p.y;

class Game {
  // opts: {character:'sonic'|'tails'|'knuckles'|'shadow',
  //        difficulty:'normal'|'hard', daily:bool, date:Date|string}
  constructor(seed = 1, chapter = 1, opts = {}) {
    if (chapter && typeof chapter === 'object') { opts = chapter; chapter = opts.chapter || 1; }
    opts = opts || {};
    this.character = CHARACTERS[opts.character] ? opts.character : 'sonic';
    this.char = CHARACTERS[this.character];
    this.difficulty = DIFFICULTIES[opts.difficulty] ? opts.difficulty : 'normal';
    this.diff = DIFFICULTIES[this.difficulty];
    this.daily = !!opts.daily;
    this.seed = this.daily ? dailySeed(opts.date) : seed;
    this.chapter = chapter; this.floor = (chapter-1)*3+1;
    this.hp = this.char.hp; this.maxHp = this.char.hp; this.rings = 0; this.keys = 1; this.bombs = 1;
    this.items = []; this.mode = 'playing'; this.time = 0; this.events = [];
    this.stats = { kills:0, damageTaken:0, roomsCleared:0, shots:0, hits:0, deaths:0, itemsTaken:0,
      crits:0, chainHits:0, specialsUsed:0, elitesKilled:0, gambles:0, devilDeals:0, rerolls:0, barrelsBlown:0 };
    this.shotCount = 0; this.dashHitSet = new Set();
    this.specialMeter = 0; this.specialMax = 100;
    this.regenTimer = 0; this.chaoTimer = 0.6; this.chao = null;
    this.springTime = 0; this.springCd = 0; this.springVel = {x:0,y:0};
    this.wave = 0; this.bossName = null; this.bossPattern = null;
    this.beginFloor();
  }
  count(id){ return this.items.filter(i=>i===id).length; }
  get damage(){ return Math.max(0.3, 1 + this.char.damage + 0.45*this.count('power') + 0.35*this.count('big')
    + 2*this.count('glass') + 0.55*this.count('sniper')); }
  get fireInterval(){ return Math.max(0.09, (0.28 - 0.045*this.count('rapid')) * this.char.fire); }
  get moveSpeed(){ return this.char.speed + 35*this.count('speed'); }
  get projectileCount(){ return 1 + this.count('twin'); }
  get luck(){ return (0.12 + 0.10*this.count('luck')) * this.diff.dropMult; }
  get critChance(){ return Math.min(0.75, this.char.crit + 0.18*this.count('crit')); }
  get specialReady(){ return this.specialMeter >= this.specialMax; }
  gainSpecial(n){ this.specialMeter = Math.min(this.specialMax,
    this.specialMeter + n * this.char.specialGain * Math.min(2.2, 1 + 0.5*this.count('supercharge'))); }
  log(type, msg){ this.events.push({t:+this.time.toFixed(2), type, msg}); }

  beginFloor(){
    const rng = RNG((this.seed ^ (this.floor * 2654435761)) >>> 0);
    this.rooms = new Map([[ '0,0', 'start' ]]);
    let frontier = [{x:0,y:0}];
    const target = 11 + this.floor;
    let guard = 0;
    while (this.rooms.size < target && guard++ < 5000) {
      const base = rng.pick(frontier); if (!base) break;
      const d = [[1,0],[-1,0],[0,1],[0,-1]][rng.int(4)];
      const next = {x:base.x+d[0], y:base.y+d[1]};
      if (!this.rooms.has(key(next))) {
        const nb = [[1,0],[-1,0],[0,1],[0,-1]].filter(([dx,dy])=>this.rooms.has(key({x:next.x+dx,y:next.y+dy}))).length;
        if (nb <= 1 || rng.chance(0.25)) { this.rooms.set(key(next),'normal'); frontier.push(next); }
      }
      if (rng.chance(0.2)) frontier = frontier.filter(p=>p!==base);
      if (!frontier.length) frontier = [...this.rooms.keys()].map(k=>{const [x,y]=k.split(',').map(Number);return{x,y};});
    }
    const sorted = [...this.rooms.keys()].filter(k=>k!=='0,0')
      .map(k=>{const [x,y]=k.split(',').map(Number);return{x,y,m:Math.abs(x)+Math.abs(y)};})
      .sort((a,b)=>b.m-a.m);
    if (sorted[0]) this.rooms.set(key(sorted[0]),'boss');
    const rest = sorted.slice(1);
    // treasure/shop prefer dead ends (Isaac-style), fall back to any
    const dead = rest.filter(p=>[[1,0],[-1,0],[0,1],[0,-1]].filter(([dx,dy])=>this.rooms.has(key({x:p.x+dx,y:p.y+dy}))).length===1);
    const pool = (dead.length>=2?dead:rest);
    const used = new Set();
    const claimRoom = (type, preferDead) => {
      const src = preferDead ? [...dead, ...rest] : rest;
      const cand = src.find(p=>!used.has(key(p)) && this.rooms.get(key(p))==='normal');
      if (cand) { this.rooms.set(key(cand),type); used.add(key(cand)); }
      return cand;
    };
    claimRoom('treasure', true);
    claimRoom('shop', true);
    claimRoom('challenge', false);
    claimRoom('devil', true);
    claimRoom('arcade', true);
    // secret room: empty cell touching >=3 rooms, bombable wall (bonus rings/item)
    this.secret = null;
    const cells = new Map();
    for (const k of this.rooms.keys()){ const [x,y]=k.split(',').map(Number);
      for (const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){ const c={x:x+dx,y:y+dy};
        if(!this.rooms.has(key(c))) cells.set(key(c),(cells.get(key(c))||0)+1); } }
    for (const [k,n] of cells) if (n>=3){ const [x,y]=k.split(',').map(Number); this.secret={x,y}; break; }
    this.current = {x:0,y:0}; this.cleared = new Set(['0,0']); this.visited = new Set(['0,0']);
    this.unlocked = new Set(); this.claimed = new Set();
    this.shopStock = new Map(); this.rerollCounts = {}; this.wave = 0;
    this.player = { x: W/2, y: H/2, vx:0, vy:0 };
    this.shootCd=0; this.invuln=0; this.dashCd=0; this.dashTime=0;
    this.shieldReady = true; this.shieldTimer = 0; this.shopGrace = 0;
    this.loadRoom({x:0,y:0});
    this.log('floor', `Chapter ${this.chapter} floor ${this.floor}: ${this.rooms.size} rooms${this.secret?' + secret':''}`);
  }
  roomSeed(p){ return (this.seed ^ (p.x*73856093) ^ (p.y*19349663) ^ (this.floor*83492791)) >>> 0; }
  loadRoom(pos){
    // persist unsold shop stock (incl. reroll price) across visits
    if (this.pickups && this.current && this.rooms.get(key(this.current))==='shop')
      this.shopStock.set(key(this.current),
        this.pickups.filter(p=>p.kind.startsWith('shop')).map(p=>({...p})));
    this.current = pos; this.visited.add(key(pos)); this.wave = 0;
    this.enemies=[]; this.projectiles=[]; this.pickups=[]; this.obstacles=[]; this.portal=null;
    this.shopGrace = 0.7; // FIX: no instant auto-buy on entry
    const rng = RNG(this.roomSeed(pos));
    const type = this.rooms.get(key(pos)) || 'normal';
    if (type==='normal'||type==='boss'||type==='challenge'){
      const n = type==='boss'?2:rng.range(2,5);
      for(let i=0;i<n;i++){
        const p={x:rng.range(ROOM.x+130,ROOM.maxX-130), y:rng.range(ROOM.y+100,ROOM.maxY-100)};
        // FIX: keep crates out of door corridors / entry points
        if (Math.abs(p.y-ROOM.midY)<95 && (p.x<ROOM.x+340||p.x>ROOM.maxX-340)) continue;
        if (Math.abs(p.x-ROOM.midX)<95 && (p.y<ROOM.y+260||p.y>ROOM.maxY-260)) continue;
        if (this.obstacles.some(o=>Math.hypot(o.x+37-p.x,o.y+37-p.y)<125)) continue; // no overlapping crates
        if (dist(p,this.player)<170) continue;
        const roll = rng.double();
        const kind = roll<0.18 ? 'barrel' : roll<0.38 ? 'rock' : 'crate';
        this.obstacles.push({kind,x:p.x-37,y:p.y-37,w:74,h:74,
          hp:kind==='barrel'?1:kind==='rock'?9999:(rng.chance(0.5)?3:9999)});
      }
      // floor hazards / springs: non-blocking kinds, kept out of door corridors
      const hazards = type==='boss' ? ['spring'] :
        [...Array(rng.range(0,2)).fill('spikes'),
         ...(this.floor>=2&&rng.chance(0.6)?['lava']:[]),
         ...(rng.chance(0.55)?['spring']:[]),
         ...(rng.chance(0.4)?['barrel']:[])];
      for (const kind of hazards) {
        for (let tries=0;tries<24;tries++){
          const p={x:rng.range(ROOM.x+120,ROOM.maxX-120), y:rng.range(ROOM.y+95,ROOM.maxY-95)};
          if (Math.abs(p.y-ROOM.midY)<90 && (p.x<ROOM.x+330||p.x>ROOM.maxX-330)) continue;
          if (Math.abs(p.x-ROOM.midX)<90 && (p.y<ROOM.y+250||p.y>ROOM.maxY-250)) continue;
          if (dist(p,this.player)<190 || dist(p,{x:W/2,y:H/2})<120) continue;
          if (this.obstacles.some(o=>Math.hypot(o.x+o.w/2-p.x,o.y+o.h/2-p.y)<130)) continue;
          const sz = kind==='lava'?110:kind==='spikes'?92:64;
          this.obstacles.push({kind,x:p.x-sz/2,y:p.y-sz/2,w:sz,h:sz,hp:kind==='barrel'?1:9999});
          break;
        }
      }
    }
    if (!this.cleared.has(key(pos))){
      if (type==='normal'){
        const count = Math.min(3+this.floor+rng.int(3),9);
        for(let i=0;i<count;i++) this.spawnEnemy(this.pickKind(rng), rng);
      } else if (type==='boss') this.spawnBoss();
      else if (type==='challenge'){
        this.wave = 1;
        const count = Math.min(3+this.floor+rng.int(2),8);
        for(let i=0;i<count;i++) this.spawnEnemy(this.pickKind(rng), rng);
        this.log('challenge','wave 1');
      } else if (type==='treasure' && !this.claimed.has(key(pos))){
        // choice of two: taking one removes the other
        const a = ITEMS[rng.int(ITEMS.length)];
        let b = ITEMS[rng.int(ITEMS.length)]; if (b.id===a.id) b = ITEMS[(ITEMS.indexOf(a)+7)%ITEMS.length];
        this.pickups.push({kind:'item',itemID:a.id,price:0,choice:true,x:W/2-150,y:H/2+40});
        this.pickups.push({kind:'item',itemID:b.id,price:0,choice:true,x:W/2+150,y:H/2+40});
      } else if (type==='devil' && !this.claimed.has(key(pos))){
        const item = ITEMS[rng.int(ITEMS.length)];
        this.pickups.push({kind:'devilItem',itemID:item.id,price:0,hpCost:2,x:W/2,y:H/2+40});
      } else if (type==='arcade'){
        this.pickups.push({kind:'arcadeSlot',price:5,x:W/2,y:H/2+40});
      } else if (type==='shop'){
        const saved = this.shopStock.get(key(pos));
        if (saved) this.pickups.push(...saved.map(p=>({...p})));
        else {
          const pool=[...ITEMS].sort(()=>rng.double()-0.5);
          for(let i=0;i<3;i++) this.pickups.push({kind:'shopItem',itemID:pool[i].id,price:pool[i].price,x:W/2-220+i*220,y:H/2+20});
          this.pickups.push({kind:'shopHeart',price:5,x:W/2-220,y:H/2-130});
          this.pickups.push({kind:'shopKey',price:5,x:W/2,y:H/2-130});
          this.pickups.push({kind:'shopBomb',price:5,x:W/2+220,y:H/2-130});
          this.pickups.push({kind:'shopReroll',price:3,x:W/2,y:H/2+170});
        }
      }
    }
    if (type==='boss' && this.cleared.has(key(pos))) this.portal={x:W/2,y:H/2};
    this.log('room', `enter ${type} ${key(pos)} enemies=${this.enemies.length}`);
  }
  pickKind(rng){
    const r=rng.double(), f=this.floor;
    if (f>=7 && r<0.05) return 'warden';
    if (f>=6 && r<0.10) return 'spawner';
    if (f>=5 && r<0.15) return 'phantom';
    if (f>=4 && r<0.20) return 'tank';
    if (f>=4 && r<0.25) return 'triad';
    if (f>=3 && r<0.30) return 'sniper';
    if (f>=3 && r<0.35) return 'turret';
    if (f>=2 && r<0.40) return 'lancer';
    if (f>=2 && r<0.45) return 'weaver';
    if (f>=5 && r<0.49) return 'bomber';
    if (f>=6 && r<0.53) return 'healer';
    if (r<0.70) return 'chaser';
    if (r<0.82) return 'shooter';
    if (r<0.92) return 'dasher';
    if (r<0.97) return 'splitter';
    return 'orbiter';
  }
  spawnPos(rng){
    for(let i=0;i<30;i++){
      const p={x:rng.range(ROOM.x+90,ROOM.maxX-90),y:rng.range(ROOM.y+80,ROOM.maxY-80)};
      if (dist(p,this.player)>240 && !this.obstacles.some(o=>p.x>o.x-40&&p.x<o.x+o.w+40&&p.y>o.y-40&&p.y<o.y+o.h+40)) return p;
    }
    return {x:ROOM.x+120,y:ROOM.maxY-120};
  }
  spawnEnemy(kind,rng,at,opts={}){
    const scale=(1+0.16*(this.floor-1))*this.diff.enemyHp;
    const [hp,r,speed]=ENEMY_STATS[kind]||[3,28,100];
    const p=at||this.spawnPos(rng);
    const elite = opts.elite!==undefined ? opts.elite :
      (!at && this.floor>=2 && kind!=='mini' && rng && rng.chance(this.diff.eliteChance));
    const ehp = hp*scale*(elite?2.3:1);
    const e={kind,x:p.x,y:p.y,hp:ehp,maxHp:ehp,r:Math.round(r*(elite?1.28:1)),
      speed:(speed+this.floor*4)*this.diff.enemySpeed*(elite?0.94:1),
      timer:0,shootTimer:0.8+Math.random(),vx:0,vy:0,flash:0,summoned:0,id:Math.random(),
      elite:!!elite,slowTimer:0,burnTimer:0,burnDps:0,phaseTimer:0,state:0,stateTimer:0,orbitCd:0};
    this.enemies.push(e);
    if (elite) this.log('elite',kind+' elite hp='+ehp.toFixed(0));
    return e;
  }
  spawnBoss(){
    const hp=(38+22*(this.chapter-1))*(1+0.10*((this.floor-1)%3))*this.diff.enemyHp;
    this.bossName = BOSSES[Math.min(8,this.floor-1)];
    this.bossPattern = BOSS_PATTERNS[(this.floor-1)%3];
    this.enemies.push({kind:'boss',name:this.bossName,pattern:this.bossPattern,
      x:W/2,y:H/2+130,hp,maxHp:hp,r:72,speed:72*this.diff.enemySpeed,timer:0,shootTimer:1.4,
      vx:0,vy:0,flash:0,summoned:0,id:Math.random(),elite:false,
      slowTimer:0,burnTimer:0,burnDps:0,phaseTimer:0,state:0,stateTimer:2.4,orbitCd:0});
    this.log('boss', this.bossName+' ['+this.bossPattern+'] hp='+hp.toFixed(0));
  }
  doorsOpen(){ return this.enemies.length===0; }
  hurtPlayer(){
    if (this.invuln>0||this.mode!=='playing') return;
    if (this.count('armor')>0 && Math.random()<Math.min(0.6,0.22*this.count('armor'))){
      this.invuln=0.6; this.log('armor','shrugged off hit'); return;
    }
    if (this.count('shield')>0 && this.shieldReady){
      this.shieldReady=false; this.shieldTimer=18; this.invuln=1.2; this.log('shield','blocked'); return;
    }
    this.hp--; this.invuln=1.1; this.stats.damageTaken++; this.gainSpecial(10);
    this.log('hurt',`hp=${this.hp}/${this.maxHp}`);
    if (this.hp<=0){ this.mode='gameOver'; this.stats.deaths++; this.log('death',`floor ${this.floor}`); }
  }
  gainItem(id){
    this.items.push(id); this.stats.itemsTaken++;
    if(id==='heart'){this.maxHp+=2;this.hp=Math.min(this.maxHp,this.hp+2);}
    if(id==='glass'){this.maxHp=Math.max(2,this.maxHp-2);this.hp=Math.min(this.hp,this.maxHp);}
    if(id==='shield') this.shieldReady=true;
    if(id==='bombbag') this.bombs+=3;
    if(id==='keyring') this.keys+=2;
    if(id==='supercharge') this.gainSpecial(40);
    if(id==='chao') this.chaoTimer=Math.min(this.chaoTimer,0.4);
    this.log('item',id);
  }
  doDash(){
    if(this.dashCd>0||this.mode!=='playing')return;
    this.dashTime=0.22+0.06*this.count('boots');
    this.dashCd=Math.max(0.4,(1.15-0.25*this.count('dash'))*this.char.dashCd);
    this.invuln=Math.max(this.invuln,0.28);
    this.dashHitSet.clear(); // FIX: dash hits each enemy once, not per-frame
  }
  explodeBarrel(o){
    if(!this.obstacles.includes(o))return;
    this.obstacles=this.obstacles.filter(x=>x!==o);
    this.stats.barrelsBlown++;
    const c={x:o.x+o.w/2,y:o.y+o.h/2};
    this.log('barrel','explosion');
    for(const e of [...this.enemies]) if(dist(e,c)<165)
      this.damageEnemy(e,5,norm({x:e.x-c.x,y:e.y-c.y}),{source:'barrel'});
    if(dist(this.player,c)<100&&this.dashTime<=0)this.hurtPlayer();
    for(const b of this.obstacles.filter(x=>x.kind==='barrel'&&dist({x:x.x+x.w/2,y:x.y+x.h/2},c)<165))
      this.explodeBarrel(b);
  }
  doSpecial(){
    if(!this.specialReady||this.mode!=='playing')return false;
    this.specialMeter=0; this.stats.specialsUsed++;
    const dmg=7+3*this.count('supercharge')+this.damage;
    this.invuln=Math.max(this.invuln,1);
    this.projectiles=this.projectiles.filter(p=>p.friendly);
    for(const e of [...this.enemies])
      this.damageEnemy(e,dmg,norm({x:e.x-this.player.x,y:e.y-this.player.y}),{source:'special'});
    for(const b of this.obstacles.filter(o=>o.kind==='barrel')) this.explodeBarrel(b);
    this.log('special','chaos blast dmg='+dmg.toFixed(1));
    this.cleanupDead();
    this.specialMeter=0; // blast kills don't refund the meter
    return true;
  }
  doBomb(){
    if(this.bombs<=0||this.mode!=='playing')return;
    this.bombs--;
    const radius=210+45*this.count('bombbag'), dmg=6+2*this.count('bombbag');
    for(const e of [...this.enemies]) if(dist(e,this.player)<radius) this.damageEnemy(e,dmg,norm({x:e.x-this.player.x,y:e.y-this.player.y}),{source:'bomb'});
    for(const b of this.obstacles.filter(o=>o.kind==='barrel'&&dist({x:o.x+o.w/2,y:o.y+o.h/2},this.player)<radius))
      this.explodeBarrel(b);
    this.obstacles=this.obstacles.filter(o=>!((o.kind==='crate'||!o.kind)&&o.hp<9000&&dist({x:o.x+37,y:o.y+37},this.player)<radius));
    // secret wall: bomb near wall facing secret cell
    if(this.secret && !this.rooms.has(key(this.secret))){
      const dx=this.secret.x-this.current.x, dy=this.secret.y-this.current.y;
      if(Math.abs(dx)+Math.abs(dy)===1){
        const nearWall = dx===1?this.player.x>ROOM.maxX-160:dx===-1?this.player.x<ROOM.x+160:dy===1?this.player.y>ROOM.maxY-160:this.player.y<ROOM.y+160;
        if(nearWall){ this.rooms.set(key(this.secret),'treasure'); this.log('secret','opened secret room'); }
      }
    }
    this.cleanupDead();
  }
  shoot(dir){
    this.shotCount++;
    let n=this.projectileCount;
    if(this.count('echo')>0 && this.shotCount%5===0) n+=2;
    const base=Math.atan2(dir.y,dir.x);
    for(let i=0;i<n;i++){
      const a=base+(i-(n-1)/2)*0.13, d={x:Math.cos(a),y:Math.sin(a)};
      const spd=720+160*this.count('sniper');
      this.projectiles.push({x:this.player.x+d.x*34,y:this.player.y+d.y*34,vx:d.x*spd,vy:d.y*spd,
        friendly:true,damage:this.damage,pierce:this.count('pierce')>0||this.count('sniper')>=2,
        life:1.6+0.7*this.count('sniper'),hit:new Set(),bounces:this.count('bounce'),source:'player'});
      this.stats.shots++;
    }
  }
  enemyShoot(from,dir,speed=300){
    const d=norm(dir);
    this.projectiles.push({x:from.x,y:from.y,vx:d.x*speed,vy:d.y*speed,friendly:false,damage:1,pierce:false,life:3,hit:new Set(),bounces:0});
  }
  damageEnemy(e,amount,knock,opts={}){
    if(e.kind==='phantom'&&e.phaseTimer>0&&opts.source!=='special'&&opts.source!=='bomb')return 0;
    let dmg=amount;
    if(e.kind==='warden'&&!opts.crit&&opts.source!=='special')dmg*=0.55;
    if(opts.crit){dmg*=2.2;this.stats.crits++;}
    e.hp-=dmg; e.flash=0.08;
    if(opts.frost)e.slowTimer=Math.max(e.slowTimer,1.6);
    if(opts.burn){e.burnTimer=Math.max(e.burnTimer,3);e.burnDps=Math.max(e.burnDps,opts.burn);}
    if(opts.chain&&this.count('chain')>0){
      const others=this.enemies.filter(o=>o!==e&&o.hp>0&&dist(o,e)<190)
        .sort((a,b)=>dist(a,e)-dist(b,e)).slice(0,this.count('chain'));
      for(const o of others){this.stats.chainHits++;
        this.damageEnemy(o,amount*0.5,norm({x:o.x-e.x,y:o.y-e.y}),{source:'chain'});}
    }
    if(e.kind!=='boss'&&e.kind!=='tank'&&e.kind!=='turret'&&e.kind!=='warden'){ e.x+=knock.x*16; e.y+=knock.y*16; }
    return dmg;
  }
  cleanupDead(){
    const dead=this.enemies.filter(e=>e.hp<=0);
    for(const e of dead){
      this.stats.kills++; this.gainSpecial(e.kind==='boss'?35:e.elite?10:2.2);
      if(e.elite){ this.stats.elitesKilled++;
        for(let i=0;i<3;i++)this.pickups.push({kind:'ring',price:0,x:e.x+(i-1)*44,y:e.y});
        if(Math.random()<0.12)this.pickups.push({kind:'item',itemID:ITEMS[Math.floor(Math.random()*ITEMS.length)].id,price:0,x:e.x,y:e.y+60});
        else this.pickups.push({kind:['heart','key','bomb'][Math.floor(Math.random()*3)],price:0,x:e.x,y:e.y+60});
        this.log('elite','elite '+e.kind+' down, bonus drop');
      }
      if(e.kind==='splitter'){ const rng=RNG((Math.random()*1e9)>>>0);
        for(let i=0;i<2;i++) this.spawnEnemy('mini',rng,{x:e.x+(Math.random()*70-35),y:e.y+(Math.random()*70-35)}); }
      if(e.kind==='bomber' && dist(e,this.player)<120) this.hurtPlayer();
      if(this.count('vamp')>0 && Math.random()<0.08 && this.hp<this.maxHp){ this.hp++; this.log('vamp','healed'); }
      if(e.kind!=='boss' && Math.random()<this.luck)
        this.pickups.push({kind:['ring','ring','heart','key','bomb'][Math.floor(Math.random()*5)],price:0,x:e.x,y:e.y});
    }
    this.enemies=this.enemies.filter(e=>e.hp>0);
    const type=this.rooms.get(key(this.current));
    if(this.enemies.length===0 && type==='challenge' && this.wave===1 && !this.cleared.has(key(this.current))){
      this.wave=2;
      const rng=RNG((this.roomSeed(this.current)^0x51ab)>>>0);
      const count=Math.min(4+this.floor+rng.int(2),9);
      for(let i=0;i<count;i++)this.spawnEnemy(this.pickKind(rng),rng);
      this.log('challenge','wave 2 ('+count+')');
      return;
    }
    if(this.enemies.length===0 && !this.cleared.has(key(this.current)) && (type==='normal'||type==='boss'||type==='challenge')){
      this.cleared.add(key(this.current)); this.stats.roomsCleared++;
      this.dropRewards(type==='boss', type==='challenge');
      if(type==='boss') this.portal={x:W/2,y:H/2};
      this.log('clear',`${type} room cleared`);
      // FIX: do NOT reload room (was resetting crates/pickups); doors just open
    }
  }
  dropRewards(boss,challenge){
    const c={x:W/2,y:H/2}, n=boss?6:challenge?5:1+Math.floor(Math.random()*3);
    for(let i=0;i<n;i++){const a=i/Math.max(1,n)*Math.PI*2;
      this.pickups.push({kind:'ring',price:0,x:c.x+Math.cos(a)*70,y:c.y+Math.sin(a)*55});}
    if(boss){
      this.pickups.push({kind:'item',itemID:ITEMS[Math.floor(Math.random()*ITEMS.length)].id,price:0,x:c.x,y:c.y+120});
      this.pickups.push({kind:'heart',price:0,x:c.x-130,y:c.y});
      this.pickups.push({kind:'key',price:0,x:c.x+130,y:c.y});
    } else if(challenge){
      this.pickups.push({kind:'item',itemID:ITEMS[Math.floor(Math.random()*ITEMS.length)].id,price:0,x:c.x,y:c.y+110});
      this.pickups.push({kind:'heart',price:0,x:c.x,y:c.y});
    } else if(Math.random()<0.30)
      this.pickups.push({kind:['heart','key','bomb'][Math.floor(Math.random()*3)],price:0,x:c.x,y:c.y});
  }
  // input: {move:{x,y}, shoot:{x,y}, dash:bool, bomb:bool, special:bool}
  step(dt,input){
    if(this.mode!=='playing')return;
    this.time+=dt;
    this.shootCd-=dt; this.invuln-=dt; this.dashCd-=dt; this.shopGrace-=dt;
    if(this.shieldTimer>0){this.shieldTimer-=dt; if(this.shieldTimer<=0)this.shieldReady=true;}
    if(input.dash)this.doDash();
    if(input.bomb)this.doBomb();
    if(input.special)this.doSpecial();
    if(this.count('regen')>0&&this.hp<this.maxHp){
      this.regenTimer+=dt*this.count('regen');
      if(this.regenTimer>=22){this.regenTimer=0;this.hp++;this.log('regen','healed');}
    }
    // chao familiar: orbits the player, periodically shoots the nearest enemy
    if(this.count('chao')>0){
      const a=this.time*2.4;
      this.chao={x:this.player.x+Math.cos(a)*72,y:this.player.y+Math.sin(a)*72};
      this.chaoTimer-=dt;
      if(this.chaoTimer<=0&&this.enemies.length){
        const t=this.enemies.filter(e=>!(e.kind==='phantom'&&e.phaseTimer>0))
          .sort((x,y)=>dist(x,this.chao)-dist(y,this.chao))[0];
        if(t&&dist(t,this.chao)<560){
          const d=norm({x:t.x-this.chao.x,y:t.y-this.chao.y});
          this.projectiles.push({x:this.chao.x,y:this.chao.y,vx:d.x*620,vy:d.y*620,friendly:true,
            damage:0.65+0.35*(this.count('chao')-1)+this.damage*0.25,pierce:false,life:1.3,
            hit:new Set(),bounces:0,source:'chao'}); this.stats.shots++;
          this.chaoTimer=1.15;
        } else this.chaoTimer=0.25;
      }
    } else this.chao=null;
    const move=input.move||{x:0,y:0};
    const inLava=this.obstacles.some(o=>o.kind==='lava'&&
      this.player.x>o.x&&this.player.x<o.x+o.w&&this.player.y>o.y&&this.player.y<o.y+o.h);
    const speed=(this.dashTime>0?this.moveSpeed*2.7:this.moveSpeed)*(inLava&&this.dashTime<=0?0.55:1);
    if(this.dashTime>0)this.dashTime-=dt;
    this.springCd=Math.max(0,(this.springCd||0)-dt);
    if(this.springTime>0){
      this.springTime-=dt;
      this.movePlayer({x:this.springVel.x*dt,y:this.springVel.y*dt});
    } else if(Math.hypot(move.x,move.y)>0.12){
      const d=norm(move), m=Math.min(1,Math.hypot(move.x,move.y));
      this.movePlayer({x:d.x*speed*dt*m,y:d.y*speed*dt*m});
    }
    // floor hazards + springs (non-blocking obstacle kinds)
    for(const o of this.obstacles){
      if(!(this.player.x>o.x+8&&this.player.x<o.x+o.w-8&&this.player.y>o.y+8&&this.player.y<o.y+o.h-8))continue;
      if((o.kind==='spikes'||o.kind==='lava')&&this.dashTime<=0&&this.springTime<=0)this.hurtPlayer();
      else if(o.kind==='spring'&&this.springCd<=0){
        const c={x:o.x+o.w/2,y:o.y+o.h/2};
        const d=Math.hypot(move.x,move.y)>0.12?norm(move):norm({x:this.player.x-c.x,y:this.player.y-c.y});
        const dir=(d.x||d.y)?d:{x:0,y:1};
        this.springVel={x:dir.x*820,y:dir.y*820}; this.springTime=0.34; this.springCd=0.8;
        this.invuln=Math.max(this.invuln,0.45); this.log('spring','launched');
      }
    }
    const shoot=input.shoot||{x:0,y:0};
    if(Math.hypot(shoot.x,shoot.y)>0.25 && this.shootCd<=0){ this.shoot(norm(shoot)); this.shootCd=this.fireInterval; }
    // orbit guards
    if(this.count('orbit')>0){
      for(const e of this.enemies){
        for(let i=0;i<2;i++){ const a=this.time*3.2+i*Math.PI;
          const o={x:this.player.x+Math.cos(a)*95,y:this.player.y+Math.sin(a)*95};
          if(dist(o,e)<e.r+20 && !e.orbitCd){ this.damageEnemy(e,1.2,norm({x:e.x-this.player.x,y:e.y-this.player.y})); e.orbitCd=0.5; } }
        if(e.orbitCd)e.orbitCd-=dt;
      }
    }
    this.updateEnemies(dt);
    this.updateProjectiles(dt);
    this.updatePickups(dt);
    this.checkDoors();
    if(this.portal && dist(this.player,this.portal)<62) this.nextFloor();
  }
  movePlayer(delta){
    const r=24, open=this.doorsOpen();
    let p={x:this.player.x+delta.x,y:this.player.y+delta.y};
    p.x=Math.max(ROOM.x+r,Math.min(ROOM.maxX-r,p.x));
    p.y=Math.max(ROOM.y+r,Math.min(ROOM.maxY-r,p.y));
    if(open && Math.abs(p.y-ROOM.midY)<48){
      if(delta.x>0&&this.rooms.has(key({x:this.current.x+1,y:this.current.y}))&&this.player.x>ROOM.maxX-r-4)p.x=this.player.x+delta.x;
      if(delta.x<0&&this.rooms.has(key({x:this.current.x-1,y:this.current.y}))&&this.player.x<ROOM.x+r+4)p.x=this.player.x+delta.x;
    }
    if(open && Math.abs(p.x-ROOM.midX)<48){
      if(delta.y>0&&this.rooms.has(key({x:this.current.x,y:this.current.y+1}))&&this.player.y>ROOM.maxY-r-4)p.y=this.player.y+delta.y;
      if(delta.y<0&&this.rooms.has(key({x:this.current.x,y:this.current.y-1}))&&this.player.y<ROOM.y+r+4)p.y=this.player.y+delta.y;
    }
    for(const o of this.obstacles){
      if(o.kind&&o.kind!=='crate'&&o.kind!=='rock')continue;
      const ex={x:o.x+r-6,y:o.y+r-6,w:o.w-2*(r-6),h:o.h-2*(r-6)};
      // expanded-rect push-out (mirror Swift insetBy(-r+6))
      const b={minX:o.x-(r-6),maxX:o.x+o.w+(r-6),minY:o.y-(r-6),maxY:o.y+o.h+(r-6)};
      if(p.x>b.minX&&p.x<b.maxX&&p.y>b.minY&&p.y<b.maxY){
        const opts=[[Math.abs(p.x-b.minX),'x',b.minX],[Math.abs(p.x-b.maxX),'x',b.maxX],
                    [Math.abs(p.y-b.minY),'y',b.minY],[Math.abs(p.y-b.maxY),'y',b.maxY]].sort((a,b2)=>a[0]-b2[0]);
        p[opts[0][1]]=opts[0][2];
      }
    }
    this.player.x=p.x; this.player.y=p.y;
  }
  checkDoors(){
    if(!this.doorsOpen())return;
    let target=null,entry=null;
    if(this.player.x>ROOM.maxX+8){target={x:this.current.x+1,y:this.current.y};entry={x:ROOM.x+55,y:ROOM.midY};}
    else if(this.player.x<ROOM.x-8){target={x:this.current.x-1,y:this.current.y};entry={x:ROOM.maxX-55,y:ROOM.midY};}
    else if(this.player.y>ROOM.maxY+8){target={x:this.current.x,y:this.current.y+1};entry={x:ROOM.midX,y:ROOM.y+55};}
    else if(this.player.y<ROOM.y-8){target={x:this.current.x,y:this.current.y-1};entry={x:ROOM.midX,y:ROOM.maxY-55};}
    if(!target||!this.rooms.has(key(target)))return;
    if(this.rooms.get(key(target))==='treasure'&&!this.unlocked.has(key(target))){
      if(this.count('keyring')>0){this.unlocked.add(key(target));this.log('key','keyring: treasure opened free');}
      else if(this.keys>0){this.keys--;this.unlocked.add(key(target));this.log('key','treasure unlocked');}
      else{ this.player.x=Math.min(Math.max(this.player.x,ROOM.x+40),ROOM.maxX-40);
            this.player.y=Math.min(Math.max(this.player.y,ROOM.y+40),ROOM.maxY-40);
            this.log('locked','no key'); return; }
    }
    this.player.x=entry.x; this.player.y=entry.y;
    this.loadRoom(target);
  }
  nextFloor(){
    this.portal=null;
    if(this.floor%3===0){
      if(this.chapter===3){ this.mode='victory'; this.log('victory','reality restored'); return; }
      this.chapter++; this.floor++; this.hp=Math.min(this.maxHp,this.hp+2);
    } else { this.floor++; this.hp=Math.min(this.maxHp,this.hp+2); }
    this.beginFloor();
  }
  updateEnemies(dt){
    for(const e of [...this.enemies]){
      e.timer+=dt; e.shootTimer-=dt; if(e.flash>0)e.flash-=dt;
      if(e.slowTimer>0)e.slowTimer-=dt;
      if(e.phaseTimer>0)e.phaseTimer-=dt;
      if(e.burnTimer>0){e.burnTimer-=dt;e.hp-=e.burnDps*dt;if(e.hp<=0)continue;}
      const toP={x:this.player.x-e.x,y:this.player.y-e.y};
      const d=Math.max(1,Math.hypot(toP.x,toP.y)), dir=norm(toP);
      let vel={x:0,y:0};
      switch(e.kind){
        case 'chaser': case 'mini': case 'tank': case 'splitter': case 'bomber':
          vel={x:dir.x*e.speed,y:dir.y*e.speed}; break;
        case 'weaver': { const t={x:-dir.y,y:dir.x}, s=Math.sin(e.timer*6);
          vel={x:(dir.x+t.x*s*0.9)*e.speed,y:(dir.y+t.y*s*0.9)*e.speed}; break; }
        case 'healer': {
          vel=d<320?{x:-dir.x*e.speed,y:-dir.y*e.speed}:{x:dir.x*e.speed*0.6,y:dir.y*e.speed*0.6};
          if(e.shootTimer<=0){ e.shootTimer=2.2;
            for(const o of this.enemies) if(o!==e&&dist(o,e)<260) o.hp=Math.min(o.maxHp,o.hp+1.5); }
          break; }
        case 'turret':
          if(e.shootTimer<=0){ this.enemyShoot(e,dir,320); e.shootTimer=1.9; } break;
        case 'shooter':
          vel=d<300?{x:-dir.x*e.speed,y:-dir.y*e.speed}:d>430?{x:dir.x*e.speed,y:dir.y*e.speed}
             :{x:-dir.y*e.speed*0.6,y:dir.x*e.speed*0.6};
          if(e.shootTimer<=0){this.enemyShoot(e,dir);e.shootTimer=1.6+Math.random()*0.8;} break;
        case 'dasher': { const phase=e.timer%2.2;
          if(phase<1.3){vel={x:dir.x*e.speed*0.55,y:dir.y*e.speed*0.55};e.vx=dir.x;e.vy=dir.y;}
          else if(phase<1.55) vel={x:0,y:0};
          else vel={x:e.vx*430,y:e.vy*430}; break; }
        case 'orbiter': { const t={x:-dir.y,y:dir.x};
          vel={x:t.x*e.speed+dir.x*(d>280?55:-55),y:t.y*e.speed+dir.y*(d>280?55:-55)};
          if(e.shootTimer<=0){this.enemyShoot(e,dir,260);e.shootTimer=2.6;} break; }
        case 'sniper': {
          vel=d<430?{x:-dir.x*e.speed,y:-dir.y*e.speed}:d>580?{x:dir.x*e.speed,y:dir.y*e.speed}
             :{x:-dir.y*e.speed*0.45,y:dir.x*e.speed*0.45};
          e.state=e.shootTimer<0.5?1:0; // aiming tell
          if(e.state)vel={x:vel.x*0.25,y:vel.y*0.25};
          if(e.shootTimer<=0){this.enemyShoot(e,dir,640);e.shootTimer=2.7;}
          break; }
        case 'lancer': { const phase=e.timer%2.7;
          if(phase<1.45){vel={x:dir.x*e.speed,y:dir.y*e.speed};e.vx=dir.x;e.vy=dir.y;e.state=0;}
          else if(phase<1.9){vel={x:0,y:0};e.state=1;} // windup tell, dir locked
          else if(phase<2.45){vel={x:e.vx*540,y:e.vy*540};e.state=2;}
          else {vel={x:dir.x*e.speed*0.4,y:dir.y*e.speed*0.4};e.state=0;}
          break; }
        case 'spawner': {
          vel=d<330?{x:-dir.x*e.speed,y:-dir.y*e.speed}:d>460?{x:dir.x*e.speed,y:dir.y*e.speed}
             :{x:-dir.y*e.speed*0.5,y:dir.x*e.speed*0.5};
          if(e.shootTimer<=0){e.shootTimer=3.4;
            if(this.enemies.length<10){const rng=RNG((Math.random()*1e9)>>>0);
              this.spawnEnemy('mini',rng,{x:e.x+(Math.random()*90-45),y:e.y+(Math.random()*90-45)},{elite:false});
              e.summoned++;}}
          break; }
        case 'phantom': {
          const cyc=e.timer%3.6;
          if(cyc>2.75&&e.state===0){e.state=1;e.phaseTimer=0.85;}
          if(cyc<=2.75&&e.state===1){e.state=0;
            const a=Math.random()*Math.PI*2;
            e.x=Math.max(ROOM.x+e.r,Math.min(ROOM.maxX-e.r,this.player.x+Math.cos(a)*230));
            e.y=Math.max(ROOM.y+e.r,Math.min(ROOM.maxY-e.r,this.player.y+Math.sin(a)*230));}
          vel={x:dir.x*e.speed*(e.phaseTimer>0?1.25:1),y:dir.y*e.speed*(e.phaseTimer>0?1.25:1)};
          break; }
        case 'triad': {
          vel=d<290?{x:-dir.x*e.speed,y:-dir.y*e.speed}:d>420?{x:dir.x*e.speed,y:dir.y*e.speed}
             :{x:-dir.y*e.speed*0.55,y:dir.x*e.speed*0.55};
          if(e.shootTimer<=0){e.shootTimer=2.3;
            for(let i=-1;i<=1;i++){const a=Math.atan2(dir.y,dir.x)+i*0.3;
              this.enemyShoot(e,{x:Math.cos(a),y:Math.sin(a)},300);}}
          break; }
        case 'warden': {
          vel={x:dir.x*e.speed,y:dir.y*e.speed};
          if(e.shootTimer<=0){e.shootTimer=3.1;
            for(let i=0;i<8;i++){const a=i/8*Math.PI*2+e.timer*0.7;
              this.enemyShoot(e,{x:Math.cos(a),y:Math.sin(a)},240);}
            this.enemyShoot(e,dir,340);}
          break; }
        case 'boss': { const enraged=e.hp<e.maxHp*0.35;
          vel={x:dir.x*e.speed*(enraged?1.4:1),y:dir.y*e.speed*(enraged?1.4:1)};
          e.stateTimer-=dt;
          if(e.pattern==='charge'){
            if(e.state===0&&e.stateTimer<=0){e.state=1;e.stateTimer=0.55;e.vx=dir.x;e.vy=dir.y;}
            else if(e.state===1){vel={x:0,y:0};
              if(e.stateTimer<=0){e.state=2;e.stateTimer=0.62;}}
            else if(e.state===2){vel={x:e.vx*(enraged?640:560),y:e.vy*(enraged?640:560)};
              if(e.stateTimer<=0){e.state=0;e.stateTimer=enraged?1.9:2.6;
                for(let k=-1;k<=1;k++){const a=Math.atan2(dir.y,dir.x)+k*0.24;
                  this.enemyShoot(e,{x:Math.cos(a),y:Math.sin(a)},360);}}}
            else if(e.shootTimer<=0){this.enemyShoot(e,dir,390);e.shootTimer=enraged?1.1:1.5;}
          } else if(e.pattern==='spiral'){
            vel={x:(dir.x*0.7-dir.y*0.5)*e.speed,y:(dir.y*0.7+dir.x*0.5)*e.speed};
            if(e.shootTimer<=0){
              const arms=enraged?3:2;
              for(let k=0;k<arms;k++){const a=e.timer*2.5+k*Math.PI*2/arms;
                this.enemyShoot(e,{x:Math.cos(a),y:Math.sin(a)},enraged?285:250);}
              e.shootTimer=enraged?0.15:0.19;
            }
          } else { // wall: bullet wall with a gap, sweeping toward the player
            vel={x:(dir.x*0.55-dir.y*0.65)*e.speed,y:(dir.y*0.55+dir.x*0.65)*e.speed};
            if(e.shootTimer<=0){
              const gap=((e.summoned+Math.floor(e.timer/2.8))%5)-2; // gap slot -2..2
              const perp={x:-dir.y,y:dir.x};
              for(let k=-4;k<=4;k++){ if(k===gap)continue;
                const from={x:e.x+dir.x*50+perp.x*k*62,y:e.y+dir.y*50+perp.y*k*62};
                this.enemyShoot(from,dir,enraged?285:245); }
              this.enemyShoot(e,dir,380);
              e.shootTimer=enraged?2.2:2.8;
            }
          }
          const th=[0.75,0.5,0.25];
          if(e.summoned<th.length&&e.hp<e.maxHp*th[e.summoned]){
            e.summoned++; const rng=RNG((Math.random()*1e9)>>>0);
            for(let i=0;i<2;i++)this.spawnEnemy('chaser',rng,{x:e.x+(Math.random()*260-130),y:e.y+(Math.random()*200-100)});
            this.log('boss','summons');
          } break; }
        default: vel={x:dir.x*e.speed,y:dir.y*e.speed};
      }
      if(e.slowTimer>0){const f=e.kind==='boss'?0.8:0.52;vel.x*=f;vel.y*=f;}
      // separation so packs don't stack into one blob
      for(const o of this.enemies){ if(o!==e){ const dd=dist(e,o);
        if(dd>0&&dd<e.r+o.r){ vel.x+=(e.x-o.x)/dd*60; vel.y+=(e.y-o.y)/dd*60; } } }
      let p={x:e.x+vel.x*dt,y:e.y+vel.y*dt};
      p.x=Math.max(ROOM.x+e.r,Math.min(ROOM.maxX-e.r,p.x));
      p.y=Math.max(ROOM.y+e.r,Math.min(ROOM.maxY-e.r,p.y));
      // FIX: slide along crates instead of freezing forever
      for(const o of this.obstacles){
        if(o.kind&&o.kind!=='crate'&&o.kind!=='rock')continue;
        const b={minX:o.x-(e.r-8),maxX:o.x+o.w+(e.r-8),minY:o.y-(e.r-8),maxY:o.y+o.h+(e.r-8)};
        if(p.x>b.minX&&p.x<b.maxX&&p.y>b.minY&&p.y<b.maxY){
          const tryX={x:p.x,y:e.y}, tryY={x:e.x,y:p.y};
          const inB=q=>q.x>b.minX&&q.x<b.maxX&&q.y>b.minY&&q.y<b.maxY;
          if(!inB(tryX)) p=tryX; else if(!inB(tryY)) p=tryY;
          else p={x:e.x+(e.x<o.x+o.w/2?-1:1)*Math.max(60,e.speed)*dt,y:e.y}; // slide around, never pin
        }
      }
      e.x=p.x; e.y=p.y;
      if(d<e.r+24){
        if(this.dashTime<=0) this.hurtPlayer();
        else if(!this.dashHitSet.has(e.id)){ this.dashHitSet.add(e.id);
          this.damageEnemy(e,this.damage*(0.8+0.6*this.count('boots'))*this.char.dashDamage,{x:-dir.x,y:-dir.y},{source:'dash'}); }
      }
    }
  }
  updateProjectiles(dt){
    const dead=[];
    for(const p of this.projectiles){
      p.life-=dt;
      if(p.friendly&&this.count('homing')>0&&this.enemies.length){
        const t=this.enemies.reduce((a,b)=>dist(a,p)<dist(b,p)?a:b);
        const sp=Math.hypot(p.vx,p.vy), des=norm({x:t.x-p.x,y:t.y-p.y});
        const v=norm({x:p.vx*0.86+des.x*sp*0.14,y:p.vy*0.86+des.y*sp*0.14});
        p.vx=v.x*sp; p.vy=v.y*sp;
      }
      p.x+=p.vx*dt; p.y+=p.vy*dt;
      if(p.life<=0){dead.push(p);continue;}
      if(p.x<ROOM.x-30||p.x>ROOM.maxX+30||p.y<ROOM.y-30||p.y>ROOM.maxY+30){
        if(p.bounces>0){ p.bounces--;
          if(p.x<ROOM.x||p.x>ROOM.maxX)p.vx*=-1;
          if(p.y<ROOM.y||p.y>ROOM.maxY)p.vy*=-1;
          p.x=Math.max(ROOM.x,Math.min(ROOM.maxX,p.x)); p.y=Math.max(ROOM.y,Math.min(ROOM.maxY,p.y));
        } else { dead.push(p); continue; }
      }
      let consumed=false;
      for(const o of this.obstacles){
        if(o.kind&&o.kind!=='crate'&&o.kind!=='rock'&&o.kind!=='barrel')continue;
        if(p.x>o.x&&p.x<o.x+o.w&&p.y>o.y&&p.y<o.y+o.h){
          if(o.kind==='barrel'){ if(p.friendly)this.explodeBarrel(o); }
          else if(o.kind==='crate'&&o.hp<9000){o.hp--; if(o.hp<=0){ this.obstacles=this.obstacles.filter(x=>x!==o);
            if(Math.random()<0.35)this.pickups.push({kind:'ring',price:0,x:o.x+37,y:o.y+37}); }}
          consumed=true; break;
        }
      }
      if(consumed){dead.push(p);continue;}
      if(p.friendly){
        for(const e of this.enemies){
          if(e.kind==='phantom'&&e.phaseTimer>0)continue;
          if(!p.hit.has(e.id)&&dist(p,e)<e.r+13){
            p.hit.add(e.id); this.stats.hits++; this.gainSpecial(0.25);
            this.damageEnemy(e,p.damage,norm({x:p.vx,y:p.vy}),{
              source:p.source||'player',
              crit:Math.random()<this.critChance,
              frost:this.count('frost')>0,
              burn:this.count('ember')>0?0.8*this.count('ember'):0,
              chain:true});
            if(!p.pierce)dead.push(p);
            break;
          }
        }
      } else if(dist(p,this.player)<30){
        if(this.dashTime<=0)this.hurtPlayer();
        dead.push(p);
      }
    }
    this.projectiles=this.projectiles.filter(p=>!dead.includes(p));
    this.cleanupDead();
  }
  updatePickups(dt){
    const got=[]; const pending=[]; let doReroll=false;
    for(const p of this.pickups){
      const d=dist(p,this.player);
      if(this.count('magnet')>0&&(p.kind==='ring'||p.kind==='heart')&&d<260&&d>45){
        const v=norm({x:this.player.x-p.x,y:this.player.y-p.y});
        p.x+=v.x*330*dt; p.y+=v.y*330*dt;
      }
      if(d>=52)continue;
      switch(p.kind){
        case 'ring': this.rings+=1+(this.count('greed')>0&&Math.random()<Math.min(0.9,0.45*this.count('greed'))?1:0);
          got.push(p); break;
        case 'heart': if(this.hp<this.maxHp){this.hp++;got.push(p);} break;
        case 'key': this.keys++; got.push(p); break;
        case 'bomb': this.bombs++; got.push(p); break;
        case 'item': this.gainItem(p.itemID); this.claimed.add(key(this.current)); got.push(p);
          if(p.choice) for(const o of this.pickups) if(o!==p&&o.choice) got.push(o); // other choice removed
          break;
        case 'devilItem':
          if(this.hp>p.hpCost){ this.hp-=p.hpCost; this.gainItem(p.itemID);
            this.claimed.add(key(this.current)); this.stats.devilDeals++;
            this.log('devil','paid '+p.hpCost+' hp for '+p.itemID); got.push(p); }
          break;
        case 'arcadeSlot': {
          if(this.shopGrace>0||this.rings<p.price) break;
          this.rings-=p.price; this.stats.gambles++; this.shopGrace=1.4;
          const roll=Math.random();
          if(roll<0.30) this.log('arcade','slot: nothing');
          else if(roll<0.60){const n=8+Math.floor(Math.random()*8);this.rings+=n;this.log('arcade','slot: +'+n+' rings');}
          else if(roll<0.75){pending.push({kind:['heart','key','bomb'][Math.floor(Math.random()*3)],price:0,x:p.x+90,y:p.y});
            this.log('arcade','slot: prize pickup');}
          else if(roll<0.90){this.hp=Math.min(this.maxHp,this.hp+2);this.log('arcade','slot: healed');}
          else if(roll<0.98){pending.push({kind:'item',itemID:ITEMS[Math.floor(Math.random()*ITEMS.length)].id,price:0,x:p.x+90,y:p.y});
            this.log('arcade','slot: item!');}
          else {this.rings+=40;this.log('arcade','slot: JACKPOT +40 rings');}
          break; }
        default: // shop
          if(this.shopGrace>0) break;
          if(p.kind==='shopHeart'&&this.hp>=this.maxHp) break; // FIX: no wasted buy
          if(this.rings>=p.price){
            this.rings-=p.price;
            if(p.kind==='shopItem')this.gainItem(p.itemID);
            if(p.kind==='shopHeart')this.hp=Math.min(this.maxHp,this.hp+2);
            if(p.kind==='shopKey')this.keys++;
            if(p.kind==='shopBomb')this.bombs++;
            this.log('buy',p.kind+' for '+p.price);
            if(p.kind==='shopReroll'){doReroll=true;p.price+=2;this.stats.rerolls++;}
            else got.push(p);
          }
      }
    }
    this.pickups=this.pickups.filter(p=>!got.includes(p));
    this.pickups.push(...pending);
    if(doReroll){
      const spots=this.pickups.filter(p=>p.kind==='shopItem');
      const pool=[...ITEMS].sort(()=>Math.random()-0.5);
      spots.forEach((p,i)=>{p.itemID=pool[i].id;p.price=pool[i].price;});
      this.shopGrace=0.7; this.log('shop','rerolled stock');
    }
  }
  snapshot(){
    return { chapter:this.chapter,floor:this.floor,hp:this.hp,maxHp:this.maxHp,rings:this.rings,
      keys:this.keys,bombs:this.bombs,items:this.items,mode:this.mode,time:+this.time.toFixed(1),
      seed:this.seed,character:this.character,difficulty:this.difficulty,daily:this.daily,
      specialMeter:Math.round(this.specialMeter),specialMax:this.specialMax,specialReady:this.specialReady,
      wave:this.wave,bossName:this.bossName,bossPattern:this.bossPattern,
      chao:this.chao?{x:Math.round(this.chao.x),y:Math.round(this.chao.y)}:null,
      current:this.current,roomType:this.rooms.get(key(this.current)),
      rooms:[...this.rooms.entries()].map(([k,v])=>({k,v,visited:this.visited.has(k),cleared:this.cleared.has(k)})),
      player:{x:Math.round(this.player.x),y:Math.round(this.player.y)},
      enemies:this.enemies.map(e=>({kind:e.kind,x:Math.round(e.x),y:Math.round(e.y),hp:+e.hp.toFixed(1),maxHp:+e.maxHp.toFixed(1),r:e.r,
        elite:!!e.elite,name:e.name||null,pattern:e.pattern||null,state:e.state||0,
        slowed:e.slowTimer>0,burning:e.burnTimer>0,phased:e.phaseTimer>0})),
      pickups:this.pickups.map(p=>({kind:p.kind,itemID:p.itemID,price:p.price,hpCost:p.hpCost||0,choice:!!p.choice,x:Math.round(p.x),y:Math.round(p.y)})),
      obstacles:this.obstacles.map(o=>({kind:o.kind||'crate',x:o.x,y:o.y,w:o.w,h:o.h,hp:o.hp})),
      portal:this.portal, stats:this.stats };
  }
}
if (typeof module!=='undefined') module.exports={Game,ITEMS,ROOM,W,H,CHAPTERS,BOSSES,
  ENEMY_STATS,CHARACTERS,DIFFICULTIES,ROOM_TYPES,BOSS_PATTERNS,dailySeed};
