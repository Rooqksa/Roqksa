'use strict';

const canvas = document.querySelector('#land');
const loading = document.querySelector('#loading');
const tour = document.querySelector('#tour');
const reset = document.querySelector('#reset');
const forward = document.querySelector('#forward');
const backward = document.querySelector('#backward');

const frag=`#version 300 es
precision highp float;
in vec2 uv;
uniform sampler2D world;
uniform float clock;
out vec4 outColor;
void main(){
  vec2 flowing=uv;
  float falls=exp(-pow((uv.x-.335)/.018,2.))*.95+exp(-pow((uv.x-.161)/.011,2.))*.55;
  falls*=smoothstep(.254,.31,uv.y)*(1.-smoothstep(.46,.53,uv.y));
  flowing.y+=falls*.0015*sin(clock*5.4-uv.y*310.);
  flowing.x+=falls*.0006*sin(clock*2.7+uv.y*90.);
  vec3 c=texture(world,flowing).rgb;
  float hot=smoothstep(.13,.49,c.r-c.b)*(1.-smoothstep(.22,.54,uv.x))*smoothstep(.39,.60,uv.y);
  float pulse=sin(clock*2.3+uv.y*44.+uv.x*18.)*.055+sin(clock*4.1+uv.x*40.)*.03;
  c+=hot*vec3(pulse*1.5,pulse*.43,pulse*.13);
  outColor=vec4(c,1.);
}`;
const vert=`#version 300 es
in vec2 point;
uniform sampler2D depth;
uniform vec4 cam;
uniform vec2 aspect;
out vec2 uv;
void main(){
  uv=point;
  float estimate=texture(depth,point).r;
  float nearFactor=.07+.95*pow(estimate,1.51);
  vec2 p=vec2(point.x*2.-1.,1.-point.y*2.);
  p=(p-cam.xy*nearFactor)/(1.-cam.z*nearFactor);
  p*=aspect*cam.w;
  gl_Position=vec4(p,0.,1.);
}`;

const clamp = (n, min, max) => Math.max(min, Math.min(max, n));
const mix = (a, b, t) => a + (b - a) * t;
let gl, program, indexCount, plate, depth, screen;
const loc = Object.create(null);
let distance = 0;
let tourStarted = null;
let lastFrame;
let drag;
const look = { x: 0, y: 0, targetX: 0, targetY: 0 };
const directions = new Map();

function load(src){
 return new Promise((resolve,reject)=>{
   const image = new Image();
   image.onload=()=>resolve(image);
   image.onerror=reject;
   image.src=src;
 });
}
function shader(type,source){
 const s=gl.createShader(type);
 gl.shaderSource(s,source);gl.compileShader(s);
 if(!gl.getShaderParameter(s,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(s));
 return s;
}
function texture(image,i){
 gl.activeTexture(gl.TEXTURE0+i);gl.bindTexture(gl.TEXTURE_2D,gl.createTexture());
 gl.pixelStorei(gl.UNPACK_FLIP_Y_WEBGL,false);
 gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,image);
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);
 gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
}
function build(){
 gl=canvas.getContext('webgl2',{alpha:false,antialias:false,powerPreference:'high-performance'});
 if(!gl)return;
 program=gl.createProgram();
 gl.attachShader(program,shader(gl.VERTEX_SHADER,vert));gl.attachShader(program,shader(gl.FRAGMENT_SHADER,frag));gl.linkProgram(program);
 if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw new Error(gl.getProgramInfoLog(program));
 gl.useProgram(program);
 for(const k of ['aspect','cam','world','depth','clock'])loc[k]=gl.getUniformLocation(program,k);
 texture(plate,0);texture(depth,1);
 gl.uniform1i(loc.world,0);gl.uniform1i(loc.depth,1);
 const n=128,m=72;
 const points=[],indices=[];
 for(let y=0;y<=m;y++)for(let x=0;x<=n;x++)points.push(x/n,y/m);
 for(let y=0;y<m;y++)for(let x=0;x<n;x++){
   const a=y*(n+1)+x;
   indices.push(a,a+1,a+n+1,a+n+1,a+1,a+n+2);
 }
 gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer());gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(points),gl.STATIC_DRAW);
 const point=gl.getAttribLocation(program,'point');
 gl.enableVertexAttribArray(point);gl.vertexAttribPointer(point,2,gl.FLOAT,false,0,0);
 gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,gl.createBuffer());
 gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,new Uint16Array(indices),gl.STATIC_DRAW);indexCount=indices.length;
}
function resize() {
  const scale = Math.min(1.35, devicePixelRatio || 1, 1350 / Math.max(innerWidth, innerHeight));
  const w = Math.round(innerWidth * scale), h = Math.round(innerHeight * scale);
  if (canvas.width !== w || canvas.height !== h) {
    canvas.width = w;
    canvas.height = h;
  }
}

