// Original pixel-art dog rig. Node 22+, no external packages.
// Run from project root: node tools/generate_companions.mjs
// Each row: one gait cycle or two shorter actions. Feet anchor (32,49).
import fs from 'node:fs';
import zlib from 'node:zlib';
const W=64,H=56,N=48,COLS=8,SW=COLS*W,SH=N*3/COLS*H;
const out=Buffer.alloc((SW*4+1)*SH);
const trace='2b263a', shade='9d8fa4',cream='fff9ea',blush='f7928e', gold='ffc359', dark='1a1d32';
const coats=[
 // rim, midtone, fur, shine, ears, belly shadow, scarf shadow/base/light
 ['647498','b3c7e1','e4eff9','ffffff','f5b6aa','c4d4ec','912741','ee4054','ff8881'],
 ['92464a','c96a42','ed9247','ffbf65','f4988c','eac9a3','12627c','25bdbd','87ffe4'],
 ['262135','34344f','464962','626581','9f5b65','cb8162','ad562c','ffad36','fff18d']
];
const {round:r,cos,sin,PI,max,min}=Math;
function frame(d,f){
 const snow=d===0,shiba=d===1,coal=d===2;
 const [rim,mid,fur,shine,pink,bib,edge,red,lit]=coats[d];
 const base=snow?shine:fur,pale=coal?'f8b578':cream, light=coal?'ffda95':'ffffff';
 const idle=f<16,run=f>=16&&f<32,jump=f>=32&&f<38,slide=f>=38&&f<43,bark=f>=43;
 const phase=(f%16)*2*PI/16, air=jump?f-32:0, call=bark?f-43:0;
 const bob=slide?5:jump?-2:bark?[-1,-2,-3,-1,0][call]:run?r(-1+1.6*cos(phase*2)):r(.66*sin(phase));
 const lift=slide?10:jump?air-3:bark?[-1,-2,-3,-2,0][call]:run?r(-1+1.6*cos(phase*2-.6)):bob;
 const eyesShut=idle&&f===13||bark&&call===2;
 let grid=new Array(W*H), layer=new Array(W*H);
 let sx=0,sy=0;
 const shift=(x,y)=>{sx=r(x);sy=r(y);};
 const put=(a,b,k)=>{let x=r(a)+sx,y=r(b)+sy;if(x>=0&&x<W&&y>=0&&y<H)layer[y*W+x]=k;};
 const line=(k,...p)=>{for(let i=2;i<p.length;i+=2){
   let x=p[i-2],y=p[i-1],dx=p[i]-x,dy=p[i+1]-y,n=max(1,Math.ceil(max(Math.abs(dx),Math.abs(dy))));
   for(let t=0;t<=n;t++)put(x+t*dx/n,y+t*dy/n,k);
 }};
 const poly=(k,...p)=>{
   const ys=p.filter((_,i)=>i%2);
   for(let y=Math.ceil(min(...ys));y<=max(...ys);y++){
     let h=[];
     for(let i=0,j=p.length-2;i<p.length;j=i,i+=2){
       let a=p[i],b=p[i+1],c=p[j],e=p[j+1];
       if((b<=y&&e>y)||(b>y&&e<=y)) h.push(a+(y-b)*(c-a)/(e-b));
     }
     h.sort((a,b)=>a-b);
     for(let i=0;i<h.length;i+=2)for(let x=Math.ceil(h[i]);x<=h[i+1];x++)put(x,y,k);
   }
   line(k,...p,p[0],p[1]);
 };
 const oval=(k,x,y,w,h)=>{for(let j=-h;j<=h;j++)for(let i=-w;i<=w;i++)if(i*i*h*h+j*j*w*w<=w*w*h*h)put(x+i,y+j,k);};
 const finish=(stroke=trace)=>{
   if(stroke)layer.forEach((k,i)=>{for(let n of [1,-1,W,-W])if(!layer[i+n])grid[i+n]=stroke;});
   layer.forEach((k,i)=>grid[i]=k);layer=new Array(W*H); shift(0,0);
 };
 // Curled plume, flicks up and down from its root. Dark puppy has a looser tail.
 const wag=slide?2:run?r(2*sin(phase*2)):r(1.8*cos(phase*2));
 shift(0,bob);
 if(coal){
   poly(mid,19,31,15,36,10,35,6,30,5,23+wag,7,17+wag,9,16+wag,10,18+wag,10,23+wag,13,28);
   poly(pale,6,22+wag,7,18+wag,9,16+wag,10,20+wag,10,24+wag,8,22+wag,7,25+wag);
   line(shine,6,26+wag,7,30,10,33,12,33);
 }else{
   poly(mid,19,35,11,35,7,31,6,28,4,28,5,23+wag,8,19+wag,7,18+wag,13,17+wag,18,18+wag,21,21+wag,21,24+wag,18,27+wag,16,24+wag,12,25+wag,12,28,16,30,20,29);
   poly(base,7,29,6,24+wag,10,20+wag,9,19+wag,15,18+wag,19,20+wag,20,23+wag,18,25+wag,17,22+wag,13,22+wag,10,25+wag,10,29,13,31);
   poly(cream,13,18+wag,18,19+wag,21,22+wag,20,25+wag,18,26+wag,17,23+wag,14,22+wag,15,21+wag,12,21+wag);
   line(shine,7,24+wag,10,21+wag,13,20+wag);
   line(rim,16,26+wag,14,25+wag,13,26+wag,13,28,15,29);
 }
 finish();
 // Four independently articulated paws, linked to stride phase.
 function paw(front,near){
   let x=(front?34:20)+(near?-2:3), y=33+bob,
       angle=phase+(front?PI:0)+(near?0:1.2),
       reach=slide?(front?10:-7):jump?(front?[3,7,8,5,4,1][air]:[-6,-8,-7,-6,-3,-2][air]):run?r(8*sin(angle)):bark&&front&&!near?4:0,
       up=jump?(front?4:3)+(near?0:2):run?r(max(0,cos(angle))*6):bark&&front&&!near?[1,5,7,4,0][call]:0,
       fx=x+reach,fy=46-up,kx=r((fx+x)/2)+(front?-1:2),ky=r((y+fy)/2);
   poly(near?fur:mid,x-3,y,kx-3,ky,fx-2,fy,fx+3,fy,fx+2,fy-2,kx+2,ky,x+3,y-1);
   poly(near?pale:bib,fx-2,fy-2,fx+1,fy-3,fx+4,fy-1,fx+4,fy+1,fx-2,fy+1);
   line(near?bib:rim,fx-1,fy+1,fx+3,fy+1);
   put(fx+2,fy,rim);
   if(near){line(light,fx-1,fy-1,fx+2,fy-1);line(base,kx,ky,fx,fy-2);}
   finish(near?trace:'35314b');
 }
 paw(false,false); paw(true,false);
 shift(0,bob);
 poly(mid,12,35,13,30,16,27,22,25,31,25,37,22,42,28,42,35,39,39,35,41,30,40,28,41,23,40,17,40);
 poly(fur,13,33,16,28,21,26,30,26,36,24,40,31,37,36,27,38,17,37,16,36,14,37);
 poly(base,14,32,17,28,23,26,33,26,35,32,30,34,29,33,26,35,22,34,20,36,18,33,15,34);
 line(shine,16,30,19,28,25,27);
 poly(bib,27,37,32,35,35,28,42,28,43,34,41,34,41,37,38,40,37,39,35,41,33,39,30,39);
 poly(pale,32,36,36,29,41,29,42,32,40,32,40,35,37,38,36,37,34,39);
 finish();
 paw(false,true); paw(true,true);
 // Blend the torso into the near thighs.
 shift(0,bob);
 poly(base,14,35,16,32,22,32,23,35,20,37,18,36,16,38);
 poly(pale,29,35,35,34,36,37,33,39,30,38);
 if (shiba) line(shine,16,31,18,30,20,30);
 finish(null);
 // Scarf with trailing end and gold postal bell.
 const flap=r(sin(phase*2)), band=slide?7:bob;
 shift(0,band);
 poly(edge,34,26,26,23,18,22+flap,15,20+flap,16,24+flap,13,25+flap,20,27+flap,26,26,31,30);
 poly(red,31,26,25,24,18,24+flap,17,22+flap,20,23+flap,25,23);
 line(lit,20,24+flap,24,24);
 poly(edge,28,24,43,26,42,31,38,35,34,34,29,31,26,28);
 poly(red,28,26,41,28,41,31,38,33,33,32,29,29);
 line(lit,28,28,32,31,38,32);
 finish();
 shift(0,band);
 oval('7b3d32',39,34,3,3);oval(gold,39,34,2,2);line('fffac7',38,34,39,33);put(40,35,'a75534');
 finish(null);
 // Head: rounded spitz, sharper shiba mask or floppy spaniel ears.
 shift(idle||bark?0:2,max(lift,-2));
 const side=run||slide||jump, tip=slide?5:run?r(cos(phase*2)):0;
 if(coal){
   poly(mid,43,13,48,8,51,8,55,13,56,19,54,22,51,21,48,16);
   line(shine,50,10,53,14,54,19);
 }else{
   poly(mid,40,12,44,8+tip,50,5+tip,51,6+tip,51,15,49,17);
   poly(base,43,12,48,7+tip,50,6+tip,50,14,48,15);
   poly(pink,45,12,49,8+tip,49,14);
 }
 poly(mid,27,18,29,14,34,10,39,9,38,8,42,9,45,10,50,14,52,20,54,22,52,22,53,25,48,28,40,30,33,29,26,26,28,25,25,24,27,22,25,22);
 poly(fur,27,19,31,14,35,11,41,10,46,11,50,15,51,19,53,21,50,22,51,24,47,26,39,28,34,27,29,25,30,24,27,23,29,21);
 poly(base,28,19,32,14,36,11,43,10,46,12,49,14,51,19,49,20,46,20,42,18,38,19,34,21,30,20,31,18);
 if(!snow) line(shine,34,13,38,11,41,11);
 if(!coal){
   poly(mid,28,21,26,15,26,6+tip,28,5+tip,33,8+tip,37,13,34,16);
   poly(base,28,18,27,7+tip,30,7+tip,35,13,32,16);
   poly(pink,29,16,29,9+tip,33,13,31,14);
   line('cc797d',29,11+tip,29,14);
   line(shine,27,7+tip,29,6+tip,33,9+tip);
 }else{
   poly(mid,35,12,30,8,26,9,22,14+tip,21,20+tip,24,23+tip,28,22+tip,31,17);
   poly(fur,33,12,29,9,25,11,22,18+tip,23,21+tip,25,22+tip,28,18+tip);
   line(shine,25,14,27,11,30,11);
   line(trace,32,14,30,19,27,22);
 }
 // Heart-shaped muzzle, double eye glint, rosy cheeks and tongue.
 let nose=side?55:44, eye=side?41:36;
 poly(pale,31,24,36,21,40,23,44,19,48,22,51,20,52,24,48,27,43,29,37,28,33,26);
 if(side){oval(pale,49,23,7,4);oval(pale,49,25,5,3);}
 function drawEye(x,y,w){
   line(snow?rim:pale,x-2,y-4,x,y-5,x+1,y-5);
   if(eyesShut){line(trace,x-2,y,x,y-2,x+2,y);line(trace,x-1,y,x,y-1,x+1,y);return;}
   oval(dark,x,y,w,3);line('825442',x-1,y+2,x+1,y+2);
   line('ffffff',x-1,y-2,x,y-2);put(x-1,y-1,'ffffff');put(x+1,y+1,'ffe3a2');
 }
 drawEye(eye,19,2);
 if(!side)drawEye(49,18,2);
 oval(blush,eye-3,23,2,1);if(!side)line(blush,50,22,51,22);
 if(side){
   line(trace,45,24,47,26,51,26,54,24);
   poly(trace,46,25,49,29,52,28,53,25);
   poly('ef7484',48,27,51,27,50,29,49,29);
   line('ffaf9e',49,27,50,27);
 }else{
   line(trace,39,24,41,25,44,24,46,25,48,24);
   if(bark||f<8){
      poly(trace,41,25,44,24,47,25,46,28,44,29,42,28);
      poly('f46d88',42,26,46,26,45,29,43,29);
      line('ffa394',43,26,44,26); put(44,27,'cf4169');
   }
 }
 oval(dark,nose,22,2,1);line(dark,nose-1,23,nose,24,nose+1,23);put(nose-1,22,'9094ad');
 finish();
 const offset=d*N+f;
 grid.forEach((k,i)=>{let x=(offset%COLS)*W+i%W,y=Math.floor(offset/COLS)*H+Math.floor(i/W);
   if(i>=W*H||i%W===0||i%W===W-1||i<W)throw Error('clipping '+d+' '+f+' '+i);
   out.writeUInt32BE(parseInt(k+'ff',16),y*(SW*4+1)+1+x*4);
 });
}
for(let d=0;d<3;d++)for(let f=0;f<N;f++)frame(d,f);
const u32=i=>{const b=Buffer.alloc(4);b.writeUInt32BE(i>>>0);return b;};
const chunk=(tag,data)=>{const bytes=Buffer.concat([Buffer.from(tag),data]);return Buffer.concat([u32(data.length),bytes,u32(zlib.crc32(bytes))]);};
fs.writeFileSync('assets/companions.png',Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',Buffer.concat([u32(SW),u32(SH),Buffer.from([8,6,0,0,0])])),chunk('IDAT',zlib.deflateSync(out,{level:9})),chunk('IEND',Buffer.alloc(0))]));
