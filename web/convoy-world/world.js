import * as T from './vendor/three.module.min.js';
import { billboard, groundMaterial, loadScenery, makeShadows, placeForest } from './natural-scene.js';

const element = id => document.getElementById(id);
const canvas = element('world');
let renderer;
try {
  renderer = new T.WebGLRenderer({canvas, antialias: true, powerPreference: 'high-performance'});
} catch (_) {
  element('error').hidden = false;
  element('error').textContent = 'تعذّر فتح العالم ثلاثي الأبعاد على هذا الجهاز.';
  throw _;
}
renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
renderer.outputColorSpace = T.SRGBColorSpace;
renderer.toneMapping = T.ACESFilmicToneMapping;
renderer.toneMappingExposure = 1.13;
let landscape;
try { landscape=await loadScenery(renderer); } catch (error) {
  element('error').hidden=false;
  element('error').textContent='تعذّر تحميل صور عالم القوافل.';
  throw error;
}
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = T.PCFSoftShadowMap;
const scene = new T.Scene();
scene.background = new T.Color('#c4dfe1');
scene.fog = new T.FogExp2('#c5d4bc', .0066);
const camera = new T.PerspectiveCamera(62, 1, .12, 470);
const light = new T.DirectionalLight('#fff0bd', 1.88);
light.position.set(-34, 45, 4);
light.castShadow = true;
light.shadow.mapSize.set(1024, 1024);
Object.assign(light.shadow.camera, {left:-38,right:38,top:38,bottom:-38,near:1,far:112});
light.shadow.bias = -.0002;
light.shadow.normalBias = .045;
scene.add(light, light.target, new T.HemisphereLight('#e0e9f2', '#554430', 1.33));
const clock = new T.Clock();

const sky = new T.Mesh(new T.SphereGeometry(431, 30, 15), new T.ShaderMaterial({
  side: T.BackSide, depthWrite: false, uniforms: {},
  vertexShader: `
    varying vec3 skyPoint;
    void main(){skyPoint=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}
  `,
  fragmentShader: `
    varying vec3 skyPoint;
    float hash(vec2 p){return fract(sin(dot(p,vec2(128.2,372.7)))*43241.9);}
    float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
      return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+1.),f.x),f.y);}
    float cloud(vec2 p){float f=0.,a=.54;
      for(int i=0;i<5;i++){f+=noise(p)*a;p=p*2.03+1.3;a*=.48;}return f;}
    void main(){
      vec3 p=normalize(skyPoint);
      float up=max(p.y,0.);
      vec3 skyColor=mix(vec3(.76,.84,.76),vec3(.34,.61,.77),smoothstep(0.,.85,up));
      vec2 uv=p.xz/(max(.01,p.y)+.21)*1.4+vec2(1.9,4.2);
      float cl=cloud(uv);
      float contour=smoothstep(.48,.68,cl)*smoothstep(.045,.23,up);
      skyColor=mix(skyColor,mix(vec3(.73,.79,.81),vec3(1.,.94,.80),smoothstep(.48,.72,cl)),contour*.87);
      float heat=pow(max(0.,dot(p,normalize(vec3(-.68,.35,.65)))),7.);
      skyColor+=vec3(.31,.21,.09)*heat;
      gl_FragColor=vec4(skyColor,1.);
    }
  `,
}));
sky.renderOrder=-100;
scene.add(sky);
const range = T.MathUtils.clamp;
const lerp = T.MathUtils.lerp;
const v = (x=0,y=0,z=0) => new T.Vector3(x,y,z);
const pathX = z => Math.sin(z * .025) * 7 + Math.sin(z * .009) * 16;
function height(x,z) {
  const rough = Math.sin(x * .16) * Math.cos(z * .066) * .62;
  const uplift = Math.min(1, Math.abs(x-pathX(z))/18);
  return Math.sin(z * .029) * 5 + Math.cos(x * .043 - z*.007) * 3 +
    uplift * (rough + 1.1 * Math.cos(x*.19+z*.063)) +
    18 * Math.exp(-((x+95)**2/5000 + (z-180)**2/26000)) +
    15 * Math.exp(-((x-110)**2/6800 + (z-65)**2/21000));
}
let seed = 728813;
function rand() {seed=(Math.imul(1664525,seed)+1013904223)>>>0; return seed/4294967296;}
const groundGeometry=new T.PlaneGeometry(560,740,188,247);
groundGeometry.rotateX(-Math.PI/2);
groundGeometry.translate(0,0,180);
const gp=groundGeometry.attributes.position;
for(let i=0;i<gp.count;i++)gp.setY(i,height(gp.getX(i),gp.getZ(i)));
groundGeometry.computeVertexNormals();
const ground=new T.Mesh(groundGeometry,groundMaterial(landscape));
ground.receiveShadow=true;
scene.add(ground);
const makeShadow=makeShadows(scene);