function paint(t) {
  const w = canvas.width, h = canvas.height;
  const ratio = w / h, sourceRatio = plate.width / plate.height;
  const ax = Math.max(1, sourceRatio / ratio), ay = Math.max(1, ratio / sourceRatio);
  const zoom = 1.05 + .10 * distance;
  const panX = look.x + mix(.065, .218, distance) + .0033 * Math.sin(t * 1.2);
  const panY = look.y + mix(-.019, .128, distance);
  if (gl) {
    gl.viewport(0, 0, w, h);
    gl.clearColor(.09, .103, .124, 1);
    gl.clear(gl.COLOR_BUFFER_BIT);
    gl.uniform2f(loc.aspect, ax, ay);
    gl.uniform4f(loc.cam, panX, panY, .285 * distance, zoom);
    gl.uniform1f(loc.clock, t);
    gl.drawElements(gl.TRIANGLES, indexCount, gl.UNSIGNED_SHORT, 0);
  } else {
    const sw = w * ax * zoom * (1 + .23 * distance), sh = h * ay * zoom * (1 + .23 * distance);
    screen.drawImage(plate, (w - sw) / 2 - panX * w * .23, (h - sh) / 2 + panY * h * .21, sw, sh);
  }
}

function stopTour() {
  tourStarted = null;
  tour.setAttribute('aria-pressed', 'false');
}

function frame(now) {
  const dt = lastFrame === undefined ? 0 : Math.min(.06, (now - lastFrame) / 1000);
  lastFrame = now;
  resize();
  if (tourStarted !== null) {
    const fraction = clamp((now - tourStarted) / 12000, 0, 1);
    distance = fraction * fraction * (3 - 2 * fraction);
    if (fraction === 1) stopTour();
  } else {
    const direction = clamp([...directions.values()].reduce((a, b) => a + b, 0), -1, 1);
    distance = clamp(distance + direction * dt * .16, 0, 1);
  }
  const smoothing = 1 - Math.exp(-dt * 8);
  look.x = mix(look.x, look.targetX, smoothing);
  look.y = mix(look.y, look.targetY, smoothing);
  paint(now / 1000);
  requestAnimationFrame(frame);
}

function bindDirection(button, value) {
  button.addEventListener('pointerdown', event => {
    stopTour();
    button.setPointerCapture(event.pointerId);
    directions.set(event.pointerId, value);
  });
  for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) {
    button.addEventListener(type, event => directions.delete(event.pointerId));
  }
  button.addEventListener('click', event => {
    if (event.detail !== 0) return;
    stopTour();
    distance = clamp(distance + value * .07, 0, 1);
  });
}

function bindControls() {
  bindDirection(forward, 1);
  bindDirection(backward, -1);
  const keys = new Map([['KeyW', 1], ['ArrowUp', 1], ['KeyS', -1], ['ArrowDown', -1]]);
  window.addEventListener('keydown', event => {
    if (!keys.has(event.code)) return;
    event.preventDefault();
    stopTour();
    directions.set(event.code, keys.get(event.code));
  });
  window.addEventListener('keyup', event => directions.delete(event.code));
  window.addEventListener('blur', () => { directions.clear(); drag = undefined; });
  canvas.addEventListener('pointerdown', event => {
    if (drag) return;
    canvas.setPointerCapture(event.pointerId);
    drag = { id: event.pointerId, x: event.clientX, y: event.clientY };
  });
  canvas.addEventListener('pointermove', event => {
    if (drag?.id !== event.pointerId) return;
    look.targetX = clamp(look.targetX + (event.clientX - drag.x) * .00039, -.14, .14);
    look.targetY = clamp(look.targetY - (event.clientY - drag.y) * .00030, -.075, .075);
    drag.x = event.clientX;
    drag.y = event.clientY;
  });
  for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) {
    canvas.addEventListener(type, event => {
      if (drag?.id === event.pointerId) drag = undefined;
    });
  }
  reset.addEventListener('click', () => {
    stopTour();
    distance = 0;
    look.targetX = look.targetY = 0;
  });
  tour.addEventListener('click', () => {
    if (tourStarted !== null) {
      stopTour();
    } else {
      tourStarted = performance.now();
      tour.setAttribute('aria-pressed', 'true');
    }
  });
  document.querySelector('#back').addEventListener('click', event => {
    if (!document.referrer || history.length < 2) return;
    const previous = new URL(document.referrer);
    if (previous.origin !== location.origin || previous.pathname === location.pathname) return;
    event.preventDefault();
    history.back();
  });
}

async function start() {
  [plate, depth] = await Promise.all([load('./environment.jpg'), load('./depth.png')]);
  build();
  if (!gl) screen = canvas.getContext('2d');
  if (!gl && !screen) throw new Error('Drawing context unavailable');
  resize();
  paint(0);
  bindControls();
  for (const button of [forward, backward, tour, reset]) button.disabled = false;
  loading.hidden = true;
  document.documentElement.dataset.ready = 'true';
  requestAnimationFrame(frame);
}

start().catch(error => {
  console.error(error);
  loading.textContent = 'تعذّر فتح الوادي.';
  document.documentElement.dataset.ready = 'error';
});
