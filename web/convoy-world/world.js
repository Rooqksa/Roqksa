import * as T from './vendor/three.module.min.js';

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
renderer.toneMappingExposure = 1.2;
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = T.PCFSoftShadowMap;
const scene = new T.Scene();
scene.background = new T.Color('#c4dfe1');
scene.fog = new T.FogExp2('#c5d4bc', .0066);
const camera = new T.PerspectiveCamera(62, 1, .12, 470);
const light = new T.DirectionalLight('#fff0bd', 2.42);
light.position.set(-34, 45, 4);
light.castShadow = true;
light.shadow.mapSize.set(1024, 1024);
Object.assign(light.shadow.camera, {left:-38,right:38,top:38,bottom:-38,near:1,far:112});
light.shadow.bias = -.0002;
light.shadow.normalBias = .045;
scene.add(light, light.target, new T.HemisphereLight('#dfedf6', '#554430', 2.05));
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
function mixNoise(x,z){return (Math.sin(x*12.9898+z*78.233)*43758.5453)%1;}

const groundGeometry = new T.PlaneGeometry(560,740,188,247);
groundGeometry.rotateX(-Math.PI/2);
groundGeometry.translate(0,0,180);
const gp = groundGeometry.attributes.position, groundColors=[];
const grassGround=new T.Color('#727b45'), clover=new T.Color('#9a8844');
const soil=new T.Color('#9d7756'), edge=new T.Color('#a8925d');
const color = new T.Color();
for(let i=0;i<gp.count;i++){
  const x=gp.getX(i), z=gp.getZ(i), d=Math.abs(x-pathX(z)), haze=(Math.sin(x*.38)*Math.sin(z*.29)+1)*.5;
  gp.setY(i,height(x,z));
  color.copy(grassGround).lerp(clover,.25+haze*.53);
  if(d<10) color.lerp(edge,range((10-d)/6,0,.75));
  if(d<5.2) color.lerp(soil,range((5.2-d)/1.3,0,1));
  const rut=Math.min(Math.abs(d-1.62),Math.abs(d-2.08));
  if(rut<.21) color.multiplyScalar(.86);
  color.multiplyScalar(.84+.23*(mixNoise(x,z)+1)*.5);
  groundColors.push(color.r,color.g,color.b);
}
groundGeometry.setAttribute('color',new T.Float32BufferAttribute(groundColors,3));
groundGeometry.computeVertexNormals();
function soilTexture() {
  const tile=document.createElement('canvas');tile.width=tile.height=256;
  const ctx=tile.getContext('2d'), pixels=ctx.createImageData(256,256);
  for(let y=0;y<256;y++)for(let x=0;x<256;x++){
    const n=(rand()-.5)*43, wave=16*Math.sin(x*.057+y*.027)*Math.sin(y*.112-x*.017);
    const color=range(205+n+wave+rand()*19,132,245);
    const i=(x+y*256)*4;pixels.data.set([color,color*.979,color*.924,255],i);
  }
  ctx.putImageData(pixels,0,0);
  for(let i=0;i<1050;i++){
    const x=rand()*256,y=rand()*256,r=rand()**3*3.7+.3;
    ctx.fillStyle=i%6?'#514b404e':'#fff5c47f';ctx.beginPath();
    ctx.ellipse(x,y,r,r*.62,rand()*Math.PI,0,Math.PI*2);ctx.fill();
  }
  const texture=new T.CanvasTexture(tile);
  texture.wrapS=texture.wrapT=T.RepeatWrapping;texture.repeat.set(134,176);
  texture.anisotropy=Math.min(6,renderer.capabilities.getMaxAnisotropy());texture.colorSpace=T.SRGBColorSpace;
  return texture;
}
const soilMap=soilTexture();
const ground=new T.Mesh(groundGeometry,new T.MeshStandardMaterial({vertexColors:true,roughness:.96,map:soilMap,bumpMap:soilMap,bumpScale:.26}));
ground.receiveShadow=true; scene.add(ground);

