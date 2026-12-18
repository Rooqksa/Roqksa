import * as T from './vendor/three.module.min.js';

const dimensions = {mount: 2.84, foot: 1.98, horse: 2.02, cart: 3.72, deer: 1.53, guard: 2.04};

export async function loadScenery(renderer) {
  const gaits = ['whiteWalk','whiteSide','whiteRear','whiteRun','whiteFoot'];
  const identifiers = [...gaits.flatMap(gait=>[0,1,2,3].map(step=>gait+step)),
    'whiteHorse','mountBow','mountSword','footBow','footSword',
    'cart','tree0','tree1','brush0','brush1','dirt','grass','deer0','deer1','guard0','guard1','guard2','guard3'];
  const loader = new T.TextureLoader();
  const maps = Object.fromEntries(await Promise.all(identifiers.map(async id => {
    const texture = await loader.loadAsync(`./real/${id}.webp`);
    texture.colorSpace = T.SRGBColorSpace;
    texture.anisotropy = Math.min(6,renderer.capabilities.getMaxAnisotropy());
    return [id, texture];
  })));
  for(const kind of ['dirt','grass']){
    maps[kind].wrapS=maps[kind].wrapT=T.RepeatWrapping;
  }
  return maps;
}

export function groundMaterial(maps) {
  const material=new T.MeshStandardMaterial({color:'#d7c9ae',roughness:.96,map:maps.dirt});
  material.onBeforeCompile=shader=>{
    shader.uniforms.forestTexture={value:maps.grass};
    shader.vertexShader='varying vec2 valleyXZ;\n'+shader.vertexShader.replace('#include <begin_vertex>',
      '#include <begin_vertex>\nvalleyXZ=position.xz;');
    shader.fragmentShader='varying vec2 valleyXZ;\nuniform sampler2D forestTexture;\n'+shader.fragmentShader.replace('#include <map_fragment>',`
      float center=sin(valleyXZ.y*.025)*7.0+sin(valleyXZ.y*.009)*16.0;
      float wave=sin(valleyXZ.y*.86)*.31+cos(valleyXZ.y*.28)*.27;
      float edgeDistance=abs(valleyXZ.x-center);
      float forest=smoothstep(4.6+wave,7.3+wave,edgeDistance);
      vec2 sampleUv=valleyXZ/3.6;
      vec3 soil=texture2D(map,sampleUv).rgb;
      vec3 vegetation=texture2D(forestTexture,sampleUv*.68).rgb;
      float largeDetail=.91+.13*sin(valleyXZ.x*.10+valleyXZ.y*.24)*cos(valleyXZ.y*.17);
      float tracks=smoothstep(.075,.39,abs(edgeDistance-1.72));
      soil*=.86+.14*tracks;
      diffuseColor.rgb*=mix(soil,vegetation,forest)*largeDetail;
    `);
  };
  return material;
}

export function billboard(scene,maps,kind,initial) {
  const material = new T.SpriteMaterial({map:maps[initial],alphaTest:.17,toneMapped:false});
  const sprite=new T.Sprite(material);
  sprite.center.set(.5,.022);
  scene.add(sprite);
  let shown;
  const height=dimensions[kind];
  function frame(name,flip=false) {
    const next=`${name}:${flip}`;
    if(next===shown)return;
    shown=next;
    const original=maps[name];
    const flippedKey=name+'-flipped';
    if(flip && !maps[flippedKey]){
      const flipped=original.clone();
      flipped.repeat.x=-1;flipped.offset.x=1;flipped.needsUpdate=true;
      maps[flippedKey]=flipped;
    }
    const map=flip?maps[flippedKey]:original;
    material.map=map;
    material.needsUpdate=true;
    sprite.scale.set(height*map.image.width/map.image.height,height,1);
  }
  frame(initial);
  return {sprite,frame,get currentFrame(){ return shown; }};
}

