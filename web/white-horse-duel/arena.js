const canvas = document.getElementById("gameCanvas");
const ctx = canvas.getContext("2d");
const el = id => document.getElementById(id);
let worldWidth, cameraX, sprites;
const state = {
  mounted: true, sprinting: false, running: false, weapon: "spear", facing: 1,
  walkPhase: 0, gaitDistance: 0, attackTimer: 0, dashVx: 0, shieldTimer: 0, duel: "fighting", binding: 0, fall: 0, note: 0,
  king: { x: 240, y: innerHeight * .56, hp: 100 },
  horse: { x: 240, y: innerHeight * .56, facing: 1 },
  enemy: { x: 560, y: innerHeight * .56, hp: 100, facing: -1, hitFlash: 0, windup: 0, cooldown: 45, swing: 0 },
  dust: [],
};

function resize() {
  const dpr = Math.min(devicePixelRatio, 2);
  canvas.width = Math.round(innerWidth * dpr);
  canvas.height = Math.round(innerHeight * dpr);
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  worldWidth = Math.max(1900, innerWidth * 2.15);
}
addEventListener("resize", resize);
resize();
cameraX = 0;

const keys = new Set();
const joy = { x: 0, y: 0 };
const mountedVelocity = { x: 0, y: 0 };
addEventListener("keydown", event => {
  keys.add(event.code);
  if (event.repeat) return;
  if (event.code === "KeyE") toggleMount();
  if (event.code === "KeyQ") toggleWeapon();
  if (event.code === "Space") attackForMobile();
});
addEventListener("keyup", event => keys.delete(event.code));
addEventListener("blur", () => keys.clear());

const touchPad = el("touchPad");
const floatingJoy = el("floatingJoy");
const floatingKnob = el("floatingKnob");
let activeTouchId = null;
let originX = 0;
let originY = 0;

touchPad.addEventListener("pointerdown", event => {
  if (activeTouchId !== null) return;
  activeTouchId = event.pointerId;
  touchPad.setPointerCapture(event.pointerId);
  originX = event.clientX;
  originY = event.clientY;
  floatingJoy.style.left = originX + "px";
  floatingJoy.style.top = originY + "px";
  floatingKnob.style.transform = "translate(0px, 0px)";
  floatingJoy.hidden = false;
});

touchPad.addEventListener("pointermove", event => {
  if (event.pointerId !== activeTouchId) return;
  const dx = event.clientX - originX;
  const dy = event.clientY - originY;
  const maxRadius = 44;
  const distance = Math.hypot(dx, dy);
  const amount = Math.min(distance, maxRadius);
  const angle = Math.atan2(dy, dx);
  const kx = Math.cos(angle) * amount;
  const ky = Math.sin(angle) * amount;
  floatingKnob.style.transform = `translate(${kx}px, ${ky}px)`;
  joy.x = kx / maxRadius;
  joy.y = ky / maxRadius;
  state.sprinting = distance / maxRadius > .68;
});

function releaseTouch(event) {
  if (event.pointerId !== activeTouchId) return;
  activeTouchId = null;
  joy.x = 0;
  joy.y = 0;
  state.sprinting = false;
  floatingJoy.hidden = true;
}
touchPad.addEventListener("pointerup", releaseTouch);
touchPad.addEventListener("pointercancel", releaseTouch);
touchPad.addEventListener("lostpointercapture", releaseTouch);

function syncHud() {
  el("kingHpBar").style.width = state.king.hp + "%";
  el("enemyHpBar").style.width = state.enemy.hp + "%";
  el("modeBadge").textContent = (state.mounted ? "على الحصان الأبيض" : "على الأرض") +
    " • " + ((state.mounted ? state.running : state.sprinting) ? "ركض" : "مشي");
  el("mMountLbl").textContent = state.mounted ? "نزول" : state.duel === "bound" ? "ركوب بالأسير" : "ركوب";
  el("mWeaponLbl").textContent = state.weapon === "spear" ? "رمح" : "سيف";
  const labels = {fighting:"الخصم",weak:"الخصم مُنهك",binding:"تقييد الخصم",bound:"أسير مقيّد",aboard:"الأسير على الحصان",dead:"سقط الخصم"};
  el("enemyLabel").textContent = labels[state.duel];
}

