const SIZE = 640;
const EDGE = 44;
const NEAR = 518;
const FAR = 122;
const STRIKER_RADIUS = 14;
const COIN_RADIUS = 11;
const POCKETS = [[59, 59], [581, 59], [59, 581], [581, 581]];
const SPEED_STOP = 6;
const STEP = 1 / 180;
const canvas = document.querySelector('#table');
const context = canvas.getContext('2d');
const board = document.createElement('canvas');
board.width = board.height = SIZE * 2;
const paint = board.getContext('2d');
paint.scale(2, 2);
const position = document.querySelector('#position');
const power = document.querySelector('#power');
const shoot = document.querySelector('#shoot');
const status = document.querySelector('#status');
const soloButton = document.querySelector('#solo');
const localButton = document.querySelector('#local');
const names = [0, 1].map((i) => document.querySelector('#name-' + i));
const scores = [0, 1].map((i) => document.querySelector('#score-' + i));
const scoreCards = [0, 1].map((i) => document.querySelector('#score-card-' + i));
const number = new Intl.NumberFormat('ar-SA');
const colors = { ivory: '#f1dfac', onyx: '#292c27', queen: '#a92f36', striker: '#f9d188' };
const clamp = (value, min, max) => Math.max(min, Math.min(max, value));
const length = (x, y) => Math.hypot(x, y);
let pieces, striker, turn, active, finished, pendingQueen, queenOwner, shot, pointer;
let velocityAim, computerTimer, waitingSince, renderId, lastTick, lag;
let solo = true;

function circle(ctx, x, y, r, fill, stroke, line = 1) {
  ctx.beginPath();
  ctx.arc(x, y, r, 0, Math.PI * 2);
  if (fill) { ctx.fillStyle = fill; ctx.fill(); }
  if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = line; ctx.stroke(); }
}

function rounded(ctx, x, y, w, h, r, fill, stroke, line = 1) {
  ctx.beginPath();
  ctx.roundRect(x, y, w, h, r);
  if (fill) { ctx.fillStyle = fill; ctx.fill(); }
  if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = line; ctx.stroke(); }
}

function drawBoard() {
  const wood = paint.createLinearGradient(0, 0, 640, 640);
  wood.addColorStop(0, '#6e422b');
  wood.addColorStop(.41, '#b27943');
  wood.addColorStop(.57, '#925b34');
  wood.addColorStop(1, '#603722');
  rounded(paint, 0, 0, 640, 640, 29, wood);
  paint.save();
  paint.beginPath();
  paint.roundRect(5, 5, 630, 630, 25);
  paint.clip();
  for (let i = 0; i < 230; i++) {
    const y = (i * 53.713) % SIZE;
    const light = i % 3 === 0;
    paint.strokeStyle = light ? '#f7ce8618' : '#2f150f22';
    paint.lineWidth = .5 + i % 3 * .35;
    paint.beginPath();
    paint.moveTo(-20, y);
    paint.bezierCurveTo(180, y + Math.sin(i) * 19, 444, y - Math.cos(i) * 16, 660, y + Math.sin(i * .7) * 10);
    paint.stroke();
  }
  paint.restore();
  rounded(paint, 11, 11, 618, 618, 23, null, '#f2ba72', 2);
  rounded(paint, 23, 23, 594, 594, 17, '#4d2d20', '#351d15', 2);
  const field = paint.createRadialGradient(260, 225, 25, 340, 340, 445);
  field.addColorStop(0, '#f8dfa5');
  field.addColorStop(1, '#d9a86c');
  rounded(paint, 34, 34, 572, 572, 9, field, '#5c3522', 3);
  for (let i = 0; i < 145; i++) {
    const y = 38 + (i * 77.37) % 564, x = 45 + (i * 123.17) % 380;
    paint.strokeStyle = i % 2 ? '#fff7cc1f' : '#96532214';
    paint.beginPath();paint.moveTo(x, y);paint.lineTo(x + 24 + i % 90, y + (i % 3 - 1) * .8);paint.stroke();
  }
  paint.save();
  paint.translate(320, 320);
  for (let i = 0; i < 4; i++) {
    paint.rotate(Math.PI / 2);
    rounded(paint, -157, 184, 314, 28, 14, null, '#67482f', 2);
    for (const s of [-1, 1]) {
      circle(paint, s * 150, 198, 12.5, '#ab493f', '#6a3429', 1.5);
      circle(paint, s * 150, 198, 7, null, '#e9b879', 1);
    }
    paint.strokeStyle = '#986a42';
    paint.lineWidth = 1.5;
    paint.beginPath();paint.moveTo(230, 230);paint.lineTo(147, 147);paint.lineTo(164, 151);paint.moveTo(147,147);paint.lineTo(151,164);paint.stroke();
    circle(paint, 144, 144, 4, null, '#986a42', 1);
  }
  circle(paint, 0, 0, 68, null, '#936441', 2);
  circle(paint, 0, 0, 62, null, '#af7b50', 1);
  circle(paint, 0, 0, 24, null, '#a34f41', 1.8);
  for (let i = 0; i < 8; i++) {
    paint.rotate(Math.PI / 4);
    paint.beginPath();paint.moveTo(0, -49);paint.lineTo(10, -25);paint.lineTo(0, -16);paint.lineTo(-10,-25);paint.closePath();
    paint.fillStyle = i % 2 ? '#a2764d' : '#a45343';
    paint.fill();
  }
  paint.restore();
  for (const [x,y] of POCKETS) {
    circle(paint,x,y,24,'#694534','#3b241b',1.2);
    const g = paint.createRadialGradient(x-4,y-6,5,x,y,23);
    g.addColorStop(0,'#241e19');
    g.addColorStop(1,'#161310');
    circle(paint,x,y,20.5,g,'#dfab6b',2);
  }
}

