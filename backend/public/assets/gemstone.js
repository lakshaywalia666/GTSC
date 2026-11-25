// A small, dependency-free 3D facet renderer. All vertices are projected from 3D.
const motion = matchMedia('(prefers-reduced-motion: reduce)');
const active = new WeakMap();
const mix = (a,b,t) => a.map((v,i)=>Math.round(v+(b[i]-v)*t));
const rgb = a => `rgb(${a.join(',')})`;
export function gemstone(canvas, color='#16765e', shape='emerald', animate=false) {
  active.get(canvas)?.();
  const ctx=canvas.getContext('2d'); if(!ctx)return;
  let raf=0, drag=0, start=0, touching=false, offset=0, last=0;
  const base=[1,3,5].map(i=>parseInt(color.slice(i,i+2),16));
  const n=shape==='emerald'?8:16;
  const outline = shape==='emerald' ? [[-.58,-1],[.58,-1],[1,-.6],[1,.6],[.58,1],[-.58,1],[-1,.6],[-1,-.6]] : Array.from({length:n},(_,i)=>[Math.cos(i/n*Math.PI*2),Math.sin(i/n*Math.PI*2)*(shape==='oval'?1.3:1)]);
  const vertices=[];
  for(const [r,z] of [[.52,.38],[.91,.16],[1,0],[.58,-.37]]) for(const [x,y] of outline)vertices.push([x*r,y*r,z]);
  vertices.push([0,0,-.8]); const tip=vertices.length-1;
  const faces=[Array.from({length:n},(_,i)=>i)];
  for(let r=0;r<3;r++) for(let i=0;i<n;i++){const j=(i+1)%n;faces.push([r*n+i,r*n+j,(r+1)*n+j]);faces.push([r*n+i,(r+1)*n+j,(r+1)*n+i]);}
  for(let i=0;i<n;i++)faces.push([3*n+i,3*n+(i+1)%n,tip]);
  function draw(t=0){
    if(!canvas.isConnected){active.get(canvas)?.();return;}
    const rect=canvas.getBoundingClientRect(),w=rect.width,h=rect.height;if(!w||!h)return;
    const dpr=Math.min(devicePixelRatio||1,2);
    if(canvas.width!==Math.round(w*dpr)||canvas.height!==Math.round(h*dpr)){canvas.width=Math.round(w*dpr);canvas.height=Math.round(h*dpr);}
    ctx.setTransform(dpr,0,0,dpr,0,0);ctx.clearRect(0,0,w,h);
    const time=animate&&!motion.matches?t/1000:0;
    const size=Math.min(w*.29,h*.29),cx=w/2,cy=h*(animate?.44:.46)+Math.sin(time*.9)*5;
    const shadow=ctx.createRadialGradient(cx,h*.78,0,cx,h*.78,size*.75);shadow.addColorStop(0,'rgba(26,54,37,.19)');shadow.addColorStop(1,'rgba(26,54,37,0)');ctx.fillStyle=shadow;ctx.save();ctx.translate(0,h*.78*.72);ctx.scale(1,.28);ctx.beginPath();ctx.ellipse(cx,h*.78, size*.9,size*.45,0,0,Math.PI*2);ctx.fill();ctx.restore();
    if(shape==='bracelet'){
      for(let i=0;i<15;i++){const a=i/15*Math.PI*2;const x=cx+Math.cos(a)*size*.83,y=cy+Math.sin(a)*size*.78;const r=size*.21;const g=ctx.createRadialGradient(x-r*.35,y-r*.4,0,x,y,r);g.addColorStop(0,rgb(mix(base,[255,255,255],.6)));g.addColorStop(.4,rgb(base));g.addColorStop(1,rgb(mix(base,[8,15,20],.58)));ctx.fillStyle=g;ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fill();}return;
    }
    const ax=.43+Math.sin(time*.5)*.07,ay=-.28+Math.sin(time*.38)*.27+offset+drag,az=-.17;
    const transformed=vertices.map(([x,y,z])=>{let qy=y*Math.cos(ax)-z*Math.sin(ax),qz=y*Math.sin(ax)+z*Math.cos(ax);let qx=x*Math.cos(ay)+qz*Math.sin(ay);qz=-x*Math.sin(ay)+qz*Math.cos(ay);return[qx*Math.cos(az)-qy*Math.sin(az),qx*Math.sin(az)+qy*Math.cos(az),qz];});
    const projected=transformed.map(([x,y,z])=>{const p=4/(4-z);return[cx+x*size*p,cy+y*size*p];});
    const sorted=faces.map((v,i)=>({v,i,z:v.reduce((s,k)=>s+transformed[k][2],0)/v.length})).sort((a,b)=>a.z-b.z);
    for(const {v,i}of sorted){const [a,b,c]=v.map(k=>transformed[k]);const u=b.map((x,k)=>x-a[k]),q=c.map((x,k)=>x-a[k]);const normal=[u[1]*q[2]-u[2]*q[1],u[2]*q[0]-u[0]*q[2],u[0]*q[1]-u[1]*q[0]];const len=Math.hypot(...normal)||1;const light=Math.abs((-normal[0]*.5-normal[1]*.65+normal[2]*.8)/len);let tint=mix(base,[2,26,20],.25);tint=mix(tint,[220,244,222],Math.min(.78,light*.62+(i%7===0?.2:0)));if(i%5===0)tint=mix(base,[0,18,16],.42);ctx.beginPath();v.forEach((k,j)=>j?ctx.lineTo(...projected[k]):ctx.moveTo(...projected[k]));ctx.closePath();ctx.fillStyle=rgb(tint);ctx.fill();ctx.strokeStyle='rgba(230,255,232,.22)';ctx.lineWidth=.65;ctx.stroke();}
    const table=faces[0].map(k=>projected[k]);ctx.save();ctx.beginPath();table.forEach((p,i)=>i?ctx.lineTo(...p):ctx.moveTo(...p));ctx.closePath();ctx.clip();const gleam=ctx.createLinearGradient(cx-size,cy-size,cx+size,cy+size);gleam.addColorStop(0,'rgba(255,255,235,.5)');gleam.addColorStop(.35,'rgba(255,255,235,0)');gleam.addColorStop(.7,'rgba(0,30,20,.1)');gleam.addColorStop(1,'rgba(255,255,235,.35)');ctx.fillStyle=gleam;ctx.fillRect(cx-size*2,cy-size*2,size*4,size*4);ctx.restore();
    if(animate&&!motion.matches){raf=requestAnimationFrame(draw);last=t;}
  }
  const down=e=>{touching=true;start=e.clientX;canvas.setPointerCapture?.(e.pointerId);};
  const move=e=>{if(touching){drag=(e.clientX-start)/180;if(motion.matches)draw(last);}};
  const up=()=>{touching=false;offset+=drag;drag=0;};
  if(animate){canvas.addEventListener('pointerdown',down);canvas.addEventListener('pointermove',move);canvas.addEventListener('pointerup',up);}
  const resize=new ResizeObserver(()=>{if(!animate||motion.matches)draw();});resize.observe(canvas);
  const cleanup=()=>{cancelAnimationFrame(raf);resize.disconnect();canvas.removeEventListener('pointerdown',down);canvas.removeEventListener('pointermove',move);canvas.removeEventListener('pointerup',up);};
  active.set(canvas,cleanup);draw();return cleanup;
}

