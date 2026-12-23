// Automated bot playtest: Muse plays the game headlessly.
// Usage: node playtest/bot.js [seeds] [maxSecondsPerRun]
const { Game, ROOM, W, H } = require('../web/game-core.js');
// optional env: CHAR=sonic|tails|knuckles|shadow DIFF=normal|hard
const BOT_OPTS = { character: process.env.CHAR || 'sonic', difficulty: process.env.DIFF || 'normal' };
const fs = require('fs');
const key = p => p.x + ',' + p.y;
const dist = (a,b)=>Math.hypot(a.x-b.x,a.y-b.y);
const norm = v=>{const l=Math.hypot(v.x,v.y);return l?{x:v.x/l,y:v.y/l}:{x:0,y:0};};

function bfsPath(game, goalKey){
  const prev=new Map([[key(game.current),null]]); const q=[game.current];
  while(q.length){ const c=q.shift(); if(key(c)===goalKey)break;
    for(const [dx,dy] of [[1,0],[-1,0],[0,1],[0,-1]]){
      const n={x:c.x+dx,y:c.y+dy};
      if(game.rooms.has(key(n))&&!prev.has(key(n))){prev.set(key(n),c);q.push(n);} } }
  if(!prev.has(goalKey))return null;
  const path=[]; let c=goalKey;
  while(c){const [x,y]=c.split(',').map(Number);path.unshift({x,y});const p=prev.get(c);c=p?key(p):null;}
  return path;
}

