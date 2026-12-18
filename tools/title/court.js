// Domino Mate · original low-resolution character & animation study
// node tools/title/court.js   (Node.js 20+, no packages)
const fs = require('fs'), z = require('zlib');
process.chdir(__dirname + "/../../art/title");
const colors = ('070409 170d0e 18101d 201b23 301a0b 2b252f 422a13 3e3541 5d3723 6c473e 5c5560 6d6271 e8323c de442c a2642f 817783 3c8cd9 ba7124 a3827c 3aa0ff ff6b3d a49b98 ea8c2c 86aecd e2a940 f5c542 a8dbc6 facb42 9fe0ff e5cfa1 fff0a0 faf0ce').split(' ').map(c=>Buffer.from(c+'ff','hex'));
colors.push(Buffer.alloc(4));
const R=Math.round, clamp=t=>Math.min(1,Math.max(t,0)), top=Math.PI/2;
function pngChunk(tag,data){
 const b=Buffer.concat([Buffer.from(tag),data]), pre=Buffer.alloc(4),post=Buffer.alloc(4);pre.writeUInt32BE(data.length);
 let crc=-1;for(const p of b){crc^=p;for(let i=0;i<8;i++)crc=(crc>>>1)^((crc&1)?0xedb88320:0);}
 post.writeUInt32BE((~crc)>>>0);return Buffer.concat([pre,b,post]);
}
class Canvas {
 constructor(w,h,c=32){this.w=w;this.h=h;this.p=new Uint8Array(w*h).fill(c)}
 dot(x,y,c){x=R(x);y=R(y);if(x>=0&&x<this.w&&y>=0&&y<this.h)this.p[y*this.w+x]=c}
 at(x,y){return x>=0&&x<this.w&&y>=0&&y<this.h?this.p[y*this.w+x]:32}
 rect(x,y,w,h,c){for(let j=0;j<h;j++)for(let i=0;i<w;i++)this.dot(x+i,y+j,c)}
 line(x,y,X,Y,c){let n=Math.max(1,Math.ceil(Math.max(Math.abs(X-x),Math.abs(Y-y))));for(let i=0;i<=n;i++)this.dot(x+i*(X-x)/n,y+i*(Y-y)/n,c)}
 stamp(s,x,y,k=1){for(let j=0;j<s.h;j++)for(let i=0;i<s.w;i++){let c=s.at(i,j);if(c!==32)this.rect(x+i*k,y+j*k,k,k,c)}}
 border(c=0){let b=new Canvas(this.w,this.h);for(let j=1;j<this.h-1;j++)for(let i=1;i<this.w-1;i++)if(this.at(i,j)!=32){b.rect(i-1,j,3,1,c);b.rect(i,j-1,1,3,c)}b.stamp(this,0,0);return b}
 turn(s,x,y,ox,oy,a){let cs=Math.cos(a),sn=Math.sin(a);for(let j=0;j<this.h;j++)for(let i=0;i<this.w;i++){let p=i-x,q=j-y;let c=s.at(R(ox+cs*p+sn*q),R(oy+cs*q-sn*p));if(c!==32)this.dot(i,j,c)}}
 save(path,k=1){
  let hdr=Buffer.alloc(13);hdr.writeUInt32BE(this.w*k);hdr.writeUInt32BE(this.h*k,4);hdr[8]=8;hdr[9]=6;
  let d=Buffer.alloc((this.w*k*4+1)*this.h*k),pos=0;
  for(let y=0;y<this.h*k;y++){pos++;for(let x=0;x<this.w*k;x++){colors[this.at(Math.floor(x/k),Math.floor(y/k))].copy(d,pos);pos+=4}}
  fs.writeFileSync(path,Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),pngChunk('IHDR',hdr),pngChunk('IDAT',z.deflateSync(d)),pngChunk('IEND',Buffer.alloc(0))]))
 }
}
// Pivot at the lower edge of the band. The king's cross is a two-pip domino.
function diadem(){
 let a=new Canvas(36,26),b=(x,y,w,h,c)=>a.rect(18+x,21+y,w,h,c)
 // Inner lining, a hand-cut, three-point silhouette
 b(-12,-10,24,7,8);b(-10,-11,20,2,14);b(-8,-12,16,1,17)
 for(let s of [-1,1]){
  const r=(x,y,w,h,c)=>b(s==1?x:-x-w,y,w,h,c);
  r(11,-13,3,3,24);r(10,-12,5,2,25);r(11,-13,2,2,30)
  r(11,-10,2,6,22);r(10,-9,2,6,25);r(9,-8,2,5,27);r(8,-7,2,4,25)
  r(6,-8,2,4,22);r(4,-10,2,6,25);r(3,-12,2,7,30)
  r(1,-9,3,6,25);r(0,-8,1,5,30)
 }
 b(-5,-15,10,3,17);b(-5,-15,10,2,27);b(-3,-18,6,10,14);b(-3,-18,5,9,30);b(-2,-17,4,8,27);
 b(-3,-14,5,1,17);b(-1,-17,1,2,4);b(-1,-12,1,2,4)
 b(-12,-5,24,6,14);b(-11,1,21,1,6);b(-12,-5,21,2,30);b(-12,-3,21,3,25)
 b(-12,-4,2,4,22);b(8,-5,3,4,22);b(-9,-3,2,2,8);b(6,-3,2,2,8)
 b(-6,-3,1,3,30);b(-12,0,23,1,17);b(-9,0,13,1,27)
 // Cut garnet, not a gameplay indicator
 b(-4,-5,5,5,8);b(-3,-6,3,7,8);b(-5,-4,7,3,8);b(-3,-5,3,5,12);b(-4,-4,5,3,12);b(-4,-4,3,2,20);b(-3,-5,1,1,31)
 return a.border()
}
const crown=diadem()
function king(state=0,lift=0,rot=-.055,eye=31,blink=false,dx=0){
 const a=new Canvas(48,72),b=(x,y,w,h,c)=>a.rect(x+24,y+68,w,h,c)
 // lathed wooden body, light falling from the left
 function band(width,y,h,cols){
 let start=-width;[.12,.19,.46,.23].forEach((f,i)=>{let end=i===3?width:start+R(width*2*f);b(start,y,end-start,h,cols[i]);start=end})
 }
 band(12,-3,3,[7,9,7,2]);band(14,-6,4,[7,10,7,5]);band(13,-7,2,[10,15,10,7]);
 band(12,-8,1,[14,27,24,14]);band(11,-10,2,[5,7,5,2]);band(9,-11,1,[7,10,7,5])
 band(8,-13,2,[7,10,7,5]);band(7,-18,5,[7,10,7,5]);b(-4,-15,1,4,15)
 band(10,-16,2,[8,14,8,6]);band(11,-18,3,[8,13,12,8]);band(10,-18,1,[17,27,24,17])
 band(9,-30,10,[7,10,7,5]);band(10,-33,11,[7,10,7,5]);band(8,-35,2,[10,15,7,5])
 b(-9,-31,17,8,2);b(-10,-30,18,6,2);b(-9,-30,15,6,0);b(7,-29,1,4,5)
 if(blink||state==3){
  b(-8,-26,5,1,eye);b(0,-26,5,1,eye)
 }else if(state==0){
  b(-8,-28,4,2,eye);b(0,-28,4,2,eye);b(-5,-28,1,1,0);b(0,-28,1,1,0);
 }else if(state===1){
  b(-9,-29,3,4,eye);b(-2,-29,3,4,eye);b(-3,-30,4,1,eye)
 }else {
  b(-8,-30,3,5,eye);b(0,-30,3,5,eye);
 }
 // Separate handlebar moustache. The tips drop when he loses his nerve.
 let tip=[-2,0,2,1][state];
 for(let s of [-1,1]){
  let r=(x,y,w,h,c)=>b(-2+(s==1?x:-x-w),y,w,h,c)
  r(0,-23,5,4,8);r(3,-22,6,3,8);r(7,-23+tip,3,3,8)
  r(0,-23,4,3,24);r(1,-24,3,2,30);r(4,-23,2,3,27);r(5,-22,3,2,25)
  r(7,-22+R(tip/2),2,2,27);r(9,-23+tip,2,2,30);r(10,-24+tip,1,1,30)
  if(tip==2)r(8,-21,2,1,25)
 }
 b(-3,-24,2,3,14);b(-3,-24,2,1,25)
 let out=a.border();out.turn(crown,24+dx,68-32-lift,18,21,rot)
 return out
}
function room(){
 const c=new Canvas(240,135,3),r=(...a)=>c.rect(...a)
 let rng=54; const pick=n=>{rng=rng*16807%2147483647;return rng%n}
 // Stone courses
 for(let y=-6;y<101;y+=11){
  for(let x=-(y%2?10:0);x<240;x+=21){
   r(x,y,20,10,5);if(pick(8)<2)r(x+pick(12),y,6,1,7)
  }
 }
 for(let x of [3,76,149,222]){
  r(x-2,0,19,97,2);r(x,0,13,90,5);r(x,0,4,87,7);r(x+1,0,1,87,10)
  for(let h of [12,76,84]){r(x-3,h,19,5,2);r(x-3,h,19,3,7);r(x-3,h,8,1,10)}
 }
 // Recessed round window and far towers
 let sky=new Canvas(240,135,10)
 for(let v of [[23,11],[36,15],[50,18],[61,21],[70,29]])sky.rect(0,v[0],240,90,v[1])
 for(let i=0;i<25;i++){
  let x=88+pick(52),y=32+pick(38)
  sky.rect(x,y,5+pick(14),1, y>53?29:15)
 }
 for(let i=0;i<10;i++){
  let x=86+7*i,y=50+pick(21);
  sky.rect(x,y,9,40,11);
  for(let j=0;j<6;j++)sky.rect(x+j,y-j,9-2*j,1,11)
  sky.rect(x+4,y-9,1,7,11)
 }
 for(let x of [92,115,136]){
  let y=x===115?51:41
  sky.rect(x,y,11,60,7);sky.rect(x,y,2,60,10)
  for(let j=0;j<=11;j++)sky.rect(x-2+(j>>1),y-j,15-(j>>1)*2,1,7)
  sky.rect(x+5,y-17,1,7,7);sky.rect(x+6,y-17,5,2,9)
  sky.rect(x+2,y+3,1,4,18);sky.rect(x+7,y+3,1,4,18)
 }
 for(let y=0;y<88;y++)for(let x=83;x<157;x++){
  let d=Math.hypot(x-119,Math.min(0,y-34))
  if(d<34)c.dot(x,y,d>=32?7:d>=29?2:d>=28?10:sky.at(x,y))
 }
 for(let x of [103,134]){r(x,8,2,76,7);r(x,9,1,75,10)}
 for(let y of [29,57])r(91,y,56,2,7)
 r(88,78,62,2,10);r(88,80,62,6,2)
 for(let x of [18,170]){
  for(let u=0;u<51;u++){
   let h=53-Math.floor(Math.abs(u-25)/2)
   r(x+u,0,1,h+2,2);r(x+u,0,1,h,u<3||u>47?8:(u%13<4?2:1))
   r(x+u,h-4,1,2,9)
   if(u===5||u===45)r(x+u,0,1,h-3,9)
  }
  // Stitched domino crest
  r(x+21,32,9,15,9);r(x+22,33,7,13,1);r(x+22,39,7,1,9)
  r(x+24,35,3,2,9);r(x+24,42,3,2,9)
 }
 r(0,0,240,2,2);r(0,2,240,1,7)
 // Rear platform, brass seam and two-tone wood apron
 r(0,82,240,3,7);r(0,85,240,2,2);r(0,87,240,5,5)
 r(0,92,240,19,7)
 for(let y=0;y<19;y++){
  let w=24+y*.265;
  for(let x=0;x<240;x++){
   let s=(x-119)/w, index=Math.floor(s)
   let col=(index+(y<5?0:y<11?1:2))%2===0?10:7
   if(y===5||y===11||s-index<.04)col=5
   c.dot(x,y+92,col)
  }
 }
 r(0,111,240,24,2);r(0,111,240,1,15);r(0,112,240,2,10);r(0,114,240,1,5)
 r(0,116,240,1,9);r(0,117,240,2,6);r(0,119,240,16,4)
 for(let x=-15;x<248;x+=54){
  r(x,119,50,12,6);r(x+1,120,48,11,4)
  for(let i=0;i<9;i++)r(x+2+pick(35),121+pick(9),4+pick(8),1,6)
  r(x+49,116,5,16,1);r(x+50,116,3,14,9);r(x+51,118,1,2,18)
 }
 r(0,131,240,1,6);r(0,132,240,3,1)
 return c
}
const hall=room()
function tile(cols){
 let a=new Canvas(16,39),r=(...args)=>a.rect(...args)
 r(2,3,12,33,cols[2]);r(2,3,8,33,cols[1]);r(2,3,2,32,cols[0]);r(10,4,1,32,cols[3])
 r(3,2,10,2,cols[0]);r(11,4,3,1,cols[1]);r(10,3,1,1,cols[2])
 r(4,18,5,1,9);r(5,11,3,3,2)
 r(5,23,3,3,2);r(4,3,4,1,31);r(3,34,7,1,cols[3])
 return a.border()
}
const ivory=tile([31,29,18,9]), tiles=[tile([28,19,16,7]),ivory,tile([30,20,13,8]),ivory,tile([30,27,22,14])]
function smooth(t){t=clamp(t);return t*t*(3-2*t)}
function act(t){
 // The crown jumps on contact, lands askew, then settles with a small second bounce.
 let q=t-2.1,lift=0,rot=-.055,dx=0,state=0;
 if(t>.62&&t<1.5){state=1;rot-=.085*smooth((t-.62)*4);lift=1}
 if(t>=1.5&&q<.56){state=2;rot=-.16;lift=1}
 if(q>=0&&q<.56){let s=q/.56;lift=R(15*4*s*(1-s));rot=-.16+.55*Math.sin(Math.PI*s)+.42*s;dx=R(s*3)}
 if(q>=.56&&q<1.68){
  let s=q-.56;state=s<.34?3:1;let up=smooth((s-.68)/.23);let b=clamp(s/.17)
  lift=R(-2*(1-up)+4*3*b*(1-b)+2*Math.sin(up*Math.PI))
  rot=.24-.295*up;dx=R(3*(1-up))
 }
 return [state,lift,rot,31,(t>.32&&t<.42)||(t>3.92&&t<4.05),dx]
}
function scene(t){
 let a=new Canvas(240,135)
 // Simple hard-edged cast shadows
 for(let i=0;i<5;i++){let x=27+28*i;a.rect(x-10,101,21,3,5);a.rect(x-8,102,10,2,2)}
 a.rect(154,101,46,3,5);a.rect(159,100,34,5,2)
 a.stamp(king(...act(t)),152,35)
 // Solve each top edge against the back of its neighbour before drawing.
 // A reversed chain at the end resets the loop without passing through tiles.
 let time=t<4.0?t:2.1-(t-4.0)*2.1, next=0
 for(let i=4;i>=0;i--){
  let start=.60+i*.30
  let contact=i===4?.895:Math.asin((28-13)/34)
  let p=clamp((time-start)/.30)
  let fall=contact*p**(i===0?1.9:1.15)
  if(i<4&&p>=1)fall=next+Math.asin((28*Math.cos(next)-13)/34)
  a.turn(tiles[i],27+i*28,102,13,35,fall)
  next=fall
 }
 if(t>=2.1&&t<2.35){
  let k=R(18*(t-2.1))
  for(const [x,y,u,v] of [[164,77,-1,-2],[163,80,-2,-1],[163,84,-2,1]])a.line(x+u*k,y+v*k,x+u*(k+2),y+v*(k+2),k<2?31:25)
 }
 return a
}
// Keep the action inside the landscape safe area. Extend the room to either side.
const palace=new Canvas(360,135)
for(let x=0;x<360;x++) for(let y=0;y<135;y++){
 const sx=x<60?(60-x)%21:x>=300?239-(x-300)%21:x-60
 let c=hall.at(sx,y)
 if(y<42 && sx>78 && sx<161)c= y<30?2: y<36?3:5
 palace.dot(x,y,c)
}
palace.save('court.png')
const strip=new Canvas(2000,800)
for(let i=0;i<100;i++){
 const frame=scene(i/20)
 for(let y=0;y<80;y++)for(let x=0;x<200;x++)
  strip.dot(i%10*200+x,Math.floor(i/10)*80+y,frame.at(x+8,y+28))
}
strip.save('cascade.png')
// Six block letters in a ten-unit grid. The ㅣ of 미 is a two-pip domino.
let marks=new Canvas(296,52)
function mark(x,y,w,h){ marks.rect(x*4+2,y*4+2,w*4,h*4,31) }
function ring(x,y,w,h){
 mark(x,y,w,2);mark(x,y+h-2,w,2);mark(x,y,2,h);mark(x+w-2,y,2,h)
}
function doTile(x){mark(x,0,9,2);mark(x,1,2,5);mark(x,5,9,2);mark(x+3.5,6,2,3);mark(x-.5,8,10,2)}
doTile(1)
ring(12,1,7,8);mark(20,0,2.5,10)
mark(24.5,0,2,7);mark(25,5,8.5,2);mark(28,6,2,3);mark(24,8,10,2)
// 메 · 이 · 트
ring(37,1,5.5,8);mark(44,0,1.75,10);mark(42,4,3,2);mark(47,0,1.75,10)
ring(50.5,1,7,8);mark(59,0,2,10)
for(let x of [50.5,56.5])for(let y of [1,8])marks.rect(x*4+2,y*4+2,4,4,32)
mark(64,0,9,1.75);mark(64,2.75,8.5,1.5);mark(64,5.25,9,1.75)
mark(64,0,2,7);mark(63.5,8.25,10,1.75)
const logo=new Canvas(302,52)
for(let y=0;y<44;y++)for(let x=0;x<296;x++)if(marks.at(x,y)==31)logo.rect(x+1,y,5,11,0)
for(let y=0;y<44;y++)for(let x=0;x<296;x++)if(marks.at(x,y)==31)logo.rect(x+3,y+3,1,5,x<145?9:8)
for(let y=0;y<44;y++)for(let x=0;x<296;x++)if(marks.at(x,y)==31){
 let ivory=x<145
 let c=marks.at(x,y-2)!=31?(ivory?31:30):marks.at(x,y+2)!=31?(ivory?18:17):ivory?(y<26?31:29):(y<26?27:24)
 logo.dot(x+3,y+2,c)
}
for(let y of [11,31])logo.rect(88,y,4,4,2)
logo.rect(85,23,10,1,9)
logo.save('mate.png')
// Small menu symbols, drawn at the game's native resolution.
function symbol(name,rows,k=1){
 const icon=new Canvas(rows[0].length+4,rows.length+4)
 rows.forEach((line,y)=>[...line].forEach((v,x)=>{if(v!='.')icon.dot(x+2,y+2,({i:31,g:27,b:19,r:20,d:9,s:29})[v])}))
 icon.border(4).save(name+'.png',k)
}
symbol('book',['.iii.....iii.','isssi...isssi','issssi.issssi','issssi.issssi','iiiiii.iiiiii','issssi.issssi','iiiiii.iiiiii','issssi.issssi','iiiiii.iiiiii','....ii.ii....','.....ggg.....'])
symbol('tiles',['.......ggggg.','.......giigg.','..bbbbbg..gg.','..biibbg..gg.','..b..bbggggg.','..b..bbggggg.','..bbbbbggggg.','..bbbbbggggg.','..bbbbbggggg.','..bbbbb......','..bbbbb......'])
symbol('gear',['....iii....','.ii.iii.ii.','.iiiiiiiii.','..iiiiiii..','iiii...iiii','iiii...iiii','iiii...iiii','..iiiiiii..','.iiiiiiiii.','.ii.iii.ii.','....iii....'],2)