const simple=(col, misc={})=>new T.MeshStandardMaterial({color:col, roughness:.86,...misc});
const unitSphere = new T.SphereGeometry(1,14,9);
const branchGeo = new T.CylinderGeometry(.63,1,1,7);
const rockGeo = new T.DodecahedronGeometry(1,0);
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
const rawWood=new T.Color('#5b4935'), leaf=new T.Color('#425a37'), wheatLeaf=new T.Color('#95874d');
instanced(branchGeo,simple('#ffffff'),treeLocations.length,(o,i)=>{
  const t=treeLocations[i];o.position.set(t.x,t.y+t.size*.44,t.z);o.scale.set(t.size*.038,t.size*.88,t.size*.041);
  o.rotation.z=(t.kind-.5)*.12; return color.copy(rawWood).multiplyScalar(.86+t.kind*.32);
},true);
const boughs=treeLocations.flatMap(t=>[0,1,2].map(k=>({t,k})));
instanced(branchGeo,simple('#ffffff'),boughs.length,(o,i)=>{
  const {t,k}=boughs[i];const a=t.rot+2.1*k;const base=v(t.x,t.y+t.size*.43,t.z);
  const end=v(t.x+Math.cos(a)*t.size*.26,t.y+t.size*.76,t.z+Math.sin(a)*t.size*.26);
  o.position.copy(base).lerp(end,.5); const d=end.sub(base);o.quaternion.setFromUnitVectors(v(0,1,0),d.clone().normalize());
  o.scale.set(t.size*.033,d.length(),t.size*.028);return color.copy(rawWood);
},true);
const leavesGeo=new T.IcosahedronGeometry(1,1);
const clusters=treeLocations.flatMap(t=>Array.from({length:Math.abs(t.x-pathX(t.z))<46 && t.z<210?15:7},(_,k)=>({t,k})));
instanced(leavesGeo,simple('#ffffff',{flatShading:true}),clusters.length,(o,i)=>{
  const {t,k}=clusters[i];const ring=k*.97+t.rot, r=k===0?0:(.12+(k%7)*.036)*t.size;
  const broad=.135+(k%4)*.026, lift=k===0?.94:.67+(k%7)*.038;
  o.position.set(t.x+Math.cos(ring)*r,t.y+t.size*lift,t.z+Math.sin(ring)*r);
  o.scale.set(t.size*broad,t.size*(.107+(k%4)*.024),t.size*broad*.94);
  o.rotation.set(k*.5,t.rot,k*.16);
  return color.copy(leaf).lerp(wheatLeaf,t.kind*.78).multiplyScalar(.82+(k%5)*.075);
},true);

const blade=new T.BufferGeometry();
blade.setAttribute('position',new T.Float32BufferAttribute([
  -.08,0,0, .04,0,.01, -.04,.24,.04, .04,0,.01,.03,.53,.13,-.04,.24,.04,
  -.045,0,.025,.07,0,-.02,.095,.32,-.068,.07,0,-.02,.17,.47,-.09,.095,.32,-.068,
  -.02,0,.05,.11,0,.025,.051,.2,.055,.11,0,.025,.235,.35,.1,.051,.2,.055,
],3)); blade.computeVertexNormals();
instanced(blade,simple('#ffffff',{side:T.DoubleSide}),33000,(o,i)=>{
  const z=-25+rand()*335, spread=i<18000?38:100;
  const d=(4.9+rand()*spread)*(rand()<.5?-1:1),x=pathX(z)+d;
  const size=.24+rand()**1.65*2;
  o.position.set(x,height(x,z),z);o.scale.set(size,size*(.85+Math.sin(x*.22+z*.04)*.16),size);
  o.rotation.y=rand()*6.28;
  return color.set(rand()<.27?'#8c7948':'#72814b').lerp(new T.Color('#c5a96b'),rand()*.57);
});
instanced(leavesGeo,simple('#ffffff',{flatShading:true}),630,(o,i)=>{
  const z=-45+rand()*540, x=pathX(z)+(rand()<.5?-1:1)*(5.1+rand()*107);
  const s=.16+rand()**2*1.5;o.position.set(x,height(x,z)+s*.17,z);o.scale.set(s,s*.45,s*.84);
  o.rotation.y=rand()*6.28;return color.set(i%3?'#505d32':'#9d8140').multiplyScalar(.95+rand()*.5);
},true);
instanced(rockGeo,simple('#ffffff',{flatShading:true}),420,(o,i)=>{
  const z=-50+rand()*500, x=pathX(z)+(rand()<.5?-1:1)*(3.5+rand()*105),s=.10+rand()**2*1.72;
  o.position.set(x,height(x,z)+s*.19,z);o.scale.set(s,s*.52,s*.68);o.rotation.y=rand()*6;
  return color.set(i%3?'#8d8169':'#a3977b').multiplyScalar(.76+rand()*.4);
},true);