export function makeShadows(scene) {
  const surface=document.createElement('canvas');surface.width=surface.height=64;
  const c=surface.getContext('2d'),gradient=c.createRadialGradient(32,32,2,32,32,32);
  gradient.addColorStop(0,'rgba(32,24,15,0.61)');
  gradient.addColorStop(.44,'rgba(36,29,19,0.43)');
  gradient.addColorStop(1,'rgba(38,30,18,0)');
  c.fillStyle=gradient;c.fillRect(0,0,64,64);
  const map=new T.CanvasTexture(surface);map.colorSpace=T.SRGBColorSpace;
  const meshGeometry=new T.PlaneGeometry(1,1);meshGeometry.rotateX(-Math.PI/2);
  const material=new T.MeshBasicMaterial({map,transparent:true,depthWrite:false,polygonOffset:true,polygonOffsetFactor:-1});
  return () => {const item=new T.Mesh(meshGeometry,material);scene.add(item);return item;};
}

export function placeForest(scene, maps, treeLocations, pathX, height, rand) {
  const plane=new T.PlaneGeometry(1,1);plane.translate(0,.5,0);
  const shadowGeo=new T.PlaneGeometry(1,1);shadowGeo.rotateX(-Math.PI/2);
  const stamp=document.createElement('canvas');stamp.width=stamp.height=48;
  const ctx=stamp.getContext('2d'), shade=ctx.createRadialGradient(24,24,0,24,24,24);
  shade.addColorStop(0,'rgba(45,36,16,.32)');shade.addColorStop(1,'rgba(30,26,15,0)');
  ctx.fillStyle=shade;ctx.fillRect(0,0,48,48);
  const shadowTex=new T.CanvasTexture(stamp);
  const dummy=new T.Object3D();
  const shadows=new T.InstancedMesh(shadowGeo,new T.MeshBasicMaterial({map:shadowTex,transparent:true,
    alphaTest:.065,depthWrite:false}),treeLocations.length);
  for(let i=0;i<treeLocations.length;i++){
    const t=treeLocations[i];const sx=t.x+1.1,sz=t.z+1.2;
    dummy.position.set(sx,height(sx,sz)+.11,sz);dummy.rotation.set(0,-.3,0);
    dummy.scale.set(t.size*.62,1,t.size*.62); dummy.updateMatrix();shadows.setMatrixAt(i,dummy.matrix);
  }
  scene.add(shadows);
  function place(id,points) {
    const map=maps[id], aspect=map.image.width/map.image.height;
    const material=new T.MeshBasicMaterial({map, side:T.DoubleSide, alphaTest:.28, toneMapped:false, fog:true});
    material.onBeforeCompile=shader=>{
      shader.vertexShader=shader.vertexShader.replace('#include <project_vertex>',`
        vec4 treeCenter=instanceMatrix*vec4(0.,0.,0.,1.);
        float treeWidth=length(instanceMatrix[0].xyz);
        float treeHeight=length(instanceMatrix[1].xyz);
        vec2 cameraOffset=cameraPosition.xz-treeCenter.xz;
        vec2 horizontal=normalize(vec2(cameraOffset.y,-cameraOffset.x)+vec2(.00001,0.));
        vec3 treeWorld=treeCenter.xyz+vec3(horizontal.x*transformed.x*treeWidth,
          transformed.y*treeHeight,horizontal.y*transformed.x*treeWidth);
        vec4 mvPosition=viewMatrix*vec4(treeWorld,1.0);
        gl_Position=projectionMatrix*mvPosition;
      `);
    };
    const mesh=new T.InstancedMesh(plane,material,points.length);
    const color=new T.Color();
    for(let i=0;i<points.length;i++){
      const t=points[i];dummy.position.set(t.x,t.y,t.z);
      dummy.rotation.set(0,0,0);
      dummy.scale.set(t.size*aspect,t.size,1);
      dummy.updateMatrix();mesh.setMatrixAt(i,dummy.matrix);
      mesh.setColorAt(i,color.setScalar(.80+rand()*.20));
    }
    mesh.frustumCulled=false;
    scene.add(mesh);
  }
  place('tree0',treeLocations.filter((_,i)=>!(i%2)));
  place('tree1',treeLocations.filter((_,i)=>i%2));
  const brush=[];
  for(let i=0;i<790;i++){
    const z=-26+rand()*388, x=pathX(z)+(rand()<.5?-1:1)*(4.98+rand()**1.63*51);
    brush.push({x,z,y:height(x,z)-.055,size:.34+rand()**2*.91});
  }
  place('brush0',brush.filter((_,i)=>!(i%2)));
  place('brush1',brush.filter((_,i)=>i%2));
}