const simple=(col, misc={})=>new T.MeshStandardMaterial({color:col, roughness:.86,...misc});
const rockGeo = new T.DodecahedronGeometry(1,0);
const color = new T.Color();
const helper=new T.Object3D();
function instanced(geometry,material,count,fill,shadows=false){
  const mesh=new T.InstancedMesh(geometry,material,count);
  for(let i=0;i<count;i++){
    helper.rotation.set(0,0,0); helper.scale.setScalar(1);
    const tint=fill(helper,i);
    helper.updateMatrix(); mesh.setMatrixAt(i,helper.matrix);
    if(tint) mesh.setColorAt(i,tint);
  }
  mesh.receiveShadow=true; mesh.castShadow=shadows; mesh.instanceMatrix.needsUpdate=true;
  scene.add(mesh); return mesh;
}
const treeLocations=[];
for(let i=0;i<430;i++){
  const z=-50+rand()*530, offset=(rand()<.5?-1:1)*(8+rand()*139);
  if(z<12 && Math.abs(offset)<12)continue;
  const x=pathX(z)+offset;
  treeLocations.push({x,z,y:height(x,z),size:3.1+rand()**1.3*9.4,rot:rand()*Math.PI*2,kind:rand()});
}
// Closer groups establish depth along both sides of the road.
for (const [z,offset,size] of [[9,-7.6,7.3],[16,9,8.4],[21,-11,9],[30,12,7],[36,-9,6],[43,9,8],[51,-12,10],[61,12,9],[69,-8,8],[77,11,7],[90,-10,10],[102,10,8],[116,-9,7],[124,8,8],[136,-10,9]]){
  const x=pathX(z)+offset; treeLocations.push({x,z,y:height(x,z),size,rot:rand()*6.28,kind:rand()});
}
placeForest(scene,landscape,treeLocations,pathX,height,rand);
instanced(rockGeo,simple('#ffffff',{flatShading:true}),420,(o,i)=>{
  const z=-50+rand()*500, x=pathX(z)+(rand()<.5?-1:1)*(3.5+rand()*105),s=.10+rand()**2*1.72;
  o.position.set(x,height(x,z)+s*.19,z);o.scale.set(s,s*.52,s*.68);o.rotation.y=rand()*6;
  return color.set(i%3?'#8d8169':'#a3977b').multiplyScalar(.76+rand()*.4);
},true);

const actor=billboard(scene,landscape,'mount','rear0');
const foot=billboard(scene,landscape,'foot','walk0');
const restingHorse=billboard(scene,landscape,'horse','foot3');
const riderShadow=makeShadow(), horseShadow=makeShadow();

const player={x:pathX(3)+.8,z:3,yaw:0,travelYaw:0,viewYaw:0,reversing:false,mounted:true,speed:0,stroke:0,walk:0,aimed:false,health:100,lastHit:0};
const parked={x:player.x,z:player.z,yaw:0};
const caravan=billboard(scene,landscape,'cart','cart');
const wagonShadow=makeShadow();
let caravanZ=27;
function deer(x,z){
  return {actor:billboard(scene,landscape,'deer','deer0'),shadow:makeShadow(),x,z,
    hunted:false,yaw:-1.1,phase:rand()*6.28};
}
const animals=[deer(pathX(23)-7,23),deer(pathX(38)-11,38),deer(pathX(64)+9,64),
  deer(pathX(123)+7,123),deer(pathX(161)-9,161),deer(pathX(206)+12,206)];