function say(message, frames = 100) {
  el("arena-note").textContent = message;
  el("arena-note").hidden = false;
  state.note = frames;
}

function dismount() {
  state.mounted = false;
  state.running = false;
  mountedVelocity.x = mountedVelocity.y = 0;
  state.horse.x = state.king.x - state.facing * 26;
  state.horse.y = state.king.y + 8;
  state.horse.facing = state.facing;
  state.king.x += state.facing * 18;
  if (state.duel === "aboard") state.duel = "bound";
}

function toggleMount() {
  if (state.duel === "weak" || state.duel === "binding" || state.king.hp <= 0) return;
  if (state.mounted) {
    dismount();
  } else {
    const distance = Math.hypot(state.king.x - state.horse.x, state.king.y - state.horse.y);
    if (distance > 94) {
      say("اقترب من الحصان");
      return;
    }
    if (state.duel === "bound" && Math.hypot(state.enemy.x-state.king.x,state.enemy.y-state.king.y)>130) {
      say("قرّب الأسير إلى الحصان");
      return;
    }
    state.mounted = true;
    state.king.x = state.horse.x;
    state.king.y = state.horse.y;
    if (state.duel === "bound") {
      state.duel = "aboard";
      say("الأسير يركب خلفك");
    }
  }
  syncHud();
}

function toggleWeapon() {
  state.weapon = state.weapon === "spear" ? "sword" : "spear";
  syncHud();
}

function triggerAttack() {
  if (state.attackTimer > 0 || state.duel !== "fighting" || state.king.hp <= 0) return;
  state.attackTimer = 16;
  state.dashVx = state.facing * (state.weapon === "spear" ? (state.mounted ? 11 : 7) : 3.5);
  const reach = state.weapon === "spear" ? 135 : 95;
  const damage = state.weapon === "spear" ? (state.mounted ? 34 : 24) : (state.mounted ? 28 : 22);
  const distance = Math.hypot(state.enemy.x - state.king.x, state.enemy.y - state.king.y);
  if (distance > reach) return;
  state.enemy.hp = Math.max(1, state.enemy.hp - damage);
  state.enemy.hitFlash = 10;
  if (state.enemy.hp <= 22) {
    state.duel = "weak";
    state.dashVx = 0;
    state.enemy.windup = 0;
    state.enemy.swing = 0;
    el("resolve").hidden = false;
  } else {
    state.enemy.windup = 0;
    state.enemy.cooldown = Math.max(24,state.enemy.cooldown);
  }
  syncHud();
}

function resolveDuel(action) {
  if (state.duel !== "weak") return;
  el("resolve").hidden = true;
  state.dashVx = 0;
  if (action === "finish") {
    state.duel = "dead";
    state.enemy.hp = 0;
    state.attackTimer = 16;
    state.fall = 1;
    say("سقط الخصم");
  } else {
    if (state.mounted) dismount();
    state.duel = "binding";
    state.binding = 54;
    say("جاري تقييد الخصم",54);
  }
  syncHud();
}

function attackForMobile() {
  if (state.duel === "fighting" && Math.abs(state.enemy.x - state.king.x) > 8) {
    state.facing = state.enemy.x >= state.king.x ? 1 : -1;
  }
  triggerAttack();
  if (navigator.vibrate) navigator.vibrate(25);
}

el("mMountBtn").onclick = toggleMount;
el("mWeaponBtn").onclick = toggleWeapon;
el("mShieldBtn").onclick = () => { state.shieldTimer = 45; };
el("mAtkBtn").onclick = attackForMobile;
el("mBindBtn").onclick = () => resolveDuel("bind");
el("mFinishBtn").onclick = () => resolveDuel("finish");
el("restart").onclick = () => location.reload();
el("fullscreen").onclick = async () => {
  try { await document.documentElement.requestFullscreen?.(); } catch (_) {}
  try { await screen.orientation?.lock?.("landscape"); } catch (_) {}
};

const clamp = (x,min,max) => Math.max(min,Math.min(max,x));
const ground = y => y + innerHeight * .14;
let moving = false;