// Tall dry grass and flower clusters line the packed earth without blocking the route.
const flowerColors=['#aa632c','#a96649','#7c563a','#d9a54f'];
instanced(leavesGeo,simple('#ffffff',{flatShading:true}),800,(o,i)=>{
  const z=-8+rand()*189,x=pathX(z)+(rand()<.5?-1:1)*(4.55+rand()*12);
  const s=.07+rand()*.26;o.position.set(x,height(x,z)+s*.82,z);o.scale.set(s,s*.32,s*.79);
  return color.set(flowerColors[i%flowerColors.length]).multiplyScalar(.82+rand()*.45);
});
function mesh(geo,mat,p,x,y,z,sx,sy,sz,shadow=true){
  const o=new T.Mesh(geo,mat);o.position.set(x,y,z);o.scale.set(sx,sy,sz);o.castShadow=shadow;o.receiveShadow=true;p.add(o);return o;
}
const sphere=(m,p,x,y,z,sx,sy,sz)=>mesh(unitSphere,m,p,x,y,z,sx,sy,sz);
const boxGeo=new T.BoxGeometry(1,1,1);
const box=(m,p,x,y,z,sx,sy,sz)=>mesh(boxGeo,m,p,x,y,z,sx,sy,sz);
const limbGeo=new T.CylinderGeometry(.9,1,1,10);
function bar(mat, p, a, b, width){
  const d=b.clone().sub(a),middle=a.clone().lerp(b,.5);
  const o=mesh(limbGeo,mat,p,middle.x,middle.y,middle.z,width,d.length(),width);
  o.quaternion.setFromUnitVectors(v(0,1,0),d.normalize());return o;
}
const leather=simple('#492921'), straps=simple('#231e1c'), iron=simple('#655d53',{metalness:.54,roughness:.45});
const brightSteel=simple('#82827b',{metalness:.6,roughness:.32});
const bronze=simple('#cb9d50',{metalness:.6,roughness:.37});
const obsidian=simple('#231917'), white=simple('#e9ddbe'), red=simple('#8c201d');
const skin=simple('#b58361'), cloakMat=simple('#163e3b',{side:T.DoubleSide,roughness:.87});
function horse(coatColor, fireHorse=false){
  const root=new T.Group(), body=new T.Group();
  root.add(body);
  const coat=simple(coatColor), mane=simple(fireHorse?'#d4b28d':'#2d1c16');
  sphere(coat,body,0,1.35,-.14,.40,.36,.83);
  sphere(coat,body,0,1.41,.43,.43,.42,.44); sphere(coat,body,0,1.42,-.73,.42,.43,.47);
  const neck=sphere(coat,body,0,1.66,.61,.25,.61,.30); neck.rotation.x=.58;
  const crest=sphere(mane,body,0,1.72,.38,.20,.43,.16);crest.rotation.x=.58;
  const skull=sphere(coat,body,0,2.02,.90,.24,.24,.40);skull.rotation.x=-.5;
  sphere(coat,body,0,1.87,1.13,.20,.19,.32); sphere(mane,body,0,1.80,1.26,.19,.145,.19);
  for(const s of [-1,1]){
    mesh(new T.ConeGeometry(.09,.32,7),coat,body,s*.13,2.26,.765,1,1,1).rotation.x=.15;
    sphere(obsidian,body,s*.203,2.03,1.00,.043,.041,.052);
    sphere(bronze,body,s*.214,1.87,1.16,.03,.045,.043);
    bar(straps,body,v(s*.224,2.12,.85),v(s*.209,1.82,1.18),.028);
    bar(fireHorse?bronze:straps,body,v(s*.22,1.82,1.18),v(s*.32,1.49,.37),.014);
  }
  box(fireHorse?red:cloakMat,body,0,1.56,-.22,.81,.14,.70);
  for (const s of [-1,1]){
    box(fireHorse?red:cloakMat,body,s*.35,1.39,-.17,.048,.42,.48);
    box(bronze,body,s*.376,1.18,-.17,.027,.033,.48);
  }
  const saddle=sphere(leather,body,0,1.64,-.23,.315,.16,.39);
  saddle.rotation.y=.02;
  const tail=new T.Group();tail.position.set(0,1.48,-1.04);body.add(tail);
  sphere(mane,tail,0,-.22,-.18,.115,.39,.22).rotation.x=-.47;
  const legs=[];
  for(const s of [-1,1])for(const f of [-1,1]){
    const hip=new T.Group();hip.position.set(s*.27,1.33,f*.58);body.add(hip);
    const hock=new T.Group();hock.position.set(0,-.40,-.025);hip.add(hock);
    sphere(coat,hip,0,-.16,0,.14,.28,.13);
    sphere(coat,hock,0,-.205,0,.072,.24,.082);
    sphere(obsidian,hock,0,-.41,.038,.108,.07,.13);
    legs.push({hip,hock,phase:(s===f?0:Math.PI)+(f<0?.67:0)});
  }
  return {root,body,tail,legs};
}
function rider(){
  const group=new T.Group();
  const hips=sphere(iron,group,0,.46,-.21,.27,.21,.22);
  hips.rotation.x=.12;
  sphere(leather,group,0,.80,-.17,.32,.44,.201);
  const chest=sphere(brightSteel,group,0,.89,-.09,.31,.30,.146);
  chest.rotation.x=-.1;
  sphere(iron,group,0,1.20,-.12,.122,.125,.135);
  sphere(skin,group,0,1.34,-.092,.15,.19,.14);
  const helmet=sphere(iron,group,0,1.42,-.13,.174,.183,.174);
  helmet.rotation.x=.11;
  sphere(bronze,group,0,1.40,-.09,.176,.048,.166);
  mesh(new T.ConeGeometry(.047,.17,7),bronze,group,0,1.63,-.14,1,1,1);
  const footLegs=[];
  const saddleLegs=new T.Group();group.add(saddleLegs);
  for(const s of [-1,1]){
    const shoulder=sphere(bronze,group,s*.30,.985,-.14,.165,.13,.20);
    shoulder.rotation.z=s*.3;
    bar(iron,group,v(s*.31,.96,-.15),v(s*.39,.67,.04),.098);
    bar(brightSteel,group,v(s*.39,.67,.04),v(s*.30,.65,.31),.075);
    sphere(leather,group,s*.30,.66,.33,.075,.075,.09);
    bar(iron,saddleLegs,v(s*.18,.47,-.21),v(s*.37,.19,-.04),.107);
    bar(leather,saddleLegs,v(s*.37,.19,-.04),v(s*.40,-.17,-.12),.09);
    sphere(leather,saddleLegs,s*.41,-.17,-.04,.095,.09,.15);
    const onFoot=new T.Group();
    onFoot.position.set(s*.135,.48,-.17);
    group.add(onFoot);
    bar(iron,onFoot,v(),v(0,-.31,.013),.107);
    bar(leather,onFoot,v(0,-.30,.013),v(0,-.56,-.021),.082);
    sphere(leather,onFoot,0,-.56,.056,.094,.083,.14);
    footLegs.push({root:onFoot,side:s});
  }
  const capeGeo=new T.PlaneGeometry(.69,.79,5,7);
  const cape=new T.Mesh(capeGeo,cloakMat);cape.position.set(0,.56,-.35);cape.rotation.x=-.14;cape.castShadow=true;group.add(cape);
  const base=capeGeo.attributes.position.array.slice();
  bar(bronze,group,v(-.305,.91,-.38),v(-.36,.20,-.52),.011);
  bar(bronze,group,v(.305,.91,-.38),v(.36,.20,-.52),.011);
  const shield=new T.Group();shield.position.set(-.31,.66,-.34);shield.rotation.z=-.4;group.add(shield);
  sphere(bronze,shield,0,0,0,.205,.257,.073);
  sphere(cloakMat,shield,0,0,-.045,.17,.224,.045);
  sphere(bronze,shield,0,0,-.088,.046,.056,.025);
  const swordPivot=new T.Group();swordPivot.position.set(.37,.69,.05);group.add(swordPivot);
  bar(bronze,swordPivot,v(-.077,.19,0),v(.077,.19,0),.018);
  const sword=box(brightSteel,swordPivot,0,.50,0,.081,.62,.024);
  sword.rotation.z=-.1;
  const bow=new T.Group();bow.position.set(.39,.81,.24);group.add(bow);
  const curve=new T.CatmullRomCurve3([v(0,-.37,.02),v(.16,-.19,.07),v(.21,0,.09),v(.16,.19,.07),v(0,.37,.02)]);
  mesh(new T.TubeGeometry(curve,15,.023,6,false),bronze,bow,0,0,0,1,1,1);
  bar(white,bow,v(0,-.37,.02),v(0,.37,.02),.007);
  return {root:group,cape,base,swordPivot,footLegs,saddleLegs,bow};
}
const playerHorse=horse('#8b543a');
scene.add(playerHorse.root);
const playerRider=rider(); playerRider.root.position.set(0,1.48,-.02);scene.add(playerRider.root);
const player={x:pathX(3)+.8,z:3,yaw:0,mounted:true,speed:0,stroke:0,walk:0,aimed:false,health:100,lastHit:0};
const parked={x:player.x,z:player.z,yaw:0};
function horsePose(model, gait, speed, era){
  const step=Math.sin(gait);
  model.body.position.y=(speed>.25 ? Math.abs(step)*.08 : Math.sin(era*2)*.008);
  model.tail.rotation.y=Math.sin(era*4)*.15;
  for(const {hip,hock,phase} of model.legs){
    const angle=Math.sin(gait+phase);
    hip.rotation.x=angle*speed*.60;
    hock.rotation.x=Math.max(0,-angle)*speed*.64;
  }
}