function puck(kind, x, y) {
  return { kind, x, y, vx: 0, vy: 0, r: kind === 'striker' ? STRIKER_RADIUS : COIN_RADIUS, out: false };
}

function resetRound() {
  clearTimeout(computerTimer);
  if (pointer && canvas.hasPointerCapture(pointer.id)) canvas.releasePointerCapture(pointer.id);
  pieces = [puck('queen', 320, 320)];
  for (const [ring, total] of [[22.7, 6], [44.8, 12]]) {
    for (let i = 0; i < total; i++) {
      const angle = 2 * Math.PI * i / total + (total === 12 ? Math.PI / 12 : 0);
      pieces.push(puck(i % 2 ? 'ivory' : 'onyx', 320 + Math.cos(angle) * ring, 320 + Math.sin(angle) * ring));
    }
  }
  striker = puck('striker', 320, NEAR);
  turn = 0; active = finished = false; waitingSince = 0;
  pendingQueen = queenOwner = shot = pointer = null;
  lastTick = undefined; lag = 0;
  position.value = 320;
  power.value = 55;
  place(320);
  showTurn();
  queueFrame();
}
const own = (side) => side ? 'onyx' : 'ivory';
const isComputer = () => solo && turn === 1;
const canPlay = () => !active && !finished && !isComputer();
const score = (side) => pieces.filter((p) => p.kind === own(side) && p.out).length + (queenOwner === side ? 3 : 0);
const gameName = (side) => solo ? (side ? 'الكمبيوتر' : 'أنت') : 'اللاعب ' + number.format(side + 1);

function showTurn(message = '') {
  for (let i = 0; i < 2; i++) {
    names[i].textContent = gameName(i);
    scores[i].textContent = number.format(score(i));
    scoreCards[i].classList.toggle('current', i === turn && !finished);
  }
  shoot.disabled = position.disabled = power.disabled = !canPlay();
  status.textContent = message || (finished ? '' : active ? 'الأقراص تتحرك…'
    : isComputer() ? 'الكمبيوتر يصوّب…'
    : (solo ? 'دورك' : 'دور ' + gameName(turn)) + '. اسحب قرص التسديد للخلف واتركه.');
}

