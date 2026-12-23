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
].map(([id,name,desc,price]) => ({id,name,desc,price}));
const ENEMY_STATS = {
  chaser:[3,28,118], shooter:[3,27,82], dasher:[2.5,26,95], tank:[12,44,55],
  splitter:[4,32,90], orbiter:[3,27,105], mini:[1.5,19,140],
  turret:[5,30,0], weaver:[3,26,150], bomber:[2,26,130], healer:[4,27,95],
};
const CHAPTERS = ['GREEN SHATTER','CLOCKWORK RUIN','THE VOID EGG'];
const BOSSES = ['CRACKED GOLEM','GEAR SERPENT','SHADOW HEDGEHOG'];
const dist = (a,b) => Math.hypot(a.x-b.x, a.y-b.y);
const norm = v => { const l = Math.hypot(v.x,v.y); return l ? {x:v.x/l,y:v.y/l} : {x:0,y:0}; };
const key = p => p.x + ',' + p.y;

class Game {
  constructor(seed = 1, chapter = 1) {
    this.seed = seed; this.chapter = chapter; this.floor = (chapter-1)*3+1;
    this.hp = 6; this.maxHp = 6; this.rings = 0; this.keys = 1; this.bombs = 1;
    this.items = []; this.mode = 'playing'; this.time = 0; this.events = [];
    this.stats = { kills:0, damageTaken:0, roomsCleared:0, shots:0, hits:0, deaths:0, itemsTaken:0 };
    this.shotCount = 0; this.dashHitSet = new Set();
    this.beginFloor();
  }
  count(id){ return this.items.filter(i=>i===id).length; }
  get damage(){ return 1 + 0.45*this.count('power') + 0.35*this.count('big') + 2*this.count('glass'); }
  get fireInterval(){ return Math.max(0.09, 0.28 - 0.045*this.count('rapid')); }
  get moveSpeed(){ return 300 + 35*this.count('speed'); }
  get projectileCount(){ return 1 + this.count('twin'); }
  get luck(){ return 0.12 + 0.10*this.count('luck'); }
  log(type, msg){ this.events.push({t:+this.time.toFixed(2), type, msg}); }