function advance() {
  if (state.king.hp <= 0) return;
  if (state.fall > 0 && state.fall < 60) state.fall++;
  if (state.note > 0 && --state.note === 0) el("arena-note").hidden = true;
  if (state.attackTimer > 0) state.attackTimer -= 1;
  if (state.duel === "weak") {
    mountedVelocity.x = mountedVelocity.y = 0;
    state.running = false;
    moving = false;
    return;
  }
  if (state.duel === "binding") {
    const side = state.king.x < state.enemy.x ? -1 : 1;
    state.king.x += (state.enemy.x + side*55 - state.king.x)*.16;
    state.king.y += (state.enemy.y - state.king.y)*.16;
    state.facing = -side;
    if (--state.binding === 0) {
      state.duel = "bound";
      say("تم تقييد الخصم — ارجع للحصان");
    }
    return;
  }
  let mx = joy.x, my = joy.y;
  if (keys.has("ArrowRight") || keys.has("KeyD")) mx += 1;
  if (keys.has("ArrowLeft") || keys.has("KeyA")) mx -= 1;
  if (keys.has("ArrowDown") || keys.has("KeyS")) my += 1;
  if (keys.has("ArrowUp") || keys.has("KeyW")) my -= 1;
  if (keys.has("ShiftLeft")) state.sprinting = true;
  const mag = Math.hypot(mx,my);
  const hasInput = mag > .08;
  if (hasInput) {
    mx /= Math.max(1,mag);
    my /= Math.max(1,mag);
  } else {
    mx = my = 0;
  }
  let stepX,stepY;
  if (state.mounted) {
    const speed = state.sprinting ? 5.6 : 2.75;
    const targetX=mx*speed, targetY=my*speed*.78;
    if (mountedVelocity.x*targetX + mountedVelocity.y*targetY < 0) {
      mountedVelocity.x *= .27;
      mountedVelocity.y *= .27;
    }
    const ease=hasInput?.19:.26;
    mountedVelocity.x += (targetX-mountedVelocity.x)*ease;
    mountedVelocity.y += (targetY-mountedVelocity.y)*ease;
    stepX=mountedVelocity.x;
    stepY=mountedVelocity.y;
    state.running=Math.hypot(stepX,stepY)>3.28;
  } else {
    const speed = state.sprinting ? 1.9 * 1.75 : 1.9;
    stepX=mx*speed;
    stepY=my*speed*.78;
    state.running=false;
  }
  moving = Math.hypot(stepX,stepY)>.10;
  if (moving) {
    if (Math.abs(stepX) > .10) state.facing = stepX > 0 ? 1 : -1;
    const previousX=state.king.x, previousY=state.king.y;
    state.king.x = clamp(state.king.x + stepX, 50, worldWidth - 50);
    state.king.y = clamp(state.king.y + stepY, innerHeight * .40, innerHeight * .68);
    state.walkPhase += state.sprinting ? .34 : .18;
    state.gaitDistance += Math.hypot(state.king.x-previousX,state.king.y-previousY);
    if (state.mounted) {
      state.horse.x = state.king.x;
      state.horse.y = state.king.y;
      state.horse.facing = state.facing;
      if (state.running && Math.random() < .45) {
        state.dust.push({ x: state.horse.x - state.facing * 26, y: ground(state.horse.y), r: 6, a: .25 });
      }
    }
  }
  if (Math.abs(state.dashVx) > .2) {
    state.king.x = clamp(state.king.x + state.dashVx,50,worldWidth-50);
    if (state.mounted) state.horse.x = state.king.x;
    state.dashVx *= .82;
  }
  if (state.shieldTimer > 0) state.shieldTimer -= 1;
  if (state.enemy.hitFlash > 0) state.enemy.hitFlash -= 1;
  if (state.duel === "fighting") updateEnemy();
  if (state.duel === "bound") {
    const target=state.king.x-state.facing*57;
    state.enemy.x += (target-state.enemy.x)*.11;
    state.enemy.y += (state.king.y-state.enemy.y)*.12;
  }
  if (state.duel === "aboard") {
    state.enemy.x=state.horse.x;
    state.enemy.y=state.horse.y;
  }
  for (const dot of state.dust) { dot.r += .45; dot.a -= .018; }
  state.dust = state.dust.filter(dot => dot.a>0);
  const anchor = state.facing === 1 ? innerWidth / 3 : innerWidth * 2 / 3;
  const destination = clamp(state.king.x - anchor,0,worldWidth-innerWidth);
  cameraX += (destination-cameraX)*.09;
}