function spaceFree(x, y, r) {
  return pieces.every((p) => p.out || length(x - p.x, y - p.y) >= p.r + r + 1);
}

function place(wanted) {
  const y = turn ? FAR : NEAR;
  for (let offset = 0; offset <= 300; offset += 2) {
    for (const side of [1, -1]) {
      const x = wanted + side * offset;
      if (x < 170 || x > 470 || !spaceFree(x, y, STRIKER_RADIUS)) continue;
      Object.assign(striker, {x,y,vx:0,vy:0,out:false});
      position.value = x;
      velocityAim = { x: 0, y: turn ? 1 : -1 };
      return true;
    }
  }
  striker.out = true;
  return false;
}

function putBack(p) {
  for (let ring = 0; ring <= 240; ring += 13) {
    for (let i = 0; i < 24; i++) {
      const theta = i * Math.PI / 12;
      const x = 320 + Math.cos(theta) * ring, y = 320 + Math.sin(theta) * ring;
      if (!spaceFree(x, y, p.r)) continue;
      Object.assign(p, {x,y,vx:0,vy:0,out:false});
      return;
    }
  }
}

function strike(dx, dy, strength) {
  const norm = length(dx, dy);
  if (active || finished || striker.out || norm < .01) return;
  const speed = 170 + 7.7 * clamp(strength, 0, 100);
  striker.vx = dx / norm * speed;
  striker.vy = dy / norm * speed;
  shot = { own: [], queen: false, foul: false };
  active = true;
  lastTick = undefined;
  lag = 0;
  waitingSince = 0;
  showTurn();
  queueFrame();
}

function finishShot() {
  active = false;
  const queen = pieces[0];
  if (shot.foul) {
    if (shot.queen || pendingQueen === turn) {
      putBack(queen);
      pendingQueen = null;
    }
    const penalty = shot.own.at(-1) ?? pieces.find((p) => p.out && p.kind === own(turn));
    if (penalty) putBack(penalty);
  } else if (shot.queen || pendingQueen === turn) {
    if (shot.own.length) {
      queenOwner = turn;
      pendingQueen = null;
    } else if (shot.queen) {
      pendingQueen = turn;
    } else {
      putBack(queen);
      pendingQueen = null;
    }
  }

  const cleared = [0,1].some((side) => pieces.every((p) => p.kind !== own(side) || p.out));
  if (cleared) {
    finished = true;
    const left = score(0), right = score(1);
    showTurn(left === right ? 'انتهت الجولة بالتعادل.' : solo && left > right
      ? 'فزت بالجولة!' : 'فاز ' + gameName(left > right ? 0 : 1) + ' بالجولة.');
    return;
  }

  let message = '';
  if (shot.foul) message = 'دخل قرص التسديد الجيب. انتقل الدور.';
  if (pendingQueen === turn) message = 'أدخلت الملكة. غطّها بقرص من لونك في التسديدة التالية.';
  if (shot.foul || (!shot.own.length && pendingQueen !== turn)) turn = 1 - turn;
  if (!place(320)) {
    turn = 1 - turn;
    place(320);
    message = 'خط التسديد مشغول. انتقل الدور.';
  }
  showTurn(message);
  if (isComputer()) computerTimer = setTimeout(computerShot, 720);
}