function astar(g,target){
  const cell=44, cols=Math.ceil(ROOM.w/cell), rows=Math.ceil(ROOM.h/cell);
  const toCell=p=>({x:Math.max(0,Math.min(cols-1,Math.floor((p.x-ROOM.x)/cell))),
                    y:Math.max(0,Math.min(rows-1,Math.floor((p.y-ROOM.y)/cell)))});
  const center=c=>({x:ROOM.x+c.x*cell+cell/2,y:ROOM.y+c.y*cell+cell/2});
  const blocked=c=>{const p=center(c);return g.obstacles.some(o=>
    ((!o.kind||o.kind==='crate'||o.kind==='rock')&&p.x>o.x-34&&p.x<o.x+o.w+34&&p.y>o.y-34&&p.y<o.y+o.h+34)||
    ((o.kind==='spikes'||o.kind==='lava'||o.kind==='barrel')&&p.x>o.x-14&&p.x<o.x+o.w+14&&p.y>o.y-14&&p.y<o.y+o.h+14));};
  const start=toCell(g.player), goal=toCell({x:Math.max(ROOM.x+10,Math.min(ROOM.maxX-10,target.x)),
                                             y:Math.max(ROOM.y+10,Math.min(ROOM.maxY-10,target.y))});
  const open=[start], came=new Map([[start.x+','+start.y,null]]), cost=new Map([[start.x+','+start.y,0]]);
  while(open.length){
    open.sort((a,b)=>(cost.get(a.x+','+a.y)+Math.abs(a.x-goal.x)+Math.abs(a.y-goal.y))-
                     (cost.get(b.x+','+b.y)+Math.abs(b.x-goal.x)+Math.abs(b.y-goal.y)));
    const c=open.shift();
    if(c.x===goal.x&&c.y===goal.y){
      const path=[];let k=c.x+','+c.y;
      while(k){const [x,y]=k.split(',').map(Number);path.unshift(center({x,y}));k=came.get(k);}
      return path;
    }
    for(const[dx,dy]of[[1,0],[-1,0],[0,1],[0,-1]]){
      const n={x:c.x+dx,y:c.y+dy};
      if(n.x<0||n.y<0||n.x>=cols||n.y>=rows)continue;
      if(blocked(n)&&!(n.x===goal.x&&n.y===goal.y))continue;
      const k=n.x+','+n.y, nc=cost.get(c.x+','+c.y)+1;
      if(!cost.has(k)||nc<cost.get(k)){cost.set(k,nc);came.set(k,c.x+','+c.y);open.push(n);}
    }
  }
  return null;
}
function playRun(seed, chapter, maxT, snapshots){
  const g=new Game(seed,chapter,BOT_OPTS);
  const dt=1/60; let stuckT=0,lastPos={...g.player},roomT=0,lastRoom=key(g.current);
  const visitedOrder=[]; const doneRooms=new Set(); let lastFloor=g.floor; let committedGoal=null; let dbgGoal=null,dbgTarget=null; let recoverT=0,recoverDir={x:0,y:1}; const ignoredPickups=new Set();
  const gambledRooms=new Set(), rerolledRooms=new Set();
  let navWp=null, navKey='';
  while(g.mode==='playing'&&g.time<maxT){
    // --- decide target room: nearest uncleared normal, then treasure/shop, boss last
    let goal=null;
    if(g.floor!==lastFloor){lastFloor=g.floor;doneRooms.clear();gambledRooms.clear();rerolledRooms.clear();ignoredPickups.clear();committedGoal=null;}
    if(g.enemies.length===0){
      const curType=g.rooms.get(key(g.current));
      if(curType==='shop'&&!g.pickups.some(p=>p.kind.startsWith('shop')&&g.rings>=p.price
        &&(p.kind!=='shopHeart'||g.hp<g.maxHp)
        &&(p.kind!=='shopReroll'||(g.rings>=24&&!rerolledRooms.has(key(g.current))))))doneRooms.add(key(g.current));
      if(curType==='treasure'&&g.claimed.has(key(g.current)))doneRooms.add(key(g.current));
      if(curType==='devil'&&(g.claimed.has(key(g.current))||g.hp<=4))doneRooms.add(key(g.current));
      if(curType==='arcade'&&(gambledRooms.has(key(g.current))||g.rings<10))doneRooms.add(key(g.current));
      if(curType==='challenge'&&g.cleared.has(key(g.current)))doneRooms.add(key(g.current));
      const cands=[...g.rooms.entries()].map(([k,v])=>{const [x,y]=k.split(',').map(Number);return{x,y,v,k};});
      const score=c=>{
        const p=bfsPath(g,c.k); if(!p)return 1e9;
        let s=p.length;
        if(c.v==='boss')s+=g.cleared.has(c.k)?-50:100; // cleared boss = portal, go back
        if(c.v==='challenge')s+=18;
        if(c.v==='devil')s+=g.hp>4?25:160;
        if(c.v==='arcade')s+=g.rings>=10?35:160;
        if(c.v==='treasure'&&g.keys===0&&!g.unlocked.has(c.k)&&g.count('keyring')===0)s+=160;
        if((c.v==='treasure'||c.v==='devil')&&g.claimed.has(c.k))s+=200;
        if(g.cleared.has(c.k))s+=200;
        if(c.v==='start')s+=200;
        if(c.k===key(g.current))s+=200;
        if(doneRooms.has(c.k))s+=200;
        return s;
      };
      cands.sort((a,b)=>score(a)-score(b));
      if(committedGoal&&(key(g.current)===committedGoal||doneRooms.has(committedGoal)||
        (g.cleared.has(committedGoal)&&g.rooms.get(committedGoal)==='normal')))committedGoal=null;
      if(!committedGoal&&cands[0]&&score(cands[0])<150)committedGoal=cands[0].k;
      if(committedGoal){const [gx,gy]=committedGoal.split(',').map(Number);goal={x:gx,y:gy};}
    }
    // --- movement target
    let target=null;
    const curType2=g.rooms.get(key(g.current));
    const nearestPickup=g.pickups.filter(p=>!ignoredPickups.has(p.kind+'@'+Math.round(p.x)+','+Math.round(p.y)))
      .filter(p=>p.kind==='ring'||(p.kind==='heart'&&g.hp<g.maxHp)||p.kind==='key'||p.kind==='bomb'||p.kind==='item'
        ||(p.kind==='devilItem'&&g.hp>4)
        ||(p.kind==='arcadeSlot'&&g.rings>=10&&!gambledRooms.has(key(g.current))))
      .sort((a,b)=>dist(a,g.player)-dist(b,g.player))[0];
    // reroll once per shop, only when rich enough to still buy afterwards
    const shopItem=g.pickups.filter(p=>p.kind.startsWith('shop')&&g.rings>=p.price&&(p.kind!=='shopHeart'||g.hp<g.maxHp)
        &&(p.kind!=='shopReroll'||(g.rings>=24&&!rerolledRooms.has(key(g.current)))))
      .sort((a,b)=>((a.kind==='shopReroll'&&g.rings<45)?1:0)-((b.kind==='shopReroll'&&g.rings<45)?1:0)||a.price-b.price)[0];
    if(g.portal&&g.enemies.length===0&&!nearestPickup)target=g.portal;
    else if(nearestPickup&&g.enemies.length===0)target=nearestPickup;
    else if(shopItem&&g.enemies.length===0)target=shopItem;
    else if(goal&&g.enemies.length===0){
      const path=bfsPath(g,key(goal));
      if(path&&path.length>1){
        const nxt=path[1], dx=nxt.x-g.current.x, dy=nxt.y-g.current.y;
        target={x:ROOM.midX+dx*(ROOM.w/2+30),y:ROOM.midY+dy*(ROOM.h/2+30)};
        // align to door corridor first
      }
    }
    // --- combat movement: kite at ~330px, strafe, avoid projectiles/crates
    let move={x:0,y:0}, shoot={x:0,y:0}, dash=false, bomb=false, special=false;
    const nearest=g.enemies.slice().sort((a,b)=>dist(a,g.player)-dist(b,g.player))[0];
    // chaos blast: full meter + crowded room / boss / point-blank threat
    if(g.specialReady&&nearest&&(g.enemies.length>=3||nearest.kind==='boss'||dist(nearest,g.player)<240))special=true;
    if(nearest){
      const d=dist(nearest,g.player), away=norm({x:g.player.x-nearest.x,y:g.player.y-nearest.y});
      const strafe={x:-away.y,y:away.x}, sDir=Math.sin(g.time*1.7)>0?1:-1;
      if(d<300)move={x:away.x+strafe.x*0.6*sDir,y:away.y+strafe.y*0.6*sDir};
      else if(d>430)move={x:-away.x+strafe.x*0.4*sDir,y:-away.y+strafe.y*0.4*sDir};
      else move={x:strafe.x*sDir,y:strafe.y*sDir};
      const shootTarget=g.enemies.filter(e=>!(e.kind==='phantom'&&e.phaseTimer>0))
        .sort((a,b)=>(dist(a,g.player)-((a.elite||a.kind==='boss')?260:a.kind==='spawner'||a.kind==='healer'?160:0))-
                     (dist(b,g.player)-((b.elite||b.kind==='boss')?260:b.kind==='spawner'||b.kind==='healer'?160:0)))[0]||nearest;
      shoot=norm({x:shootTarget.x-g.player.x,y:shootTarget.y-g.player.y});
      // if a crate/rock blocks the shot line, reposition instead of shooting wood
      const shotBlocked=g.obstacles.some(o=>(!o.kind||o.kind==='crate'||o.kind==='rock')&&
        (()=>{for(let t=0.1;t<0.95;t+=0.1){const px=g.player.x+(shootTarget.x-g.player.x)*t,
          py=g.player.y+(shootTarget.y-g.player.y)*t;
          if(px>o.x&&px<o.x+o.w&&py>o.y&&py<o.y+o.h)return true;}return false;})());
      if(shotBlocked)move={x:-away.x+strafe.x*sDir,y:-away.y+strafe.y*sDir};
      if(d<110&&g.dashCd<=0)dash=true;
      if(g.enemies.length>=5&&g.bombs>0&&d<170)bomb=true;
    } else if(target){
      const blocked=g.obstacles.some(o=>{for(let t=0.1;t<1;t+=0.1){
        const px=g.player.x+(target.x-g.player.x)*t,py=g.player.y+(target.y-g.player.y)*t;
        if(px>o.x-30&&px<o.x+o.w+30&&py>o.y-30&&py<o.y+o.h+30)return true;}return false;});
      const path=blocked?astar(g,target):null;
      const los=pt=>{for(let t=0.08;t<1;t+=0.08){
        const px=g.player.x+(pt.x-g.player.x)*t,py=g.player.y+(pt.y-g.player.y)*t;
        if(g.obstacles.some(o=>(!o.kind||o.kind==='crate'||o.kind==='rock')&&
          px>o.x-26&&px<o.x+o.w+26&&py>o.y-26&&py<o.y+o.h+26))return false;}return true;};
      const nk=key(g.current)+'@'+Math.round(target.x)+','+Math.round(target.y);
      if(navKey!==nk){navKey=nk;navWp=null;}
      if(navWp&&(dist(navWp,g.player)<34||!los(navWp)))navWp=null;
      if(!navWp&&path)navWp=[...path].reverse().find(pt=>dist(pt,g.player)>40&&los(pt))||null;
      const wp=navWp||target;
      move=norm({x:wp.x-g.player.x,y:wp.y-g.player.y});
      if(dist(target,g.player)<14)move={x:0,y:0};
    }
    // dodge incoming orbs
    for(const p of g.projectiles){ if(p.friendly)continue;
      const d=dist(p,g.player);
      if(d<150){ const pv=norm({x:p.vx,y:p.vy});
        move={x:move.x-pv.y*1.4,y:move.y+pv.x*1.4};
        if(d<75&&g.dashCd<=0)dash=true; } }
    // hazard repulsion in combat only; out of combat A* routes around them
    // (repulsion vs pickup/door targets just oscillates forever)
    if(g.enemies.length)for(const o of g.obstacles){ if(o.kind!=='spikes'&&o.kind!=='lava'&&o.kind!=='barrel')continue;
      const c={x:o.x+o.w/2,y:o.y+o.h/2}, d=dist(c,g.player);
      if(d<o.w/2+38){const away=norm({x:g.player.x-c.x,y:g.player.y-c.y});
        move={x:move.x+away.x*1.3,y:move.y+away.y*1.3};} }
    // give up on a pickup that's eating the room clock (e.g. ring on spikes)
    if(roomT>18&&g.enemies.length===0&&nearestPickup&&nearestPickup.kind!=='devilItem'
        &&(nearestPickup.kind!=='item'||roomT>30)){
      ignoredPickups.add(nearestPickup.kind+'@'+Math.round(nearestPickup.x)+','+Math.round(nearestPickup.y));
      if(nearestPickup.kind==='item')doneRooms.add(key(g.current)); // unreachable drop (inside a rock)
    }
    // wall repulsion
    // (but never repel from the wall whose door we're heading through)
    if(g.player.x<ROOM.x+90&&!(target&&target.x<ROOM.x))move.x+=0.8;
    if(g.player.x>ROOM.maxX-90&&!(target&&target.x>ROOM.maxX))move.x-=0.8;
    if(g.player.y<ROOM.y+90&&!(target&&target.y<ROOM.y))move.y+=0.8;
    if(g.player.y>ROOM.maxY-90&&!(target&&target.y>ROOM.maxY))move.y-=0.8;
    dbgGoal=committedGoal;dbgTarget=target; if(recoverT>0){recoverT-=dt;move=recoverDir;dash=true;}
    const gamblesBefore=g.stats.gambles, rerollsBefore=g.stats.rerolls;
    g.step(dt,{move:norm(move),shoot,dash,bomb,special});
    if(g.stats.gambles>gamblesBefore)gambledRooms.add(key(g.current));
    if(g.stats.rerolls>rerollsBefore)rerolledRooms.add(key(g.current));
    if(key(g.current)!==lastRoom){lastRoom=key(g.current);roomT=0;visitedOrder.push(lastRoom+':'+g.rooms.get(lastRoom));}
    roomT+=dt;
    if(dist(g.player,lastPos)<2&&(move.x||move.y))stuckT+=dt;else stuckT=0;
    if(stuckT>2.5&&recoverT<=0){recoverT=0.6;const a=Math.random()*Math.PI*2;recoverDir={x:Math.cos(a),y:Math.sin(a)};stuckT=0;
      if(nearestPickup&&g.enemies.length===0)ignoredPickups.add(nearestPickup.kind+'@'+Math.round(nearestPickup.x)+','+Math.round(nearestPickup.y));}
    lastPos={...g.player};
    if(snapshots&&Math.abs(g.time%20)<dt)snapshots.push(g.snapshot());
    if(roomT>90){g.log('bot-stuck','room '+lastRoom+' 90s');console.log('STUCK goal',dbgGoal,'target',dbgTarget,JSON.stringify(g.snapshot()));break;}
  }
  return {g,visitedOrder};
}
const seeds=parseInt(process.argv[2]||'12'), maxT=parseInt(process.argv[3]||'900');
const results=[]; const snaps=[];
for(let i=0;i<seeds;i++){
  const seed=1000+i*7919;
  const {g,visitedOrder}=playRun(seed,1,maxT,i===0?snaps:null);
  const r={seed,character:g.character,difficulty:g.difficulty,mode:g.mode,chapter:g.chapter,floor:g.floor,time:+g.time.toFixed(0),
    hp:g.hp+'/'+g.maxHp,rings:g.rings,items:g.items,...g.stats,
    accuracy:g.stats.shots?+(100*g.stats.hits/g.stats.shots).toFixed(0)+'%':'-',
    rooms:visitedOrder.length};
  results.push(r);
  console.log(JSON.stringify(r));
  const bad=g.events.filter(e=>['death','bot-stuck','locked'].includes(e.type));
  if(bad.length)console.log('  events:',JSON.stringify(bad.slice(0,5)));
}
const wins=results.filter(r=>r.mode==='victory').length;
const deaths=results.filter(r=>r.mode==='gameOver').length;
console.log(`\nSUMMARY runs=${seeds} victories=${wins} deaths=${deaths} timeouts=${seeds-wins-deaths}`);
console.log('avg specials', (results.reduce((a,r)=>a+r.specialsUsed,0)/seeds).toFixed(1),
  'avg elites killed', (results.reduce((a,r)=>a+r.elitesKilled,0)/seeds).toFixed(1),
  'gambles', results.reduce((a,r)=>a+r.gambles,0),
  'devil deals', results.reduce((a,r)=>a+r.devilDeals,0),
  'rerolls', results.reduce((a,r)=>a+r.rerolls,0));
console.log('avg floor', (results.reduce((a,r)=>a+r.floor,0)/seeds).toFixed(1),
  'avg time', Math.round(results.reduce((a,r)=>a+r.time,0)/seeds)+'s',
  'avg damage taken', (results.reduce((a,r)=>a+r.damageTaken,0)/seeds).toFixed(1),
  'avg items', (results.reduce((a,r)=>a+r.itemsTaken,0)/seeds).toFixed(1));
fs.writeFileSync(__dirname+'/last-run.json',JSON.stringify({results,snapshots:snaps},null,1));
console.log('wrote playtest/last-run.json');