function wagon(){
  const t=new T.Group();
  const oak=simple('#6e3825'), roof=simple('#6b1718'), carpet=simple('#143e39');
  const gold=simple('#f3b945',{metalness:.35,roughness:.36,emissive:'#b67523',emissiveIntensity:.31});
  box(oak,t,0,.83,-.19,1.72,.83,2.49);
  box(red,t,0,1.30,-.23,1.61,.27,2.44);
  for(const side of [-1,1]){
    box(gold,t,side*.87,1.37,-.24,.061,.073,2.46);
    box(gold,t,side*.87,.78,-.24,.065,.073,2.46);
    for(let i=0;i<5;i++){
      const z=-1.31+i*.51;
      box(gold,t,side*.872,1.07,z,.045,.56,.03);
      const pane=box(carpet,t,side*.874,1.05,z+.24,.044,.30,.21);
      pane.rotation.x=Math.PI*.25;
      sphere(gold,t,side*.907,1.05,z+.24,.024,.058,.056);
    }
  }
  sphere(roof,t,0,2.23,-.18,.91,.51,1.32);
  box(red,t,0,2.13,-.18,1.81,.43,2.58);
  box(gold,t,0,2.12,-.18,1.86,.039,2.62);
  box(gold,t,0,1.91,-.18,1.84,.045,2.61);
  box(carpet,t,0,2.10,-1.515,1.63,.35,.035);
  for(const x of [-.79,.79])for(const z of [-1.17,.92]){
    box(gold,t,x,1.75,z,.036,1.12,.036);
    sphere(gold,t,x,2.29,z,.045,.079,.045);
    sphere(new T.MeshStandardMaterial({color:'#ffcc61',emissive:'#ffa42d',emissiveIntensity:1.8}),t,x,1.93,z,.08,.125,.08);
  }
  const sign=document.createElement('canvas');sign.width=640;sign.height=145;
  const c=sign.getContext('2d');c.fillStyle='#771f1e';c.fillRect(0,0,640,145);
  c.lineWidth=9;c.strokeStyle='#d8a956';c.strokeRect(8,8,624,129);c.font='bold 91px Tahoma, Arial';
  c.fillStyle='#f4d17e';c.textAlign='center';c.textBaseline='middle';c.fillText('الملك روق',320,78);
  const tex=new T.CanvasTexture(sign);tex.colorSpace=T.SRGBColorSpace;
  const banner=new T.Mesh(new T.PlaneGeometry(1.57,.355),new T.MeshBasicMaterial({map:tex,side:T.DoubleSide}));
  banner.position.set(0,2.11,-1.55);banner.rotation.y=Math.PI;t.add(banner);
  for (const side of [-1,1]){
    const flag=new T.Mesh(new T.PlaneGeometry(.48,.30),new T.MeshStandardMaterial({color:'#962631',side:T.DoubleSide}));
    flag.position.set(side*.65,2.86,-1.04); t.add(flag);
    bar(gold,t,v(side*.91,2.2,-1.04),v(side*.91,3.04,-1.04),.018);
  }
  const wheels=[];
  for(const side of [-1,1])for(const z of [-1,.77]){
    const w=new T.Group();w.position.set(side*.95,.52,z);w.rotation.y=Math.PI/2;t.add(w);
    const wheel=new T.Group();w.add(wheel);
    const rim=new T.Mesh(new T.TorusGeometry(.485,.065,8,24),oak);rim.castShadow=true;wheel.add(rim);
    const trim=new T.Mesh(new T.TorusGeometry(.505,.021,6,25),gold);trim.position.z=.024;wheel.add(trim);
    sphere(gold,wheel,0,0,0,.105,.105,.125);
    for(let i=0;i<10;i++){
      const a=i*Math.PI/5;
      bar(oak,wheel,v(),v(Math.sin(a)*.46,Math.cos(a)*.46,0),.026);
    }
    wheels.push(wheel);
  }
  for(const side of [-1,1])bar(oak,t,v(side*.55,.88,.98),v(side*.55,1.00,3.14),.035);
  const team=[horse('#e5d9bc',true),horse('#f1e2c6',true)];
  for(let i=0;i<team.length;i++){team[i].root.position.set((i===0?-.55:.55),0,3.04);t.add(team[i].root);}
  scene.add(t);return {root:t,team,wheels};
}
const caravan=wagon();let caravanZ=32;
const fireGeometry=new T.BufferGeometry(), fireCount=88;
const fireData=new Float32Array(fireCount*3), fireColors=new Float32Array(fireCount*3);
const fireItems=Array.from({length:fireCount},(_,i)=>({speed:.55+rand(),phase:rand()*6.28,side:i%2?1:-1,jitter:rand()-.5,col:new T.Color(i%4?'#f5862a':'#ffcf53')}));
function fireTexture(){
  const cvs=document.createElement('canvas');cvs.width=cvs.height=64;
  const cx=cvs.getContext('2d'),g=cx.createRadialGradient(32,32,1,32,32,30);
  g.addColorStop(0,'rgba(255,255,255,1)');g.addColorStop(.30,'rgba(255,223,132,.8)');
  g.addColorStop(.65,'rgba(250,138,42,.4)');g.addColorStop(1,'rgba(250,62,18,0)');
  cx.fillStyle=g;cx.fillRect(0,0,64,64);return new T.CanvasTexture(cvs);
}
for(let i=0;i<fireCount;i++)fireItems[i].col.toArray(fireColors,3*i);
fireGeometry.setAttribute('position',new T.BufferAttribute(fireData,3));
fireGeometry.setAttribute('color',new T.BufferAttribute(fireColors,3));
const flames=new T.Points(fireGeometry,new T.PointsMaterial({size:.28,map:fireTexture(),vertexColors:true,transparent:true,blending:T.AdditiveBlending,depthWrite:false}));
flames.frustumCulled=false;caravan.root.add(flames);