function step(dt) {
  const balls = [...pieces, striker].filter((p) => !p.out);
  for (const p of balls) {
    p.x += p.vx * dt;
    p.y += p.vy * dt;
    if (POCKETS.some(([x,y]) => length(p.x - x, p.y - y) < (p === striker ? 21.5 : 22.5))) {
      p.out = true; p.vx = p.vy = 0;
      if (p === striker) shot.foul = true;
      else if (p.kind === 'queen') shot.queen = true;
      else if (p.kind === own(turn)) shot.own.push(p);
      continue;
    }
    const lo = EDGE + p.r, hi = SIZE - lo;
    if (p.x < lo || p.x > hi) { p.x = clamp(p.x,lo,hi); p.vx *= -.78; }
    if (p.y < lo || p.y > hi) { p.y = clamp(p.y,lo,hi); p.vy *= -.78; }
    const drag = Math.exp(-1.15 * dt);
    p.vx *= drag;
    p.vy *= drag;
    if (length(p.vx,p.vy) < SPEED_STOP) p.vx = p.vy = 0;
  }

  for (let i = 0; i < balls.length; i++) for (let j = i + 1; j < balls.length; j++) {
    const a = balls[i], b = balls[j];
    if (a.out || b.out) continue;
    const dx = b.x - a.x, dy = b.y - a.y, min = a.r + b.r;
    const d = length(dx, dy);
    if (d >= min) continue;
    const nx = d ? dx / d : 1, ny = d ? dy / d : 0;
    const move = (min - d) * .5;
    a.x -= nx * move; a.y -= ny * move;
    b.x += nx * move; b.y += ny * move;
    const approach = (a.vx-b.vx)*nx + (a.vy-b.vy)*ny;
    if (approach <= 0) continue;
    const inverseA = a === striker ? .68 : 1, inverseB = b === striker ? .68 : 1;
    const impulse = approach * 1.90 / (inverseA + inverseB);
    a.vx -= impulse * nx * inverseA; a.vy -= impulse * ny * inverseA;
    b.vx += impulse * nx * inverseB; b.vy += impulse * ny * inverseB;
  }

  waitingSince += dt;
  if (waitingSince > 9 || !balls.some((p) => p.vx || p.vy)) finishShot();
}

function computerShot() {
  if (finished || active || !isComputer()) return;
  const targets = pieces.filter((p) => !p.out && p.kind === own(turn));
  let best, value = Infinity;
  for (const p of targets) for (const [x, y] of POCKETS) {
    const dx = x - p.x, dy = y - p.y, d = length(dx,dy);
    const tx = p.x - 25 * dx / d, ty = p.y - 25 * dy / d;
    const sx = clamp(tx + (FAR - ty) * dx / (Math.abs(dy) < 1 ? 1 : dy), 170, 470);
    if (!spaceFree(sx, FAR, STRIKER_RADIUS)) continue;
    const ax = tx - sx, ay = ty - FAR, a = length(ax,ay);
    const quality = a + d * .48 + (1 - (ax*dx + ay*dy)/(a*d)) * 240;
    if (quality < value) { value = quality; best = { sx, ax, ay, power: clamp(59 + (a+d)/16, 63, 96) }; }
  }
  if (best) {
    place(best.sx); strike(best.ax, best.ay, best.power);
  } else {
    const p = targets[0];
    place(320);
    strike((p?.x ?? 320)-striker.x,(p?.y ?? 320)-striker.y,72);
  }
}

function drawPuck(p) {
  const { kind } = p;
  circle(context,p.x+1.5,p.y+3,p.r+1.5,'#35221460');
  circle(context,p.x,p.y,p.r,colors[kind],'#322619',1.4);
  circle(context,p.x,p.y,p.r-3,null,kind === 'onyx' ? '#938368' : '#906339',1.1);
  circle(context,p.x,p.y,p.r-5,null,kind === 'onyx' ? '#595648' : '#fff0b17a',.8);
}

let skinImage=null,skinVersion=0;
function draw() {
  context.setTransform(canvas.width / SIZE, 0, 0, canvas.height / SIZE, 0, 0);
  context.drawImage(board, 0, 0, SIZE, SIZE);
  if(skinImage){
    context.save();
    context.globalAlpha=.8;
    context.drawImage(skinImage,EDGE,EDGE,SIZE-2*EDGE,SIZE-2*EDGE);
    context.restore();
    for(const [x,y] of POCKETS)circle(context,x,y,23,'#180e08','#b99159',2);
  }
  if (canPlay() && !striker.out) {
    const aim = pointer?.drag ? pointer.aim : velocityAim;
    const d = length(aim.x, aim.y);
    if (d > .01) {
      const reach = pointer?.drag ? 95 + pointer.strength : 120;
      context.beginPath();context.moveTo(striker.x,striker.y);
      context.lineTo(striker.x+aim.x/d*reach,striker.y+aim.y/d*reach);
      context.lineWidth=2;context.strokeStyle='#683b25';
      context.setLineDash([5,6]);context.stroke();context.setLineDash([]);
    }
  }
  for (const p of [...pieces, striker]) if (!p.out) drawPuck(p);
}
function frame(t) {
  renderId = undefined;
  if (active) {
    if (lastTick !== undefined) lag += Math.min(.05, (t - lastTick) / 1000);
    lastTick = t;
    while (active && lag >= STEP) { step(STEP); lag -= STEP; }
  } else {
    lastTick = undefined;
    lag = 0;
  }
  draw();
  if (active) queueFrame();
}
function queueFrame() {
  if (renderId === undefined) renderId = requestAnimationFrame(frame);
}