function updateEnemy() {
  const enemy=state.enemy;
  const dx=state.king.x-enemy.x,dy=state.king.y-enemy.y;
  const distance=Math.hypot(dx,dy);
  if(Math.abs(dx)>3)enemy.facing=Math.sign(dx);
  if(enemy.swing>0)enemy.swing--;
  if(enemy.cooldown>0)enemy.cooldown--;
  if(enemy.windup>0) {
    if(--enemy.windup===0){
      enemy.swing=13;
      enemy.cooldown=41;
      if(distance<=108){
        const shielded=state.shieldTimer>0&&state.facing!==enemy.facing;
        state.king.hp=Math.max(0,state.king.hp-(shielded?2:14));
        if(shielded)say("صدّ بالدرع",32);
        else say("ضربة من الخصم",32);
        if(state.king.hp===0)el("defeated").hidden=false;
      }
    }
    return;
  }
  if(distance>78&&distance>1){
    const pace=state.mounted?1.42:1.22;
    enemy.x+=dx/distance*pace;
    enemy.y+=dy/distance*pace*.78;
  }
  if(distance<=108&&enemy.cooldown===0)enemy.windup=22;
}

function photo(id,w,x,y,facing=1,bob=0) {
  const image = sprites[id];
  const h = w * image.height / image.width;
  ctx.save();
  ctx.translate(x-cameraX,y+bob);
  ctx.scale(facing,1);
  ctx.drawImage(image,-w/2,-h,w,h);
  ctx.restore();
}
function heightPhoto(id,h,x,y,facing=1,bob=0) {
  const image = sprites[id];
  photo(id,h*image.width/image.height,x,y,facing,bob);
}
function shadow(x,y,width) {
  ctx.save();
  ctx.translate(x-cameraX,y);
  ctx.scale(width,.17*width);
  const fill=ctx.createRadialGradient(0,0,0,0,0,1);
  fill.addColorStop(0,"rgba(37,25,15,.55)");
  fill.addColorStop(1,"rgba(48,30,17,0)");
  ctx.fillStyle=fill;
  ctx.fillRect(-1,-1,2,2);
  ctx.restore();
}
function weapon(x,y,facing,mounted) {
  const spear=state.weapon === "spear";
  const image=sprites[spear ? "spear" : "sword"];
  const width=mounted?(spear?143:72):(spear?127:64);
  const h=width*image.height/image.width;
  ctx.save();
  ctx.translate(x-cameraX,y);
  ctx.scale(facing,1);
  ctx.rotate(spear ? -.12 : state.attackTimer > 0 ? -.07 : -.77);
  const forward=state.attackTimer > 0 ? 15 : 0;
  ctx.drawImage(image,-width*.29+forward,-h/2,width,h);
  ctx.restore();
}