const enemies = [[-8.0,75],[-5.8,82.5]].map(([x,z],index)=>({
  actor:billboard(scene,landscape,'guard','guard0'),shadow:makeShadow(),
  x,z,index,health:100,attack:0,dead:false,
}));
let activeClash=false;
function fight(dt) {
  activeClash=false;
  for(const enemy of enemies){
    if(enemy.dead) continue;
    const dx=player.x-enemy.x,dz=player.z-enemy.z,dist=Math.hypot(dx,dz);
    if(dist<=11){
      activeClash=true;
      if(dist>1.55){
        const movement=Math.min(dist-1.46,dt*(1.55+enemy.index*.42));
        enemy.x+=dx/dist*movement;enemy.z+=dz/dist*movement;
      }else if(elapsed-enemy.attack>1.48){
        enemy.attack=elapsed;
        if(elapsed-player.lastHit>.53){
          player.health=Math.max(0,player.health-13);
          player.lastHit=elapsed;
        }
      }
    }
    const strikeTime=elapsed-enemy.attack;
    const stance=enemy.index*2+(strikeTime<.40?1:0);
    enemy.actor.frame('guard'+stance,enemy.index!==0);
    enemy.actor.sprite.position.set(enemy.x,height(enemy.x,enemy.z),enemy.z);
    enemy.shadow.position.set(enemy.x,height(enemy.x,enemy.z)+.055,enemy.z);
    enemy.shadow.scale.set(1.0,1,1.04);
  }
  const visual=element('vital');
  visual.hidden=!activeClash;
  if(activeClash)element('health').value=player.health;
  if(player.health===0){
    Object.assign(player,{x:parked.x,z:parked.z,yaw:parked.yaw,travelYaw:parked.yaw,
      viewYaw:parked.yaw,reversing:false,mounted:true,health:100,speed:0});
    element('mount').querySelector('span').textContent='نزول';
    note('عاد الفارس إلى حصانه');
  }
}
const routeMaterial=new T.LineDashedMaterial({color:'#ffe59a',dashSize:.65,gapSize:.45,transparent:true,opacity:.84});
const guide=new T.Line(new T.BufferGeometry(),routeMaterial);
guide.visible=false;scene.add(guide);
const bolt=new T.Mesh(new T.CylinderGeometry(.028,.047,.62,6),simple('#7d6744'));
bolt.visible=false;scene.add(bolt);
let arrow=null, hunted=0, following=false, noticeTimer=0;
const keys=new Set();let joy={x:0,y:0}, cameraTurn=0;
function note(value){
  const n=element('toast');n.textContent=value;n.hidden=false;
  clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>n.hidden=true,2500);
}
function mount(){
  if(player.mounted){
    player.yaw=player.travelYaw;
    player.speed=0;player.reversing=false;
    Object.assign(parked,{x:player.x,z:player.z,yaw:player.yaw});player.mounted=false;
    player.x+=Math.cos(player.yaw)*1.27;player.z-=Math.sin(player.yaw)*1.27;
  }else{
    if(Math.hypot(parked.x-player.x,parked.z-player.z)>3.9){note('اقترب من الحصان');return;}
    Object.assign(player,{x:parked.x,z:parked.z,yaw:parked.yaw});player.mounted=true;
  }
  element('mount').querySelector('span').textContent=player.mounted?'نزول':'ركوب';
}
function targetDeer(){
  return animals.filter(a=>!a.hunted).map(a=>{
    const d=Math.hypot(a.x-player.x,a.z-player.z);
    const heading=Math.atan2(a.x-player.x,a.z-player.z);
    return {a,d,offset:Math.abs(Math.atan2(Math.sin(heading-player.yaw),Math.cos(heading-player.yaw)))};
  }).filter(a=>a.d<42 && a.offset<1.02).sort((a,b)=>a.offset*12+a.d-b.offset*12-b.d)[0];
}
function hunt(){
  const target=targetDeer();
  if(!player.aimed){
    player.aimed=true;element('reticle').hidden=false;element('shoot').setAttribute('aria-pressed','true');
    if(target) player.yaw=Math.atan2(target.a.x-player.x,target.a.z-player.z);
    return;
  }
  const from=v(player.x+Math.sin(player.yaw)*.35,height(player.x,player.z)+(player.mounted?2.7:1.35),player.z+Math.cos(player.yaw)*.35);
  let to=v(from.x+Math.sin(player.yaw)*29,from.y-.25,from.z+Math.cos(player.yaw)*29);
  if(target){
    to=v(target.a.x,height(target.a.x,target.a.z)+1.05,target.a.z);
    player.yaw=Math.atan2(to.x-player.x,to.z-player.z);
  }
  arrow={from,to,target:target?.a,elapsed:0,duration:.44+.013*from.distanceTo(to)};
  bolt.visible=true; player.aimed=false;element('reticle').hidden=true;element('shoot').setAttribute('aria-pressed','false');
}
function slash(){
  if(player.stroke>.18)return;
  player.stroke=.65;
  const enemy=enemies.filter(e=>!e.dead&&Math.hypot(e.x-player.x,e.z-player.z)<2.65)
    .sort((a,b)=>Math.hypot(a.x-player.x,a.z-player.z)-Math.hypot(b.x-player.x,b.z-player.z))[0];
  if(!enemy)return;
  player.yaw=Math.atan2(enemy.x-player.x,enemy.z-player.z);
  enemy.health-=34;
  if(enemy.health>0)return;
  enemy.dead=true;
  enemy.actor.sprite.visible=false;
  enemy.shadow.visible=false;
  note('صدّ الفارس الهجوم');
}
element('mount').addEventListener('click',mount);
element('shoot').addEventListener('click',hunt);
element('blade').addEventListener('click',slash);
element('track').addEventListener('click',()=>{
  following=!following;guide.visible=following;
  element('track').setAttribute('aria-pressed',String(following));
  element('trail-label').textContent=following?'إخفاء خط القافلة':'تتبّع القافلة';
});
window.addEventListener('keydown',e=>{
  const k=e.key.toLowerCase();
  if(['w','a','s','d','arrowup','arrowdown','arrowleft','arrowright',' '].includes(k))e.preventDefault();
  keys.add(k);
  if(e.repeat)return;
  if(k==='e')mount();if(k==='f')hunt();if(k===' ')slash();
});
window.addEventListener('keyup',e=>keys.delete(e.key.toLowerCase()));
window.addEventListener('blur',()=>{keys.clear();joy={x:0,y:0};});
const stick=element('stick'), knob=stick.querySelector('i');
function moveStick(event){
  const r=stick.getBoundingClientRect(), x=(event.clientX-r.left-r.width/2)/32,y=(event.clientY-r.top-r.height/2)/32;
  const norm=Math.max(1,Math.hypot(x,y));joy={x:x/norm,y:y/norm};knob.style.transform=`translate(${joy.x*30}px,${joy.y*30}px)`;
}
stick.addEventListener('pointerdown',e=>{stick.setPointerCapture(e.pointerId);moveStick(e);});
stick.addEventListener('pointermove',e=>{if(stick.hasPointerCapture(e.pointerId))moveStick(e);});
for(const event of ['pointerup','pointercancel','lostpointercapture'])stick.addEventListener(event,()=>{joy={x:0,y:0};knob.style.transform='';});
let look=null;
canvas.addEventListener('pointerdown', e=>{canvas.setPointerCapture(e.pointerId);look={id:e.pointerId,x:e.clientX};});
canvas.addEventListener('pointermove', e=>{
  if(look?.id!==e.pointerId)return;
  cameraTurn=range(cameraTurn+(e.clientX-look.x)*.004,-1.4,1.4);look.x=e.clientX;
});
for(const event of ['pointerup','pointercancel','lostpointercapture'])canvas.addEventListener(event,()=>{look=null;});
function resize(){
  const w=canvas.clientWidth||innerWidth,h=canvas.clientHeight||innerHeight;
  renderer.setSize(w,h,false);camera.aspect=w/h;camera.updateProjectionMatrix();
}
new ResizeObserver(resize).observe(canvas);resize();