function point(e) {
  const r = canvas.getBoundingClientRect();
  return {x:(e.clientX-r.left)*SIZE/r.width, y:(e.clientY-r.top)*SIZE/r.height};
}
canvas.addEventListener('pointerdown',(e)=>{
  if (!canPlay() || pointer || e.button !== 0) return;
  const p=point(e);
  const drag=length(p.x-striker.x,p.y-striker.y)<44;
  const aim=drag ? {x:0,y:0}:{x:p.x-striker.x,y:p.y-striker.y};
  pointer={id:e.pointerId,drag,aim,strength:0};
  canvas.setPointerCapture(e.pointerId);
  if(!drag) velocityAim=aim;
  queueFrame();
});
canvas.addEventListener('pointermove',(e)=>{
  if(pointer?.id!==e.pointerId||!pointer.drag) return;
  const p=point(e);
  pointer.aim={x:striker.x-p.x,y:striker.y-p.y};
  pointer.strength=clamp(length(pointer.aim.x,pointer.aim.y)*.95,0,100);
  queueFrame();
});
canvas.addEventListener('pointerup',(e)=>{
  if(pointer?.id!==e.pointerId) return;
  const {drag,aim,strength}=pointer;
  pointer=null;
  if(drag && strength>9) strike(aim.x,aim.y,strength);
  queueFrame();
});
for(const event of ['pointercancel','lostpointercapture']) canvas.addEventListener(event,(e)=>{
  if(pointer?.id===e.pointerId){pointer=null;queueFrame();}
});
position.addEventListener('input',()=>{if(canPlay()){place(Number(position.value));queueFrame();}});
shoot.addEventListener('click',()=>{if(canPlay())strike(velocityAim.x,velocityAim.y,Number(power.value));});
document.querySelector('#reset').addEventListener('click',resetRound);
function changeMode(next) {
  if(solo===next)return;
  solo=next;
  soloButton.setAttribute('aria-pressed',String(solo));
  localButton.setAttribute('aria-pressed',String(!solo));
  resetRound();
}
soloButton.addEventListener('click',()=>changeMode(true));
localButton.addEventListener('click',()=>changeMode(false));
function resize() {
  const size = Math.round(canvas.getBoundingClientRect().width * Math.min(2.5,devicePixelRatio || 1));
  if(size<1||size===canvas.width)return;
  canvas.width=canvas.height=size;
  queueFrame();
}
new ResizeObserver(resize).observe(canvas);
drawBoard();
resetRound();
resize();

function watchTableSkin(apply){
 const root=document.documentElement;
 const update=()=>{
  const src=root.getAttribute('data-table')??location.hash.slice(1).replace(/-/g,'+').replace(/_/g,'/');
  apply(src && src.length<=800000 && /^[A-Za-z0-9+/]+=*$/.test(src)?'data:image/png;base64,'+src:'');
 };
 new MutationObserver(update).observe(root,{attributes:true,attributeFilter:['data-table']});
 update();
}
watchTableSkin(url=>{
 const version=++skinVersion;
 skinImage=null;queueFrame();
 if(!url)return;
 const image=new Image();
 image.onload=()=>{if(version===skinVersion){skinImage=image;queueFrame()}};
 image.src=url;
});