  beginFloor(){
    const rng = RNG((this.seed ^ (this.floor * 2654435761)) >>> 0);
    this.rooms = new Map([[ '0,0', 'start' ]]);
    let frontier = [{x:0,y:0}];
    const target = 8 + this.floor;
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
    if (pool[0]) this.rooms.set(key(pool[0]),'treasure');
    const shopCand = pool.find(p=>key(p)!==key(pool[0]||{})) || rest[1];
    if (shopCand) this.rooms.set(key(shopCand),'shop');
    // secret room: empty cell touching >=3 rooms, bombable wall (bonus rings/item)
    this.secret = null;
    const cells = new Map();
    for (const k of this.rooms.keys()){ const [x,y]=k.split(',').map(Number);
      for (const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){ const c={x:x+dx,y:y+dy};
        if(!this.rooms.has(key(c))) cells.set(key(c),(cells.get(key(c))||0)+1); } }
    for (const [k,n] of cells) if (n>=3){ const [x,y]=k.split(',').map(Number); this.secret={x,y}; break; }
    this.current = {x:0,y:0}; this.cleared = new Set(['0,0']); this.visited = new Set(['0,0']);
    this.unlocked = new Set(); this.claimed = new Set();
    this.player = { x: W/2, y: H/2, vx:0, vy:0 };
    this.shootCd=0; this.invuln=0; this.dashCd=0; this.dashTime=0;
    this.shieldReady = true; this.shieldTimer = 0; this.shopGrace = 0;
    this.loadRoom({x:0,y:0});
    this.log('floor', `Chapter ${this.chapter} floor ${this.floor}: ${this.rooms.size} rooms${this.secret?' + secret':''}`);
  }
  roomSeed(p){ return (this.seed ^ (p.x*73856093) ^ (p.y*19349663) ^ (this.floor*83492791)) >>> 0; }
  loadRoom(pos){
    this.current = pos; this.visited.add(key(pos));
    this.enemies=[]; this.projectiles=[]; this.pickups=[]; this.obstacles=[]; this.portal=null;
    this.shopGrace = 0.7; // FIX: no instant auto-buy on entry
    const rng = RNG(this.roomSeed(pos));
    const type = this.rooms.get(key(pos)) || 'normal';
    if (type==='normal'||type==='boss'){
      const n = type==='boss'?2:rng.range(2,5);
      for(let i=0;i<n;i++){
        const p={x:rng.range(ROOM.x+130,ROOM.maxX-130), y:rng.range(ROOM.y+100,ROOM.maxY-100)};
        // FIX: keep crates out of door corridors / entry points
        if (Math.abs(p.y-ROOM.midY)<95 && (p.x<ROOM.x+340||p.x>ROOM.maxX-340)) continue;
        if (Math.abs(p.x-ROOM.midX)<95 && (p.y<ROOM.y+260||p.y>ROOM.maxY-260)) continue;
        if (this.obstacles.some(o=>Math.hypot(o.x+37-p.x,o.y+37-p.y)<125)) continue; // no overlapping crates
        if (dist(p,this.player)<170) continue;
        this.obstacles.push({x:p.x-37,y:p.y-37,w:74,h:74,hp:rng.chance(0.5)?3:9999});
      }
    }
    if (!this.cleared.has(key(pos))){
      if (type==='normal'){
        const count = Math.min(3+this.floor+rng.int(3),9);
        for(let i=0;i<count;i++) this.spawnEnemy(this.pickKind(rng), rng);
      } else if (type==='boss') this.spawnBoss();
      else if (type==='treasure' && !this.claimed.has(key(pos))){
        const item = ITEMS[rng.int(ITEMS.length)];
        this.pickups.push({kind:'item',itemID:item.id,price:0,x:W/2,y:H/2+40});
      } else if (type==='shop' && !this.claimed.has(key(pos))){
        const pool=[...ITEMS].sort(()=>rng.double()-0.5);
        for(let i=0;i<3;i++) this.pickups.push({kind:'shopItem',itemID:pool[i].id,price:pool[i].price,x:W/2-220+i*220,y:H/2+20});
        this.pickups.push({kind:'shopHeart',price:5,x:W/2-220,y:H/2-130});
        this.pickups.push({kind:'shopKey',price:5,x:W/2,y:H/2-130});
        this.pickups.push({kind:'shopBomb',price:5,x:W/2+220,y:H/2-130});
      }
    }
    if (type==='boss' && this.cleared.has(key(pos))) this.portal={x:W/2,y:H/2};
    this.log('room', `enter ${type} ${key(pos)} enemies=${this.enemies.length}`);
  }
  pickKind(rng){
    const r=rng.double();
    if (this.floor>=4 && r<0.12) return 'tank';
    if (this.floor>=3 && r<0.20) return 'turret';
    if (this.floor>=2 && r<0.28) return 'weaver';
    if (this.floor>=5 && r<0.34) return 'bomber';
    if (this.floor>=6 && r<0.39) return 'healer';
    if (r<0.58) return 'chaser';
    if (r<0.74) return 'shooter';
    if (r<0.87) return 'dasher';
    if (r<0.95) return 'splitter';
    return 'orbiter';
  }
  spawnPos(rng){
    for(let i=0;i<30;i++){
      const p={x:rng.range(ROOM.x+90,ROOM.maxX-90),y:rng.range(ROOM.y+80,ROOM.maxY-80)};
      if (dist(p,this.player)>240 && !this.obstacles.some(o=>p.x>o.x-40&&p.x<o.x+o.w+40&&p.y>o.y-40&&p.y<o.y+o.h+40)) return p;
    }
    return {x:ROOM.x+120,y:ROOM.maxY-120};
  }
  spawnEnemy(kind,rng,at){
    const scale=1+0.16*(this.floor-1);
    const [hp,r,speed]=ENEMY_STATS[kind]||[3,28,100];
    const p=at||this.spawnPos(rng);
    this.enemies.push({kind,x:p.x,y:p.y,hp:hp*scale,maxHp:hp*scale,r,speed:speed+this.floor*4,
      timer:0,shootTimer:0.8+Math.random(),vx:0,vy:0,flash:0,summoned:0,id:Math.random()});
  }
  spawnBoss(){
    const hp=(38+22*(this.chapter-1))*(1+0.10*((this.floor-1)%3));
    this.enemies.push({kind:'boss',x:W/2,y:H/2+130,hp,maxHp:hp,r:72,speed:72,timer:0,shootTimer:1.4,vx:0,vy:0,flash:0,summoned:0,id:Math.random()});
    this.log('boss', BOSSES[this.chapter-1]+' hp='+hp.toFixed(0));
  }
  doorsOpen(){ return this.enemies.length===0; }
  hurtPlayer(){
    if (this.invuln>0||this.mode!=='playing') return;
    if (this.count('shield')>0 && this.shieldReady){
      this.shieldReady=false; this.shieldTimer=18; this.invuln=1.2; this.log('shield','blocked'); return;
    }
    this.hp--; this.invuln=1.1; this.stats.damageTaken++;
    this.log('hurt',`hp=${this.hp}/${this.maxHp}`);
    if (this.hp<=0){ this.mode='gameOver'; this.stats.deaths++; this.log('death',`floor ${this.floor}`); }
  }
  gainItem(id){
    this.items.push(id); this.stats.itemsTaken++;
    if(id==='heart'){this.maxHp+=2;this.hp=Math.min(this.maxHp,this.hp+2);}
    if(id==='glass'){this.maxHp=Math.max(2,this.maxHp-2);this.hp=Math.min(this.hp,this.maxHp);}
    if(id==='shield') this.shieldReady=true;
    this.log('item',id);
  }
  doDash(){
    if(this.dashCd>0||this.mode!=='playing')return;
    this.dashTime=0.22+0.06*this.count('boots');
    this.dashCd=Math.max(0.45,1.15-0.25*this.count('dash'));
    this.invuln=Math.max(this.invuln,0.28);
    this.dashHitSet.clear(); // FIX: dash hits each enemy once, not per-frame
  }
  doBomb(){
    if(this.bombs<=0||this.mode!=='playing')return;
    this.bombs--;
    for(const e of [...this.enemies]) if(dist(e,this.player)<210) this.damageEnemy(e,6,norm({x:e.x-this.player.x,y:e.y-this.player.y}));
    this.obstacles=this.obstacles.filter(o=>!(o.hp<9000&&dist({x:o.x+37,y:o.y+37},this.player)<210));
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
      this.projectiles.push({x:this.player.x+d.x*34,y:this.player.y+d.y*34,vx:d.x*720,vy:d.y*720,
        friendly:true,damage:this.damage,pierce:this.count('pierce')>0,life:1.6,hit:new Set(),bounces:this.count('bounce')});
      this.stats.shots++;
    }
  }
  enemyShoot(from,dir,speed=300){
    const d=norm(dir);
    this.projectiles.push({x:from.x,y:from.y,vx:d.x*speed,vy:d.y*speed,friendly:false,damage:1,pierce:false,life:3,hit:new Set(),bounces:0});
  }
  damageEnemy(e,amount,knock){
    e.hp-=amount; e.flash=0.08;
    if(e.kind!=='boss'&&e.kind!=='tank'&&e.kind!=='turret'){ e.x+=knock.x*16; e.y+=knock.y*16; }
  }
  cleanupDead(){
    const dead=this.enemies.filter(e=>e.hp<=0);
    for(const e of dead){
      this.stats.kills++;
      if(e.kind==='splitter'){ const rng=RNG((Math.random()*1e9)>>>0);
        for(let i=0;i<2;i++) this.spawnEnemy('mini',rng,{x:e.x+(Math.random()*70-35),y:e.y+(Math.random()*70-35)}); }
      if(e.kind==='bomber' && dist(e,this.player)<120) this.hurtPlayer();
      if(this.count('vamp')>0 && Math.random()<0.08 && this.hp<this.maxHp){ this.hp++; this.log('vamp','healed'); }
      if(e.kind!=='boss' && Math.random()<this.luck)
        this.pickups.push({kind:['ring','ring','heart','key','bomb'][Math.floor(Math.random()*5)],price:0,x:e.x,y:e.y});
    }
    this.enemies=this.enemies.filter(e=>e.hp>0);
    const type=this.rooms.get(key(this.current));
    if(this.enemies.length===0 && !this.cleared.has(key(this.current)) && (type==='normal'||type==='boss')){
      this.cleared.add(key(this.current)); this.stats.roomsCleared++;
      this.dropRewards(type==='boss');
      if(type==='boss') this.portal={x:W/2,y:H/2};
      this.log('clear',`${type} room cleared`);
      // FIX: do NOT reload room (was resetting crates/pickups); doors just open
    }
  }
  dropRewards(boss){
    const c={x:W/2,y:H/2}, n=boss?6:1+Math.floor(Math.random()*3);
    for(let i=0;i<n;i++){const a=i/Math.max(1,n)*Math.PI*2;
      this.pickups.push({kind:'ring',price:0,x:c.x+Math.cos(a)*70,y:c.y+Math.sin(a)*55});}
    if(boss){
      this.pickups.push({kind:'item',itemID:ITEMS[Math.floor(Math.random()*ITEMS.length)].id,price:0,x:c.x,y:c.y+120});
      this.pickups.push({kind:'heart',price:0,x:c.x-130,y:c.y});
      this.pickups.push({kind:'key',price:0,x:c.x+130,y:c.y});
    } else if(Math.random()<0.30)
      this.pickups.push({kind:['heart','key','bomb'][Math.floor(Math.random()*3)],price:0,x:c.x,y:c.y});
  }
  // input: {move:{x,y}, shoot:{x,y}, dash:bool, bomb:bool}
  step(dt,input){
    if(this.mode!=='playing')return;
    this.time+=dt;
    this.shootCd-=dt; this.invuln-=dt; this.dashCd-=dt; this.shopGrace-=dt;
    if(this.shieldTimer>0){this.shieldTimer-=dt; if(this.shieldTimer<=0)this.shieldReady=true;}
    if(input.dash)this.doDash();
    if(input.bomb)this.doBomb();
    const move=input.move||{x:0,y:0};
    const speed=this.dashTime>0?this.moveSpeed*2.7:this.moveSpeed;
    if(this.dashTime>0)this.dashTime-=dt;
    if(Math.hypot(move.x,move.y)>0.12){
      const d=norm(move), m=Math.min(1,Math.hypot(move.x,move.y));
      this.movePlayer({x:d.x*speed*dt*m,y:d.y*speed*dt*m});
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
      if(this.keys>0){this.keys--;this.unlocked.add(key(target));this.log('key','treasure unlocked');}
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
        case 'boss': { const enraged=e.hp<e.maxHp*0.35;
          vel={x:dir.x*e.speed*(enraged?1.45:1),y:dir.y*e.speed*(enraged?1.45:1)};
          if(e.shootTimer<=0){
            const shots=enraged?14:10;
            for(let i=0;i<shots;i++){const a=i/shots*Math.PI*2+e.timer;
              this.enemyShoot(e,{x:Math.cos(a),y:Math.sin(a)},enraged?300:255);}
            // spiral + aimed spread in later chapters
            if(this.chapter>=2) for(let i=-1;i<=1;i++){const a=Math.atan2(dir.y,dir.x)+i*0.22;
              this.enemyShoot(e,{x:Math.cos(a),y:Math.sin(a)},360);}
            this.enemyShoot(e,dir,380);
            e.shootTimer=enraged?1.7:2.4;
          }
          const th=[0.75,0.5,0.25];
          if(e.summoned<th.length&&e.hp<e.maxHp*th[e.summoned]){
            e.summoned++; const rng=RNG((Math.random()*1e9)>>>0);
            for(let i=0;i<2;i++)this.spawnEnemy('chaser',rng,{x:e.x+(Math.random()*260-130),y:e.y+(Math.random()*200-100)});
            this.log('boss','summons');
          } break; }
        default: vel={x:dir.x*e.speed,y:dir.y*e.speed};
      }
      // separation so packs don't stack into one blob
      for(const o of this.enemies){ if(o!==e){ const dd=dist(e,o);
        if(dd>0&&dd<e.r+o.r){ vel.x+=(e.x-o.x)/dd*60; vel.y+=(e.y-o.y)/dd*60; } } }
      let p={x:e.x+vel.x*dt,y:e.y+vel.y*dt};
      p.x=Math.max(ROOM.x+e.r,Math.min(ROOM.maxX-e.r,p.x));
      p.y=Math.max(ROOM.y+e.r,Math.min(ROOM.maxY-e.r,p.y));
      // FIX: slide along crates instead of freezing forever
      for(const o of this.obstacles){
        const b={minX:o.x-(e.r-8),maxX:o.x+o.w+(e.r-8),minY:o.y-(e.r-8),maxY:o.y+o.h+(e.r-8)};
        if(p.x>b.minX&&p.x<b.maxX&&p.y>b.minY&&p.y<b.maxY){
          const tryX={x:p.x,y:e.y}, tryY={x:e.x,y:p.y};
          const inB=q=>q.x>b.minX&&q.x<b.maxX&&q.y>b.minY&&q.y<b.maxY;
          if(!inB(tryX)) p=tryX; else if(!inB(tryY)) p=tryY; else p={x:e.x,y:e.y};
        }
      }
      e.x=p.x; e.y=p.y;
      if(d<e.r+24){
        if(this.dashTime<=0) this.hurtPlayer();
        else if(!this.dashHitSet.has(e.id)){ this.dashHitSet.add(e.id);
          this.damageEnemy(e,this.damage*(0.8+0.6*this.count('boots')),{x:-dir.x,y:-dir.y}); }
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
        if(p.x>o.x&&p.x<o.x+o.w&&p.y>o.y&&p.y<o.y+o.h){
          if(o.hp<9000){o.hp--; if(o.hp<=0){ this.obstacles=this.obstacles.filter(x=>x!==o);
            if(Math.random()<0.35)this.pickups.push({kind:'ring',price:0,x:o.x+37,y:o.y+37}); }}
          consumed=true; break;
        }
      }
      if(consumed){dead.push(p);continue;}
      if(p.friendly){
        for(const e of this.enemies){
          if(!p.hit.has(e.id)&&dist(p,e)<e.r+13){
            p.hit.add(e.id); this.stats.hits++;
            this.damageEnemy(e,p.damage,norm({x:p.vx,y:p.vy}));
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
    const got=[];
    for(const p of this.pickups){
      const d=dist(p,this.player);
      if(this.count('magnet')>0&&(p.kind==='ring'||p.kind==='heart')&&d<260&&d>45){
        const v=norm({x:this.player.x-p.x,y:this.player.y-p.y});
        p.x+=v.x*330*dt; p.y+=v.y*330*dt;
      }
      if(d>=52)continue;
      switch(p.kind){
        case 'ring': this.rings++; got.push(p); break;
        case 'heart': if(this.hp<this.maxHp){this.hp++;got.push(p);} break;
        case 'key': this.keys++; got.push(p); break;
        case 'bomb': this.bombs++; got.push(p); break;
        case 'item': this.gainItem(p.itemID); this.claimed.add(key(this.current)); got.push(p); break;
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
            got.push(p);
          }
      }
    }
    this.pickups=this.pickups.filter(p=>!got.includes(p));
  }
  snapshot(){
    return { chapter:this.chapter,floor:this.floor,hp:this.hp,maxHp:this.maxHp,rings:this.rings,
      keys:this.keys,bombs:this.bombs,items:this.items,mode:this.mode,time:+this.time.toFixed(1),
      current:this.current,roomType:this.rooms.get(key(this.current)),
      rooms:[...this.rooms.entries()].map(([k,v])=>({k,v,visited:this.visited.has(k),cleared:this.cleared.has(k)})),
      player:{x:Math.round(this.player.x),y:Math.round(this.player.y)},
      enemies:this.enemies.map(e=>({kind:e.kind,x:Math.round(e.x),y:Math.round(e.y),hp:+e.hp.toFixed(1),maxHp:+e.maxHp.toFixed(1),r:e.r})),
      pickups:this.pickups.map(p=>({kind:p.kind,itemID:p.itemID,price:p.price,x:Math.round(p.x),y:Math.round(p.y)})),
      obstacles:this.obstacles.map(o=>({x:o.x,y:o.y,w:o.w,h:o.h,hp:o.hp})),
      portal:this.portal, stats:this.stats };
  }
}
if (typeof module!=='undefined') module.exports={Game,ITEMS,ROOM,W,H,CHAPTERS,BOSSES};