const cam=v(player.x-.7,height(player.x,player.z)+3.9,player.z-6.7);
const lookAt=v(player.x,height(player.x,player.z)+1.55,player.z+8);
let elapsed=0, frame=0;
const manualRecording = new URLSearchParams(location.search).has('record');
const has=(a,b)=>keys.has(a)||keys.has(b);
const angleDifference=(target,from)=>Math.atan2(Math.sin(target-from),Math.cos(target-from));
function renderFrame(dt,draw=true){
  elapsed+=dt;frame++;
  const forward=(has('w','arrowup')?1:0)-(has('s','arrowdown')?1:0)-joy.y;
  const steer=(has('d','arrowright')?1:0)-(has('a','arrowleft')?1:0)+joy.x;
  const moving=Math.abs(forward)>.06||Math.abs(steer)>.08;
  const gain=Math.abs(forward)>.05 ? forward : (Math.abs(steer)>.08?.32*Math.abs(steer):0);
  player.yaw-=steer*dt*(player.mounted?1.7:2.35)*(player.aimed?.50:1);
  player.speed=lerp(player.speed,gain*(player.mounted?10.8:4.5)*(player.aimed?.53:1),1-Math.exp(-5*dt));
  const oldX=player.x,oldZ=player.z;
  player.x=range(player.x+Math.sin(player.yaw)*player.speed*dt,-135,135);
  player.z=range(player.z+Math.cos(player.yaw)*player.speed*dt,-32,390);
  const cartX=pathX(caravanZ),dxToCart=player.x-cartX,dzToCart=player.z-caravanZ;
  const separation=Math.hypot(dxToCart,dzToCart);
  if(separation<3.05){
    const angle=separation>.01?Math.atan2(dxToCart,dzToCart):player.yaw+Math.PI;
    player.x=cartX+Math.sin(angle)*3.05;
    player.z=caravanZ+Math.cos(angle)*3.05;
    player.speed*=.45;
  }
  const travel=Math.min(Math.abs(player.speed)*dt,Math.hypot(player.x-oldX,player.z-oldZ));
  player.walk+=travel;
  player.stroke=Math.max(0,player.stroke-dt);
  const py=height(player.x,player.z);
  const stepping=Math.abs(player.speed)>.70 && travel>.001;
  const reversing=stepping && player.speed<0;
  const recenter=stepping && reversing!==player.reversing;
  if(stepping){
    player.reversing=reversing;
    player.travelYaw=player.yaw+(reversing?Math.PI:0);
  }else if(player.aimed || player.stroke>0 || Math.abs(steer)>.08){
    player.travelYaw=player.yaw;
  }
  if(moving&&!look)cameraTurn=lerp(cameraTurn,0,dt*3.2);
  const desiredView=player.travelYaw+cameraTurn;
  if(recenter) {
    player.viewYaw=desiredView;
  } else {
    player.viewYaw+=angleDifference(desiredView,player.viewYaw)*(1-Math.exp(-12*dt));
  }
  const visualAngle=angleDifference(player.viewYaw,player.travelYaw);
  const sideView=Math.abs(visualAngle)>1.03;
  const stride=player.mounted?3.45:1.70;
  const gait=stepping?Math.floor(player.walk*4/stride)%4:0;
  const rise=stepping?Math.sin(player.walk*4*Math.PI/stride)*.017:0;
  actor.sprite.visible=player.mounted;
  foot.sprite.visible=!player.mounted;
  restingHorse.sprite.visible=!player.mounted;
  horseShadow.visible=!player.mounted;
  if(player.mounted){
    actor.frame(sideView?'mount'+(2+Math.floor(gait/2)):'rear'+gait,sideView&&visualAngle>0);
    actor.sprite.position.set(player.x,py+rise,player.z);
    actor.sprite.material.rotation=0;
  }else{
    foot.frame(player.aimed?'foot1':player.stroke>0?'foot2':'walk'+gait);
    foot.sprite.position.set(player.x,py+rise,player.z);
    restingHorse.sprite.position.set(parked.x,height(parked.x,parked.z),parked.z);
    horseShadow.position.set(parked.x,height(parked.x,parked.z)+.06,parked.z);
    horseShadow.scale.set(1.34,1,2.48);
  }
  riderShadow.position.set(player.x,py+.055,player.z);
  riderShadow.scale.set(player.mounted?1.80:1.12,1,player.mounted?2.67:1.15);
  const yaw=player.viewYaw;
  const gap=player.mounted?6.2:5;
  const fx=Math.sin(yaw),fz=Math.cos(yaw);
  const sideOffset=stepping?.22:.38;
  const camX=player.x-fx*gap-sideOffset*Math.cos(yaw),camZ=player.z-fz*gap+sideOffset*Math.sin(yaw);
  const blend=recenter?1:1-Math.exp(-8.8*dt);
  cam.lerp(v(camX,Math.max(py,height(camX,camZ))+(player.mounted?3.87:2.99),camZ),blend);
  lookAt.lerp(v(player.x+fx*7,py+(player.mounted?1.85:1.54),player.z+fz*7),blend);
  camera.position.copy(cam);camera.lookAt(lookAt);sky.position.copy(cam);
  light.position.set(player.x-34,py+45,player.z+4);light.target.position.set(player.x,py,player.z+9);

  caravanZ+=dt*2.85; if(caravanZ>422)caravanZ=-9;
  const cx=pathX(caravanZ);
  caravan.sprite.position.set(cx,height(cx,caravanZ)+Math.sin(elapsed*5.2)*.021,caravanZ);
  wagonShadow.position.set(cx,height(cx,caravanZ)+.05,caravanZ);
  wagonShadow.scale.set(4.1,1,5.45);
  for(const a of animals){
    if(a.hunted) continue;
    const n=Math.hypot(a.x-player.x,a.z-player.z);

    let pace=.22;
    if(n<5.2 && !player.aimed){a.yaw=Math.atan2(a.x-player.x,a.z-player.z);pace=2.3;}
    else a.yaw+=Math.sin(elapsed*.43+a.phase)*dt*.26;
    a.x+=Math.sin(a.yaw)*dt*pace;a.z+=Math.cos(a.yaw)*dt*pace;
    const ground=height(a.x,a.z);
    a.actor.frame(Math.sin(elapsed*(pace>1?7:2)+a.phase)>0?'deer0':'deer1',Math.sin(a.yaw)<0);
    a.actor.sprite.position.set(a.x,ground,a.z);
    a.shadow.position.set(a.x,ground+.055,a.z);a.shadow.scale.set(1.11,1,1.62);
  }
  fight(dt);
  if(arrow){
    arrow.elapsed+=dt;
    const p=range(arrow.elapsed/arrow.duration,0,1);
    bolt.position.copy(arrow.from).lerp(arrow.to,p);bolt.position.y+=Math.sin(Math.PI*p)*.7;
    bolt.quaternion.setFromUnitVectors(v(0,1,0),arrow.to.clone().sub(arrow.from).normalize());
    if(p===1){
      const target=arrow.target;
      if(target && !target.hunted){
        target.hunted=true; hunted++;target.actor.sprite.visible=false;target.shadow.visible=false;
        element('counter').textContent=hunted.toLocaleString('ar');note('تم الصيد');
      }else note('مرّ السهم بجانب الهدف');
      bolt.visible=false;arrow=null;
    }
  }
  if(frame%8===0){
    element('distance').textContent=`${Math.round(Math.hypot(cx-player.x,caravanZ-player.z)).toLocaleString('ar')} م`;
    if(following){
      const points=[v(player.x,py+.09,player.z)];
      for(let i=1;i<=35;i++){
        const t=i/35,z=lerp(player.z,caravanZ,t),x=lerp(lerp(player.x,pathX(z),Math.min(t*5,1)),cx,t**6);
        points.push(v(x,height(x,z)+.13,z));
      }
      guide.geometry.dispose();guide.geometry=new T.BufferGeometry().setFromPoints(points); guide.computeLineDistances();
    }
  }
  if(draw)renderer.render(scene,camera);
}
function animate(){
  requestAnimationFrame(animate);
  renderFrame(Math.min(clock.getDelta(),.045));
}
if(manualRecording){
  window.captureStep=(seconds,draw=true)=>renderFrame(Math.min(.06,seconds),draw);
  window.captureInput=(x,y)=>{joy={x,y};};
  window.captureState=()=>({x:player.x,z:player.z,heading:player.yaw,mounted:player.mounted,
    following,aimed:player.aimed,hunted,caravanZ,travelYaw:player.travelYaw,viewYaw:player.viewYaw,
    actorFrame:player.mounted?actor.currentFrame:foot.currentFrame,guards:enemies.map(e=>e.actor.currentFrame),health:player.health,enemies:enemies.map(e=>e.health),road:pathX(player.z+10),wagonX:pathX(caravanZ),nearest:targetDeer()?.d??null});
  renderFrame(0);
}else{
  animate();
}
element('mount').querySelector('span').textContent='نزول';
document.documentElement.dataset.ready='true';
