// Renders the Comic shout artwork from design.html into the addon's texture sheets
// and writes Art.lua, the table that says where each picture sits.
// Usage: PLAYWRIGHT_DIR=<node_modules with playwright-core> CHROME=<browser> node tools/export-art.mjs
import {createRequire} from 'module'; import fs from 'fs'; import path from 'path'; import {fileURLToPath} from 'url'; import {execFileSync} from 'child_process';
const {chromium}=createRequire(process.env.PLAYWRIGHT_DIR+'/')('playwright-core');
const here=path.dirname(fileURLToPath(import.meta.url)), out=path.join(here,'../LitanyStreak/Art/'), tmp=fs.mkdtempSync('/tmp/litany-art-');
const b=await chromium.launch({executablePath:process.env.CHROME}); const page=await b.newPage({viewport:{width:2048,height:2048}});
await page.goto('file://'+path.join(here,'design.html')); await page.evaluate(()=>document.fonts.ready); await page.evaluate(()=>document.fonts.load('80px Bangers'));
const data=await page.evaluate(()=>{
  const {T,LOST,layer,deep,star,poly,five,wheel,dots,K}=X, all=[...T,LOST], sheets={}, adv={};
  document.body.innerHTML=''; document.body.style.cssText='margin:0;padding:0;background:transparent'; document.documentElement.style.background='transparent';
  const probe=document.createElementNS('http://www.w3.org/2000/svg','svg'); probe.setAttribute('style','position:absolute;left:0;top:0;overflow:visible;visibility:hidden'); document.body.append(probe);
  const still=s=>s.replace(/animation:[^;"]*;?/g,'').replace(/ class="[^"]*"/g,'');
  const width=(s,size)=>{probe.innerHTML=`<text font-family="Bangers" font-size="${size}" style="font-kerning:none">${s}</text>`;return probe.firstChild.getComputedTextLength()};
  // Painted box of some svg, including strokes
  const box=s=>{probe.innerHTML=s;let r=[1e9,1e9,-1e9,-1e9];probe.querySelectorAll('text,polygon,path,ellipse,rect').forEach(e=>{if(e.closest('defs'))return;const q=e.getBoundingClientRect(),w=(+e.getAttribute('stroke-width')||0)/2+2;r=[Math.min(r[0],q.left-w),Math.min(r[1],q.top-w),Math.max(r[2],q.right+w),Math.max(r[3],q.bottom+w)]});return [Math.floor(r[0]),Math.floor(r[1]),Math.ceil(r[2]),Math.ceil(r[3])]};
  const add=(sheet,name,svg,scale=sheet=='tier4'?1.3:1.5,bb)=>{(sheets[sheet]??=[]).push({name,svg,scale,bb:bb||box(svg)})};
  all.forEach((o,t)=>{
    const f='tier'+t, big=o.bg('x');
    if(t<3||t==5) add(f,`bg${t}`,still(big));
    else{
      const [n,r1,r2,sq]=t==3?[14,178,118,.7]:[17,190,128,.72], S=(a,c,q)=>poly(star(210,140,n,a,c,sq,1.3),q);
      add(f,`bg${t}`,t==3?S(198,132,K)+S(189,125,'#ff8a1f'):S(212,142,K)+S(204,136,'#ffffff'));
      if(t==4) add(f,'glow',S(204,136,'#38e8ff'));
      const spokes=t==3?16:18, bb=box(S(r1,r2,K)), base=t==3?'#ec1c7d':'#ff2412', ray=t==3?'#ff5aa8':'#ffd21a', dot=t==3?dots('d','#6d0046',3.2,.5):dots('d','#9b0000',3.4,.4);
      for(let i=0;i<12;i++) add('rays'+t,`rays${t}_${i}`,`<defs>${dot}<clipPath id="c">${S(r1,r2,K)}</clipPath></defs><g clip-path="url(#c)"><rect width="420" height="280" x="-20" y="-20" transform="scale(1.1)" fill="${base}"/><g transform="rotate(${i*360/spokes/12} 210 140)">${wheel(spokes,t==3?230:240,ray)}</g><rect x="-20" y="-20" width="460" height="320" fill="url(#d)"/></g>`,Math.min(506/(bb[2]-bb[0]),335/(bb[3]-bb[1])),bb);
    }
    // words
    const word=(s,x)=>`<g transform="rotate(${t==5?4:-11} ${o.wx+60} ${o.wy})">${layer(s,x,o.wy,`font-family="Bangers" font-size="${o.ws}" letter-spacing="1"`,[...deep(2+Math.min(t,4),K,9),{f:K,s:K,w:10},{f:o.wc}])}</g>`;
    if(t==4) [...o.word].forEach((c,i)=>add(f,`word4_${i}`,word(c,o.wx+[0,31,50,82,117,154,188,210][i]))); else add(f,'word'+t,word(o.word,o.wx));
    // digits and label: black, white and colour layers kept apart so neighbours overlap correctly
    const size=o.size, base=140+size*.4, grad=`<defs><linearGradient id="n" x1="0" y1="0" x2="0" y2="1"><stop offset=".1" stop-color="${o.num[0]}"/><stop offset=".5" stop-color="${o.num[1]}"/><stop offset=".95" stop-color="${o.num[2]}"/></linearGradient></defs>`;
    const passes=[[...deep(3+Math.min(t,4),K,12),{f:K,s:K,w:13}],...(t>0?[[{f:'#fff',s:'#fff',w:6}]]:[]),[{f:'url(#n)',s:o.edge,w:1.5}]];
    const put=(name,s,fs)=>{const w=width(s,fs);
      passes.forEach((ls,p)=>{const pass=['a','b','c'][t>0?p:p*2], txt=layer(s,210,base,`font-family="Bangers" font-size="${fs}" style="font-kerning:none"`,ls), turn=q=>`<g transform="rotate(${o.tilt} 210 140)">${q}</g>`;
        if(t==5&&/\d/.test(s)){const y=138,z=`${210} ${y}L${210+w*.3} ${y-13}L${210+w*.62} ${y+11}L${210+w} ${y}`;
          ['up','lo'].forEach(h=>add(f,`${name}${pass}_${h}`,grad+`<defs><clipPath id="h"><path d="M0 ${y}L${z}L420 ${y}V${h=='up'?-40:320}H0z"/></clipPath></defs>`+turn(`<g clip-path="url(#h)">${txt}</g>`),1.5,(q=>h=='up'?[q[0],q[1],q[2],Math.min(q[3],y+30)]:[q[0],Math.max(q[1],y-30),q[2],q[3]])(box(turn(txt)))))
        }else add(f,name+pass,grad+turn(txt))});
      return w};
    const A=adv[t]={size,tilt:o.tilt,digits:[]}; for(let i=0;i<10;i++) A.digits.push(put(`n${t}_${i}`,String(i),size));
    if(t==5) A.label=put('l5','LOST',size*.33); else{A.label=put('l'+t,'HEALS'+(t>1?'!':'')+(t==4?'!':''),size*.33); if(t==0) A.one=put('l0one','HEAL',size*.33)}
  });
  // hits, stars and lightning
  add('fx','ring','<ellipse cx="210" cy="140" rx="220" ry="145" fill="none" stroke="#fff" stroke-width="12"/>',1);
  add('fx','flash',poly(star(210,140,10,200,70,.7,2),'#fff'),1);
  const small=c=>poly(five(210,140,13),c,`stroke="${K}" stroke-width="3" stroke-linejoin="round"`);
  add('fx','star3',small('#ffe838'),3); add('fx','star4',small('#fff7b0'),3);
  add('fx','bolt',`<path d="M0 -34L30 -6L14 -2L40 34L-2 8L14 2z" transform="translate(190 140)" fill="#fffde0" stroke="${K}" stroke-width="5" stroke-linejoin="round"/>`,2);
  // record screen
  const shape=(d,c)=>`<polygon points="${d>0?[[14,26],[486,10],[494,432],[6,424]].map(([x,y])=>[x+(x<250?d:-d),y+(y<200?d:-d)]).join(' '):'14,26 486,10 494,432 6,424'}" fill="${c}"/>`;
  add('record','panel',`<defs>${dots('p','#7a2f5c',2.6,.55)}<clipPath id="q">${shape(13,K)}</clipPath></defs><polygon points="22,36 494,20 502,442 14,434" fill="${K}" opacity=".55"/>${shape(0,K)}${shape(5,'#ffffff')}${shape(11,K)}<g clip-path="url(#q)"><rect width="520" height="460" fill="#3a1730"/><g transform="translate(40 100)">${wheel(18,520,'#4a1f3e')}</g><rect width="520" height="460" fill="url(#p)"/></g>`,1.5,[2,4,506,446]);
  const head=(s,x,y,fs,c)=>layer(s,x,y,`font-family="Bangers" font-size="${fs}" letter-spacing="1.5"`,[...deep(5,K,11),{f:K,s:K,w:12},{f:c}]);
  add('record','title',`<g transform="rotate(-4 250 60)">${head('Highest streak!',94,74,56,'#ffe838')}</g>`,1.5);
  for(const [n,c] of [['close','#ff2412'],['closeOver','#ff8a1f']]) add('record',n,`${poly(star(462,40,9,27,18,1,1.3),K,`stroke="${K}" stroke-width="7" stroke-linejoin="round"`)}${poly(star(462,40,9,27,18,1,1.3),c)}<path d="M454 32L470 48M470 32L454 48" stroke="${K}" stroke-width="10" stroke-linecap="round"/><path d="M454 32L470 48M470 32L454 48" stroke="#fff" stroke-width="5" stroke-linecap="round"/>`,2);
  probe.remove(); return {sheets,adv,icon:X.icon(64),logo:X.icon(400)};
});
// Photographs the page and writes it as a texture
const save=async(file,W,H)=>{
  await page.screenshot({path:tmp+'/'+file+'.png',omitBackground:true});
  // 32-bit uncompressed TGA; see-through pixels keep a neighbouring colour so edges do not go dark
  execFileSync('magick',[tmp+'/'+file+'.png','-background','none','(','+clone','-channel','A','-morphology','Dilate','Disk:2','+channel',')','-delete','1','-flip','-depth','8','BGRA:'+tmp+'/'+file+'.raw']);
  // Rows run bottom to top, the order every WoW texture tool writes
  const head=Buffer.alloc(18); head[2]=2; head.writeUInt16LE(W,12); head.writeUInt16LE(H,14); head[16]=32; head[17]=8;
  fs.writeFileSync(out+file+'.tga',Buffer.concat([head,fs.readFileSync(tmp+'/'+file+'.raw')]));
};
const pow=n=>2**Math.ceil(Math.log2(n)), sprites=[];
for(const [file,list] of Object.entries(data.sheets)){
  list.forEach(s=>{s.pw=Math.ceil((s.bb[2]-s.bb[0])*s.scale);s.ph=Math.ceil((s.bb[3]-s.bb[1])*s.scale)});
  const order=[...list]; if(!file.startsWith('rays')) order.sort((a,c)=>c.ph-a.ph);
  let best; for(const W of [256,512,1024,2048]){let x=2,y=2,row=0,ok=true;const pos=[];for(const s of order){if(s.pw+4>W){ok=false;break}if(x+s.pw+2>W){x=2;y+=row+4;row=0}pos.push([x,y]);x+=s.pw+4;row=Math.max(row,s.ph)}if(!ok)continue;const H=pow(y+row+2);if(H<=2048&&(!best||W*H<best.W*best.H))best={W,H,pos}}
  if(!best) throw new Error(file+' does not fit');
  const {W,H,pos}=best;
  await page.setViewportSize({width:W,height:H});
  await page.evaluate(({order,pos})=>{document.body.innerHTML=order.map((s,i)=>{const id=q=>q.replace(/id="([^"]+)"/g,`id="s${i}$1"`).replace(/url\(#([^)]+)\)/g,`url(#s${i}$1)`),u=s.bb;return `<svg style="position:absolute;left:${pos[i][0]}px;top:${pos[i][1]}px" width="${s.pw}" height="${s.ph}" viewBox="${u[0]} ${u[1]} ${s.pw/s.scale} ${s.ph/s.scale}">${id(s.svg)}</svg>`}).join('')},{order,pos});
  await save(file,W,H);
  order.forEach((s,i)=>{const w=s.pw/s.scale,h=s.ph/s.scale,[x,y]=pos[i];sprites.push(`\t${s.name} = { "${file}", ${[x/W,(x+s.pw)/W,y/H,(y+s.ph)/H].map(v=>+v.toFixed(6)).join(', ')}, ${[w,h,s.bb[0]+w/2,s.bb[1]+h/2].map(v=>+v.toFixed(2)).join(', ')} },`)});
  console.log(file,W+'x'+H,list.length);
}
// The addon's icon is a file of its own: LitanyStreak.toc names it
await page.setViewportSize({width:64,height:64}); await page.evaluate(svg=>{document.body.innerHTML=svg},data.icon); await save('icon',64,64); console.log('icon 64x64');
// The same picture for the CurseForge page, which asks for a 400 x 400 PNG
const shop=path.join(here,'../curseforge/'); fs.mkdirSync(shop,{recursive:true});
await page.setViewportSize({width:400,height:400}); await page.evaluate(svg=>{document.body.innerHTML=svg},data.logo); await page.screenshot({path:shop+'logo.png'}); console.log('logo 400x400');
const num=v=>+v.toFixed(2);
fs.writeFileSync(path.join(here,'../LitanyStreak/Art.lua'),`-- Generated by tools/export-art.mjs. Do not edit by hand.
local _, ns = ...

-- name = { sheet, left, right, top, bottom, width, height, centre x, centre y }
-- Sizes and centres are in design units: a 420 x 260 box, y pointing down.
ns.sprites = {
${sprites.join('\n')}
}

-- Lettering measurements per tier (0 to 4, and 5 for a lost streak)
ns.lettering = {
${Object.entries(data.adv).map(([t,a])=>`\t[${t}] = { size = ${a.size}, tilt = ${a.tilt}, label = ${num(a.label)},${a.one?` one = ${num(a.one)},`:''} digits = { [0] = ${a.digits.map(num).join(', ')} } },`).join('\n')}
}

ns.sheets = { ${Object.keys(data.sheets).map(s=>`"${s}"`).join(', ')} }
`);
await b.close();