function render() {
  const width=innerWidth,height=innerHeight;
  const background=sprites.desert;
  const windowWidth=Math.min(background.width*.76,background.height * width/height);
  const pan=clamp(cameraX/Math.max(1,worldWidth-width),0,1);
  ctx.drawImage(background,(background.width-windowWidth)*pan,0,windowWidth,background.height,0,0,width,height);
  const gateX=worldWidth-170;
  heightPhoto("gate",height*.66,gateX,height*.71);
  for(const dot of state.dust){
    const x=dot.x-cameraX;
    const gradient=ctx.createRadialGradient(x,dot.y,0,x,dot.y,dot.r);
    gradient.addColorStop(0,`rgba(227,194,148,${dot.a})`);
    gradient.addColorStop(1,"rgba(227,194,148,0)");
    ctx.fillStyle=gradient;ctx.beginPath();ctx.arc(x,dot.y,dot.r,0,Math.PI*2);ctx.fill();
  }
  const kingY=ground(state.king.y), horseY=ground(state.horse.y), enemyY=ground(state.enemy.y);
  const figureHeight=clamp(height*.34,111,180);
  if(state.duel==="dead"&&state.fall<60){
    const image=sprites.guard, h=figureHeight*.93, w=h*image.width/image.height;
    const progress=Math.min(1,state.fall/28);
    ctx.save();
    ctx.translate(state.enemy.x-cameraX,enemyY);
    ctx.rotate(-state.facing*progress*Math.PI*.43);
    ctx.globalAlpha=Math.min(1,(60-state.fall)/19);
    ctx.drawImage(image,-w/2,-h,w,h);
    ctx.restore();
  }
  if(state.duel!=="aboard" && state.duel!=="dead" && state.duel!=="binding"){
    shadow(state.enemy.x,enemyY,41);
    ctx.save();
    if(state.enemy.hitFlash>0)ctx.filter="brightness(1.16)";
    let enemyArt="guard";
    if(state.duel==="weak")enemyArt="prisoner1";
    else if(state.duel==="bound")enemyArt="prisoner3";
    else if(state.enemy.swing>0 || state.enemy.windup>0)enemyArt="prisoner0";
    const kneeling=state.duel==="weak";
    heightPhoto(enemyArt,figureHeight*(kneeling?.73:.93),state.enemy.x,enemyY,-state.enemy.facing);
    ctx.restore();
  }
  if(state.mounted){
    shadow(state.horse.x,horseY,85);
    const gallop=Math.sin(state.walkPhase)>0?1:0;
    const gait=moving ? Math.floor(state.gaitDistance/(state.running?42:27))%4 : 0;
    let id="walk"+gait;
    if(state.duel==="aboard")id=(state.running?"doubleRun":"double")+gait;
    else if(moving&&state.running)id="rider"+(2+gallop);
    heightPhoto(id,figureHeight*1.48,state.horse.x,horseY,state.facing);
    if(state.duel!=="aboard")weapon(state.king.x+state.facing*17,horseY-figureHeight*.93,state.facing,true);
  }else{
    shadow(state.horse.x,horseY,65);
    heightPhoto("empty",figureHeight*.98,state.horse.x,horseY,state.horse.facing);
    shadow(state.king.x,kingY,41);
    if(state.duel==="binding"){
      const midpoint=(state.king.x+state.enemy.x)/2;
      shadow(state.enemy.x,enemyY,28);
      heightPhoto(state.binding>26?"binding0":"binding1",figureHeight*.91,midpoint,
        (kingY+enemyY)/2,state.facing);
    }else{
      const attack=state.attackTimer>0&&(state.duel==="fighting"||state.duel==="dead");
      const id=attack ? (state.weapon==="spear"?"foot3":"foot2") :
        (moving&&Math.sin(state.walkPhase)>0?"foot1":"foot0");
      heightPhoto(id,figureHeight,state.king.x,kingY,state.facing);
      if(!attack&&state.duel==="fighting")weapon(state.king.x+state.facing*15,kingY-figureHeight*.48,state.facing,false);
    }
  }
  if(state.shieldTimer>0){
    const offset=state.mounted?figureHeight*.87:figureHeight*.56;
    heightPhoto("shield",figureHeight*.45,state.king.x+state.facing*26,kingY-offset+30,state.facing);
  }
}

let previous=0, accumulator=0;
const step=1000/60;
function frame(now) {
  if (!previous) previous=now;
  accumulator+=Math.min(now-previous,55);
  previous=now;
  while(accumulator>=step) { advance();accumulator-=step; }
  render();
  syncHud();
  requestAnimationFrame(frame);
}
async function load(){
  const names=["rider2","rider3","foot0","foot1","foot2","foot3",
    "guard","desert","gate","spear","sword","shield","empty",
    "walk0","walk1","walk2","walk3","prisoner0","prisoner1","prisoner3","binding0","binding1",
    "double0","double1","double2","double3","doubleRun0","doubleRun1","doubleRun2","doubleRun3"];
  sprites=Object.fromEntries(await Promise.all(names.map(async name=>{
    const image=new Image();
    image.src="./assets/"+name+".webp";
    await image.decode();
    return [name,image];
  })));
  el("loading").hidden=true;
  requestAnimationFrame(frame);
}
load().catch(()=>{el("loading").textContent="تعذّر تحميل رسومات الساحة.";});
