// 纸片字：把字剪成一张张小纸片，有折痕、影子，四帧轮流换，像定格动画一样一闪一闪
const PAPER=(()=>{
 const DP=Math.min(2,window.devicePixelRatio||1),PD=Math.min(1.5,DP)
 const hash=(x,y,s)=>{let h=Math.imul(x|0,374761393)^Math.imul(y|0,668265263)^Math.imul(s|0,1274126177);h=Math.imul(h^h>>>13,1274126177);return((h^h>>>16)>>>0)/4294967295}
 function noise(w,h,f,s){ // 平滑噪声：先算稀疏格子，再逐行插值
  const gw=Math.ceil(w/f)+2,gh=Math.ceil(h/f)+2,G=new Float32Array(gw*gh),o=new Float32Array(w*h),I=new Int32Array(w),D=new Float32Array(w);for(let j=0,i=0;j<gh;j++)for(let k=0;k<gw;k++)G[i++]=hash(k,j,s)-.5
  for(let x=0;x<w;x++){const u=x/f,a=u-(u|0);I[x]=u|0;D[x]=a*a*(3-2*a)}
  for(let y=0,i=0;y<h;y++){const v=y/f,j=v|0,b=v-j,e=b*b*(3-2*b),A=j*gw,B=A+gw;for(let x=0;x<w;x++){const k=I[x],d=D[x],p=G[A+k]+(G[A+k+1]-G[A+k])*d,q=G[B+k]+(G[B+k+1]-G[B+k])*d;o[i++]=p+(q-p)*e}}return o}
 const cv=(w,h)=>{const c=document.createElement('canvas');c.width=w;c.height=h;return c}
 const alpha=c=>{const d=c.getContext('2d').getImageData(0,0,c.width,c.height).data,o=new Uint8ClampedArray(c.width*c.height);for(let i=0;i<o.length;i++)o[i]=d[i*4+3];return o}
 const at=(A,w,h,x,y)=>{if(x<0||y<0||x>=w-1||y>=h-1)return 0;const i=x|0,j=y|0,a=x-i,b=y-j,k=j*w+i;return(A[k]*(1-a)+A[k+1]*a)*(1-b)+(A[k+w]*(1-a)+A[k+w+1]*a)*b}
 const rgb=h=>{if(h.length==4)h='#'+[...h.slice(1)].map(c=>c+c).join('');return[1,3,5].map(i=>parseInt(h.slice(i,i+2),16))}
 const N=4
 // ink(ctx) 画字，sheet(ctx) 画纸的形状；pic 是要贴在纸上的图
 function make(w,h,z,seed,{ink,sheet,pic,paper='#fbf9f4',color='#1d1a1c',cut=1,fold=2,wob=1,rim=0,rw=.05}){
  const W=Math.ceil(w*PD),H=Math.ceil(h*PD),q=z*PD,lay=f=>{const c=cv(W,H),x=c.getContext('2d');x.scale(PD,PD);f&&f(x);return c}
  let S=alpha(lay(sheet));const I=ink?alpha(lay(ink)):null,P=pic?lay(pic).getContext('2d').getImageData(0,0,W,H).data:null
  const a=noise(W,H,Math.max(6,q*.5),seed),b=noise(W,H,Math.max(6,q*.5),seed+9),S2=new Uint8ClampedArray(W*H),k1=q*.2*cut   // 剪刀剪歪的边
  for(let y=0,i=0;y<H;y++)for(let x=0;x<W;x++,i++)S2[i]=at(S,W,H,x+a[i]*k1,y+b[i]*k1);S=S2
  const fo=Array.from({length:fold},(_,i)=>{const t=(hash(i,3,seed)-.5)*1.1+(i%2?1.45:.1);return{c:Math.cos(t),s:Math.sin(t),x:W*(.22+.56*hash(i,1,seed)),y:H*(.3+.4*hash(i,2,seed)),g:hash(i,4,seed)<.5?-1:1}}),pc=rgb(paper),ic=rgb(color),out=[]
  const f3=Math.max(4,q*.16)
  // 纸的明暗只算一次，四帧之间只差折痕两边一点点亮度
  const L=new Float32Array(W*H),Q=fo.map(()=>new Float32Array(W*H));for(let y=0,i=0;y<H;y++)for(let x=0;x<W;x++,i++){if(!S[i])continue;let l=1+(hash(x>>1,y>>1,seed)-.5)*.022
   for(let n=0;n<fold;n++){const o=fo[n],e=((x-o.x)*o.c+(y-o.y)*o.s)*o.g,c=Math.abs(e);if(e>0){const u=Math.exp(-e/q*2.2);l-=.12*u;Q[n][i]=-u}else{l+=.016;Q[n][i]=.5}if(c<PD*.9)l-=.1;else if(e<0&&c<PD*2.4)l+=.05}L[i]=l}
  for(let k=0;k<N;k++){const nx=noise(W,H,f3,seed+31+k*7),ny=noise(W,H,f3,seed+57+k*7),m=q*.042*wob,im=new ImageData(W,H),d=im.data
   for(let y=0,i=0;y<H;y++)for(let x=0;x<W;x++,i++){const dx=nx[i]*m,dy=ny[i]*m,s=at(S,W,H,x+dx,y+dy);if(s<3)continue
    let l=L[i]||1;for(let n=0;n<fold;n++)l+=((k+n)%N)*.012*Q[n][i]
    let r=pc[0],g=pc[1],B=pc[2];if(P){const j=(Math.min(H-1,Math.max(0,y+dy|0))*W+Math.min(W-1,Math.max(0,x+dx|0)))*4,p=P[j+3]/255;r+=(P[j]-r)*p;g+=(P[j+1]-g)*p;B+=(P[j+2]-B)*p}
    r*=l;g*=l;B*=l;if(I){const p=at(I,W,H,x+dx*1.25,y+dy*1.25)/255;if(p){r+=(ic[0]-r)*p;g+=(ic[1]-g)*p;B+=(ic[2]-B)*p}}
    const j=i*4;d[j]=r;d[j+1]=g;d[j+2]=B;d[j+3]=s}
   const c=cv(W,H);c.getContext('2d').putImageData(im,0,0);const o=cv(W,H),x=o.getContext('2d');x.shadowColor='rgba(20,12,24,.42)';x.shadowBlur=q*.07;x.shadowOffsetX=q*.022;x.shadowOffsetY=q*.05
   // 撕纸露出来的浅色毛边：纸片往外扩一圈，一边宽一边窄，跟什么背景都分得开
   if(rim){const t=cv(W,H),u=t.getContext('2d');u.drawImage(c,0,0);u.globalCompositeOperation='source-in';u.fillStyle=rim;u.fillRect(0,0,W,H);const b=cv(W,H),v=b.getContext('2d'),a0=hash(seed,5,2)*6.283,ox=Math.cos(a0)*q*rw*.35,oy=Math.sin(a0)*q*rw*.35;for(let j=0;j<20;j++){const a=j*.31416;v.drawImage(t,ox+Math.cos(a)*q*rw,oy+Math.sin(a)*q*rw)}x.shadowColor='rgba(10,20,36,.6)';x.shadowBlur=q*.12;x.drawImage(b,0,0);x.shadowColor='transparent'}
   x.drawImage(c,0,0);Object.assign(o.style,{position:'absolute',left:0,top:0,width:w+'px',height:h+'px'});out.push(o)}
  const el=document.createElement('div');el.style.cssText=`position:absolute;width:${w}px;height:${h}px`;out.forEach((o,k)=>{o.style.visibility=k?'hidden':'visible';el.append(o)});el.frames=out;return el}
 const show=(el,k)=>{if(el.k===k)return;el.frames.forEach((f,i)=>f.style.visibility=i==k?'visible':'hidden');el.k=k}
 const M=cv(1,1).getContext('2d')
 function word(t,font,z,seed,o={}){M.font=font.replace('$',z);const m=M.measureText(t),pad=z*(o.pad||.36),asc=Math.max(m.actualBoundingBoxAscent,z*(o.asc||.5)),des=Math.max(m.actualBoundingBoxDescent,z*(o.des||.1)),l=m.actualBoundingBoxLeft,r=m.actualBoundingBoxRight,w=l+r+pad*2,h=asc+des+pad*2+z*.14,x=pad+l,y=pad+asc
  const el=make(w,h,z,seed,{...o,ink:c=>{c.font=M.font=font.replace('$',z);c.fillText(t,x,y);if(o.bold){c.lineWidth=z*o.bold;c.lineJoin='round';c.strokeText(t,x,y)}},sheet:c=>{c.font=font.replace('$',z);c.lineJoin='round';c.lineWidth=z*(o.edge||.48);c.strokeText(t,x,y);c.fillText(t,x,y);c.lineWidth=z*.3;c.beginPath();c.roundRect(pad*.72,pad+(asc+des)*.16,w-pad*1.44,(asc+des)*.68,z*.16);c.fill()}});el.w=w;el.h=h;el.pad=pad;el.base=y;return el}
 function star(r,seed,paper){const w=r*2.6,c=w/2,P=(k,m)=>[c+Math.cos(k*Math.PI/4-Math.PI/2)*m,c+Math.sin(k*Math.PI/4-Math.PI/2)*m] // 折出来的小星星：八个面一明一暗
  const el=make(w,w,r*1.6,seed,{paper,cut:.12,fold:0,sheet:x=>{x.beginPath();for(let k=0;k<8;k++)x.lineTo(...P(k,k%2?r*.36:r));x.fill()},pic:x=>{for(let k=0;k<8;k++){x.beginPath();x.moveTo(c,c);x.lineTo(...P(k,k%2?r*.36:r));x.lineTo(...P(k+1,k%2?r:r*.36));x.fillStyle=k%2?'rgba(60,30,50,.24)':'rgba(255,255,255,.25)';x.fill()}}});el.w=el.h=w;return el}
 return{make,word,star,show,N,hash,cv,DP,M}})()