function deer(x,z){
  const root=new T.Group(), coat=simple('#98613e'), pale=simple('#dec292'), antler=simple('#b89561');
  root.position.set(x,height(x,z),z);scene.add(root);
  sphere(coat,root,0,.85,-.07,.23,.28,.56);
  sphere(pale,root,0,.74,-.52,.20,.18,.14);
  const n=sphere(coat,root,0,1.13,.33,.13,.34,.16);n.rotation.x=.27;
  sphere(coat,root,0,1.38,.44,.15,.16,.26);
  sphere(obsidian,root,0,1.31,.66,.09,.074,.093);
  const legs=[];
  for(const s of [-1,1]){
    sphere(pale,root,s*.12,1.47,.38,.13,.065,.11).rotation.z=s*.32;
    sphere(obsidian,root,s*.135,1.43,.52,.031,.037,.036);
    for(const t of [-1,1]){
      const leg=new T.Group();leg.position.set(s*.123,.77,t*.35);root.add(leg);
      bar(coat,leg,v(),v(0,-.40,.055),.059);
      bar(pale,leg,v(0,-.40,.055),v(0,-.72,-.01),.039);
      box(obsidian,leg,0,-.72,.019,.08,.072,.11);
      legs.push({leg,phase:s===t?0:Math.PI});
    }
    let point=v(s*.10,1.47,.33);
    const next=v(s*.23,1.77,.23);
    bar(antler,root,point,next,.025);
    bar(antler,root,next,v(s*.31,2,.05),.019);
    bar(antler,root,next,v(s*.33,1.87,.34),.017);
    bar(antler,root,v(s*.16,1.64,.27),v(s*.17,1.82,.43),.016);
  }
  return {root,x,z,hunted:false,legs,yaw:-1.1,phase:rand()*6.28};
}
const animals=[deer(pathX(23)-7,23),deer(pathX(38)-11,38),deer(pathX(64)+9,64),
  deer(pathX(123)+7,123),deer(pathX(161)-9,161),deer(pathX(206)+12,206)];
const enemies = [[-8.0,75],[-5.8,82.5]].map(([x,z],index)=>{
  const figure=rider();
  figure.root.position.set(x,height(x,z)+.16,z);
  figure.root.scale.setScalar(1.01-index*.065);
  figure.cape.material=simple(index?'#623529':'#592a22',{side:T.DoubleSide});
  figure.saddleLegs.visible=false;figure.bow.visible=false;
  const mark=sphere(red,figure.root,0,1.8,0,.15,.054,.057);mark.visible=false;
  scene.add(figure.root);
  return {figure,x,z,index,health:100,attack:0,dead:false,mark};
});
let activeClash=false;
function fight(dt){
  activeClash=false;
  for(const enemy of enemies){
    if(enemy.dead)continue;
    const {figure}=enemy;
    const dx=player.x-enemy.x,dz=player.z-enemy.z,dist=Math.hypot(dx,dz);
    if(dist>11){enemy.mark.visible=false;continue;}
    activeClash=true;enemy.mark.visible=true;
    figure.root.rotation.y=Math.atan2(dx,dz);
    if(dist>1.55){
      const movement=Math.min(dist-1.46,dt*(1.55+enemy.index*.42));
      enemy.x+=dx/dist*movement;enemy.z+=dz/dist*movement;
      for(const leg of figure.footLegs)leg.root.rotation.x=Math.sin(elapsed*7)*leg.side*.42;
    }else{
      for(const leg of figure.footLegs)leg.root.rotation.x=.06*leg.side;
      if(elapsed-enemy.attack>1.48){
        enemy.attack=elapsed;
        if(elapsed-player.lastHit>.53){
          player.health=Math.max(0,player.health-13);
          player.lastHit=elapsed;
        }
      }
    }
    const strikeTime=elapsed-enemy.attack;
    figure.swordPivot.rotation.set(strikeTime<.38?-Math.sin(strikeTime*11)*1.4:1.6,.45,.31);
    figure.root.position.set(enemy.x,height(enemy.x,enemy.z)+.16,enemy.z);
  }
  const visual=element('vital');
  visual.hidden=!activeClash;
  if(activeClash)element('health').value=player.health;
  if(player.health===0){
    Object.assign(player,{x:parked.x,z:parked.z,yaw:parked.yaw,mounted:true,health:100,speed:0});
    element('mount').querySelector('span').textContent='نزول';
    note('عاد الفارس إلى حصانه');
  }
}
const routeMaterial=new T.LineDashedMaterial({color:'#ffe59a',dashSize:.65,gapSize:.45,transparent:true,opacity:.84});
const guide=new T.Line(new T.BufferGeometry(),routeMaterial);
guide.visible=false;scene.add(guide);
const bolt=new T.Mesh(new T.CylinderGeometry(.028,.047,.62,6),brightSteel);
bolt.visible=false;scene.add(bolt);
let arrow=null, hunted=0, following=false, noticeTimer=0;
const keys=new Set();let joy={x:0,y:0}, cameraTurn=0;
function note(value){
  const n=element('toast');n.textContent=value;n.hidden=false;
  clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>n.hidden=true,2500);
}
function mount(){
  if(player.mounted){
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
  enemy.mark.scale.x=Math.max(.025,enemy.health*.0015);
  if(enemy.health>0)return;
  enemy.dead=true;
  enemy.mark.visible=false;
  enemy.figure.root.rotation.z=-Math.PI/2;
  enemy.figure.root.position.y-=.12;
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
function renderFrame(dt,draw=true){
  elapsed+=dt;frame++;
  const forward=(has('w','arrowup')?1:0)-(has('s','arrowdown')?1:0)-joy.y;
  const steer=(has('d','arrowright')?1:0)-(has('a','arrowleft')?1:0)+joy.x;
  const moving=Math.abs(forward)>.06||Math.abs(steer)>.08;
  const gain=Math.abs(forward)>.05 ? forward : (Math.abs(steer)>.08?.32*Math.abs(steer):0);
  player.yaw-=steer*dt*(player.mounted?1.7:2.35)*(player.aimed?.50:1);
  player.speed=lerp(player.speed,gain*(player.mounted?10.8:4.5)*(player.aimed?.53:1),1-Math.exp(-5*dt));
  player.x=range(player.x+Math.sin(player.yaw)*player.speed*dt,-135,135);
  player.z=range(player.z+Math.cos(player.yaw)*player.speed*dt,-32,390);
  player.walk+=Math.abs(player.speed)*dt*1.6;
  player.stroke=Math.max(0,player.stroke-dt);
  const py=height(player.x,player.z), horsePosition=player.mounted?player:parked;
  playerHorse.root.position.set(horsePosition.x,height(horsePosition.x,horsePosition.z),horsePosition.z);
  playerHorse.root.rotation.y=horsePosition.yaw;
  horsePose(playerHorse,player.walk,player.mounted?Math.min(1,Math.abs(player.speed)/7):.05,elapsed);
  const stride=player.mounted?playerHorse.body.position.y:Math.abs(Math.sin(player.walk))*.075*Math.min(1,Math.abs(player.speed)/2);
  playerRider.root.position.set(player.x,py+(player.mounted?1.60:.18)+stride,player.z);
  playerRider.root.rotation.y=player.yaw;playerRider.root.rotation.x=Math.abs(player.speed)*.006;
  const {cape,base,swordPivot,footLegs,saddleLegs,bow}=playerRider;
  saddleLegs.visible=player.mounted;bow.visible=player.aimed;swordPivot.visible=!player.aimed;
  for(const {root,side} of footLegs){
    root.visible=!player.mounted;
    root.rotation.x=side*Math.cos(player.walk)*Math.min(.57,Math.abs(player.speed)*.22);
  }
  const pp=cape.geometry.attributes.position;
  for(let i=0;i<pp.count;i++){
    const x=base[3*i], y=base[3*i+1], amount=.4-y;
    pp.setXYZ(i,x,y,-amount*(.16+Math.abs(player.speed)*.024)+Math.sin(elapsed*7+x*11+amount*8)*amount*.05);
  }
  pp.needsUpdate=true;
  if(frame%3===0) cape.geometry.computeVertexNormals();
  swordPivot.rotation.set(player.aimed?-1.04:(player.stroke>0?Math.sin(player.stroke*5)*1.9:2.35),
    .49,player.stroke>0?-Math.sin(player.stroke*4)*1.7:.31);
  if(moving&&!look)cameraTurn=lerp(cameraTurn,0,dt*2);
  const yaw=player.yaw+cameraTurn;
  const gap=player.mounted?6.2:5;
  const fx=Math.sin(yaw),fz=Math.cos(yaw);
  const camX=player.x-fx*gap-.62*Math.cos(yaw),camZ=player.z-fz*gap+.62*Math.sin(yaw);
  cam.lerp(v(camX,Math.max(py,height(camX,camZ))+(player.mounted?3.74:2.84),camZ),1-Math.exp(-7*dt));
  lookAt.lerp(v(player.x+fx*7,py+(player.mounted?1.66:1.35),player.z+fz*7),1-Math.exp(-7*dt));
  camera.position.copy(cam);camera.lookAt(lookAt);sky.position.copy(cam);
  light.position.set(player.x-34,py+45,player.z+4);light.target.position.set(player.x,py,player.z+9);

  caravanZ+=dt*2.85; if(caravanZ>422)caravanZ=-9;
  const cx=pathX(caravanZ); const turn=Math.atan2(pathX(caravanZ+.25)-cx,.25);
  caravan.root.position.set(cx,height(cx,caravanZ),caravanZ);
  caravan.root.rotation.set(.022*Math.cos(caravanZ*.029),turn,.029*Math.cos(caravanZ*.13));
  for(const wheel of caravan.wheels)wheel.rotation.z=elapsed*5.65;
  for(let i=0;i<caravan.team.length;i++)horsePose(caravan.team[i],elapsed*7.6+i*.5,.67,elapsed);
  for(let i=0;i<fireItems.length;i++){
    const p=fireItems[i], g=(elapsed*p.speed+p.phase)%1, offset=i%3===0;
    fireData[3*i]=p.side*.55+p.jitter*(g+.3)*.67;
    fireData[3*i+1]=offset?.08+g*.28:1.81+g*.34+Math.sin(elapsed*11+p.phase)*.09;
    fireData[3*i+2]=(offset?3.6:3.85)-g*(offset?.93:1.44);
  }
  fireGeometry.attributes.position.needsUpdate=true;
  for(const a of animals){
    if(a.hunted) continue;
    const n=Math.hypot(a.x-player.x,a.z-player.z);
    a.root.rotation.y=a.yaw;
    let pace=.22;
    if(n<5.2 && !player.aimed){a.yaw=Math.atan2(a.x-player.x,a.z-player.z);pace=2.3;}
    else a.yaw+=Math.sin(elapsed*.43+a.phase)*dt*.26;
    a.x+=Math.sin(a.yaw)*dt*pace;a.z+=Math.cos(a.yaw)*dt*pace;
    a.root.position.set(a.x,height(a.x,a.z),a.z);
    for(const {leg,phase} of a.legs)leg.rotation.x=Math.sin(elapsed*(pace>1?8:2)+a.phase+phase)*(pace>1?.61:.14);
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
        target.hunted=true; hunted++;target.root.visible=false;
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
  window.captureState=()=>({x:player.x,z:player.z,heading:player.yaw,mounted:player.mounted,
    following,aimed:player.aimed,hunted,caravanZ,health:player.health,enemies:enemies.map(e=>e.health),nearest:targetDeer()?.d??null});
  renderFrame(0);
}else{
  animate();
}
element('mount').querySelector('span').textContent='نزول';
document.documentElement.dataset.ready='true';
