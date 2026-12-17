"use strict";
// Only numbers, text and a small closed set of primitives are interpreted here.
// A model response is never inserted as HTML, CSS or executable code.
const PangwenVisual = (() => {
 const paper={ink:"#18332f",gray:"#667b79",green:"#087961",blue:"#3164c6",orange:"#ba5b0d",red:"#b93645",purple:"#7356b2",white:"#ffffff",none:"transparent",
          line:"#d7e5e1",mint:"#d9f3e9",soft:"#eff5f3",sand:"#fff0d6",sky:"#e7efff"};
 const night={ink:"#f6f8fb",gray:"#c6cfd5",green:"#8ee8cd",blue:"#9fbfff",orange:"#ffc17d",red:"#ffa2aa",purple:"#d1b7ff",white:"#191d21",none:"transparent",
          line:"#35434a",mint:"#20483f",soft:"#2c343b",sand:"#523922",sky:"#273956"};
 let C=night;
 const clean=(x,n=80)=>["number","string"].includes(typeof x)?String(x).trim().slice(0,n):"";
 const arr=(x,n=12)=>Array.isArray(x)?x.slice(0,n):[];
 const num=(x,d=0,min=-10000,max=10000)=>Number.isFinite(+x)?Math.max(min,Math.min(max,+x)):d;
 function color(x,d="ink"){
   if(typeof x!=="string")return C[d];
   if(/^#[a-f0-9]{6}$/i.test(x)){
     if(C===night){
       const channels=[1,3,5].map(i=>parseInt(x.slice(i,i+2),16));
       if(channels.every(c=>c>202))return "rgba("+channels.join(",")+",.16)";
       if(channels.every(c=>c<65))return C.ink;
     }
     return x;
   }
   return Object.hasOwn(C,x)?C[x]:C[d];
 }
 const points=(items,max=60)=>arr(items,max).filter(p=>Array.isArray(p)&&p.length>=2&&Number.isFinite(+p[0])&&Number.isFinite(+p[1])).map(p=>[num(p[0],0,-1e10,1e10),num(p[1],0,-1e10,1e10),clean(p[2],14)]);
 function parse(raw) {
   if(!raw || raw.length>120000)throw new Error("图解内容过长");
   const obj=JSON.parse(raw);
   if(!obj || !["array","flow","bars","plot","drawing"].includes(obj.kind))throw new Error("图解类型无法识别");
   const frames=arr(obj.frames??[obj],12).filter(f=>f&&typeof f==="object");
   if(!frames.length)throw new Error("缺少图解步骤");
   return {title:clean(obj.title,80)||"图解",kind:obj.kind,frames};
 }
 function surface(w,h,scale=3) {
   const cvs=document.createElement("canvas");
   cvs.width=Math.round(w*scale);cvs.height=Math.round(h*scale);
   const g=cvs.getContext("2d",{alpha:false});
   g.scale(scale,scale);g.lineCap="round";g.lineJoin="round";
   g.fillStyle=C.white;g.fillRect(0,0,w,h);
   function paint(line,fill,width=1.4) {
     if(fill&&fill!=="none"){g.fillStyle=color(fill);g.fill()}
     if(line&&line!=="none"){g.strokeStyle=color(line);g.lineWidth=num(width,1.4,.3,8);g.stroke()}
   }
   function rect(x,y,width,height,r,line,fill,stroke=1.4) {
     g.beginPath();g.roundRect(x,y,width,height,Math.max(0,Math.min(r,Math.abs(width/2),Math.abs(height/2))));
     paint(line,fill,stroke);
   }
   function circle(x,y,r,line,fill,stroke=1.4) {
     g.beginPath();g.arc(x,y,Math.abs(r),0,2*Math.PI);paint(line,fill,stroke);
   }
   function line(x1,y1,x2,y2,tone="ink",s=1.7,arrow=false) {
     g.beginPath();g.moveTo(x1,y1);g.lineTo(x2,y2);paint(tone,null,s);
     if(arrow) {
       const a=Math.atan2(y2-y1,x2-x1),len=Math.min(9,Math.hypot(x2-x1,y2-y1)*.45);
       for(const t of [-.5,.5])line(x2,y2,x2-len*Math.cos(a+t),y2-len*Math.sin(a+t),tone,s);
     }
   }
   function label(str,x,y,size=14,tone="ink",weight=520,maxWidth=330,align="center") {
     const s=clean(str,100);if(!s)return;
     g.fillStyle=color(tone);
     g.textAlign=align;g.textBaseline="middle";
     g.font=weight+" "+num(size,14,8,32)+"px -apple-system,BlinkMacSystemFont,'PingFang SC',sans-serif";
     g.fillText(s,x,y,Math.max(1,maxWidth));
   }
   return {cvs,g,rect,circle,line,label,paint};
 }
 function arrayFrame(f) {
   const values=arr(f.values).map(x=>clean(x,14)),n=values.length;
   if(!n)throw new Error("缺少数组");
   const a=arr(f.active??f.highlight).map(Number),done=arr(f.done).map(Number),swap=arr(f.swap,2).map(Number);
   const {cvs,g,rect,circle,label,paint,line}=surface(360,158);
   const cell=Math.min(62,325/n),w=cell-(n>8?3:6),h=Math.min(53,Math.max(34,cell-5));
   const x=i=>180+(i-(n-1)/2)*cell,y=75;
   for(let i=0;i<n;i++) {
     const act=a.includes(i)||swap.includes(i),ok=done.includes(i);
     const edge=act?"orange":ok?"green":"line",bg=act?"sand":ok?"mint":"soft";
     rect(x(i)-w/2,y-h/2,w,h,Math.min(9,w/4),C===night?null:edge,bg,act?1.8:1.2);
     label(values[i],x(i),y+1,Math.min(22,w*.58),act?"orange":ok?"green":"ink",630,w-6);
     label(i,x(i),y+h/2+14,11.5,"gray",450);
   }
   if(swap.length===2 && swap.every(i=>Number.isInteger(i)&&i>=0&&i<n)&&swap[0]!==swap[1]){
     const x1=x(swap[0]),x2=x(swap[1]),top=y-h/2-6;
     g.beginPath();g.moveTo(x1,top);g.bezierCurveTo(x1,3,x2,3,x2,top);paint("orange",null,2);
     for(const p of [x1,x2]){line(p-4,top-5,p,top,"orange",2);line(p+4,top-5,p,top,"orange",2)}
   }else{
     for(let i=0;i<n;i++)if(a.includes(i))line(x(i),18,x(i),y-h/2-6,"orange",1.9,true);
   }
   const legend=[];
   if(a.length||swap.length)legend.push(["orange",swap.length?"本步交换":"当前关注"]);
   if(done.length)legend.push(["green","已确定"]);
   legend.push(["gray","下标从 0 开始"]);
   const len=legend.length;
   legend.forEach(([k,v],i)=>{const xx=177+(i-(len-1)/2)*99;circle(xx-33,141,3.5,null,k);label(v,xx-24,141,11.5,"gray",470,84,"left")});
   return cvs;
 }
 function flowFrame(f) {
   const nodes=arr(f.nodes,7).map(x=>clean(x?.text??x?.label??x,42));
   if(!nodes.length)throw new Error("缺少流程节点");
   const active=arr(f.active).map(Number);
   const step=nodes.length>4?48:57, h=nodes.length*step+10;
   const {cvs,rect,circle,label,line}=surface(360,h);
   nodes.forEach((s,i)=>{
     const y=23+step*i,focus=active.includes(i)||(!active.length&&nodes.length-1===i);
     rect(25,y-16,310,33,9,C===night?null:focus?"green":"line",focus?"mint":"soft",focus?1.5:1);
     circle(45,y+.5,10,null,focus?"green":"white");label(i+1,45,y+1,12,focus?"white":"gray",600);
     label(s,190,y+1,14,focus?"green":"ink",560,249);
     if(i<nodes.length-1)line(180,y+20,180,y+step-19,"gray",1.5,true);
   });
   return cvs;
 }
 function barsFrame(f) {
   const values=arr(f.values,7).map(v=>num(v,0,0,1e12)),names=arr(f.labels,7),unit=clean(f.unit,8);
   if(!values.length)throw new Error("缺少数值");
   const max=Math.max(...values)||1, active=arr(f.active).map(Number),gap=values.length>5?34:40;
   const {cvs,rect,label}=surface(360,values.length*gap+23);
   values.forEach((v,i)=>{
     const y=gap*(i+.5)+11,primary=active.includes(i)||(!active.length&&v===max);
     label(names[i]??i+1,81,y,13,"ink",510,71,"right");
     rect(91,y-8,172,16,5,null,"soft");
     if(v>0)rect(91,y-8,172*v/max,16,5,null,primary?"green":"#9ebbe3");
     label(v+unit,273,y,13,primary?"green":"ink",600,78,"left");
   });
   return cvs;
 }
 function plotFrame(f) {
   const data=arr(f.series??[{name:f.name,points:f.points}],3).map(s=>({name:clean(s?.name,20),points:points(s?.points)})).filter(s=>s.points.length>1);
   if(!data.length)throw new Error("曲线数据不完整");
   const marks=points(f.markers,8);
   const all=[...data.flatMap(s=>s.points),...marks],xs=all.map(p=>p[0]),ys=all.map(p=>p[1]);
   const {cvs,g,label,line,circle,paint}=surface(360,247);
   const x0=Math.min(...xs),x1=Math.max(...xs),y0=Math.min(...ys),y1=Math.max(...ys);
   const lo=x0===x1?x0-1:x0,hi=x0===x1?x1+1:x1,bot=y0===y1?y0-1:y0,top=y0===y1?y1+1:y1;
   const tx=x=>44+286*(x-lo)/(hi-lo),ty=y=>195-163*(y-bot)/(top-bot);
   const fmt=n=>Number(n.toPrecision(3)).toString();
   for(let i=0;i<=4;i++){
     const a=lo+(hi-lo)*i/4,b=bot+(top-bot)*i/4;
     line(tx(a),32,tx(a),195,"line",.8);line(44,ty(b),330,ty(b),"line",.8);
     label(fmt(a),tx(a),208,10,"gray",450,47);label(fmt(b),36,ty(b),10,"gray",450,32,"right");
   }
   line(44,195,334,195,"gray",1);line(44,195,44,28,"gray",1);
   if(lo<0&&hi>0)line(tx(0),32,tx(0),195,"gray",.9);
   if(bot<0&&top>0)line(44,ty(0),330,ty(0),"gray",.9);
   label(f.y||"y",44,15,12,"gray",550,112,"left");
   label(f.x||"x",332,229,12,"gray",550,96,"right");
   const colors=["green","blue","orange"];
   data.forEach((s,i)=>{
     g.beginPath();s.points.forEach(([x,y],j)=>j===0?g.moveTo(tx(x),ty(y)):g.lineTo(tx(x),ty(y)));
     paint(colors[i],null,2.4);
     if(s.name){line(18+i*87,229,30+i*87,229,colors[i],2.5);label(s.name,35+i*87,229,11,"ink",540,62,"left")}
   });
   marks.forEach(([x,y,t])=>{
     circle(tx(x),ty(y),4.2,"white","orange",1.5);
     label(t,Math.min(299,Math.max(65,tx(x))),ty(y)+(ty(y)<50?15:-13),11.5,"orange",630,70);
   });
   return cvs;
 }
 function drawingFrame(f) {
   const {cvs,g,rect,line,circle,paint,label}=surface(360,240);
   let count=0;
   for(const raw of arr(f.shapes,120)) {
     if(!Array.isArray(raw))continue;
     const [kind,a,b,c,d,e,h]=raw,x=num(a),y=num(b);
     switch(kind){
       case "line":case "arrow":line(x,y,num(c),num(d),e||"ink",num(h,2,.5,8),kind==="arrow");break;
       case "circle":circle(x,y,num(c),d||"ink",e||"none");break;
       case "rect":rect(x,y,num(c),num(d),3,e||"ink",h||"none");break;
       case "text":label(c,x,y,num(e,14,9,24),d||"ink",550,Math.max(14,Math.min(x,360-x)*2-5));break;
       case "poly":case "polygon":{
         const p=points(a,100);if(p.length<2)continue;
         g.beginPath();p.forEach(([xx,yy],i)=>i?g.lineTo(num(xx),num(yy)):g.moveTo(num(xx),num(yy)));
         if(kind==="polygon")g.closePath();paint(b||"ink",c||"none",1.8);break;
       }
       default:continue;
     }
     count++;
   }
   if(!count)throw new Error("没有可显示的图形");
   return cvs;
 }
 const painters={array:arrayFrame,flow:flowFrame,bars:barsFrame,plot:plotFrame,drawing:drawingFrame};
 function render(spec,index) {
    const f=spec.frames[index];
    const canvas=painters[spec.kind](f);
    canvas.setAttribute("role","img");
    canvas.setAttribute("aria-label",[spec.title,clean(f.label),clean(f.caption,450),arr(f.values??f.nodes).join("、")].filter(Boolean).join("。"));
    return canvas;
 }
 function png(spec,i) {
    C=paper;
    try{return onPaper(spec,i)}finally{C=night}
 }
 function onPaper(spec,i) {
    const frame=spec.frames[i],image=render(spec,i),h=image.height/3;
    const sub=clean(frame.caption,360),lines=[];
    const measure=image.getContext("2d");
    measure.font="13px -apple-system,BlinkMacSystemFont,'PingFang SC',sans-serif";
    let s="";
    for(const ch of sub){
      if(ch==="\n"||measure.measureText(s+ch).width>324){lines.push(s);s=""}
      if(ch!=="\n")s+=ch;
    }
    if(s)lines.push(s);
    const {cvs,g,label,line}=surface(360,Math.ceil(h+67+lines.length*20));
    label(spec.title,14,21,16,"ink",660,271,"left");
    label((i+1)+" / "+spec.frames.length,344,21,12,"green",610,58,"right");
    line(14,39,346,39,"line",1);
    g.drawImage(image,0,43,360,h);
    lines.forEach((l,j)=>label(l,17,h+54+j*20,13,"ink",440,326,"left"));
    return cvs.toDataURL("image/png");
 }
 function openViewer(title,build,i) {
    sheet("viewer",title);
    const box=el("div","viewer"),bar=el("div","zoom"),scroll=el("div","zoomScroll");
    const image=build(i),pct=el("span","","100%");
    let zoom=1;
    const dec=mini("minus","缩小",()=>scale(-.5)),inc=mini("plus","放大",()=>scale(.5));
    function scale(step){
      zoom=Math.min(4,Math.max(1,zoom+step));
      image.style.width=zoom*100+"%";pct.textContent=zoom*100+"%";
      dec.disabled=zoom<=1;inc.disabled=zoom>=4;
    }
    bar.append(dec,pct,inc);scroll.append(image);box.append(scroll,bar);content.append(box);scale(0);
 }
 function mount(pre,raw,final) {
   if(!final){
     const wait=el("div","drawingWait");wait.append(el("i","spinner"),el("span","","正在绘制图解…"));
     pre.replaceWith(wait);return;
   }
   try {
     const spec=parse(raw);
     const fig=el("figure","diagram"),head=el("div","visualHead"),stage=button("",()=>expand(),"stage");
     const info=el("figcaption","visualInfo"),steps=el("div","steps"),tools=el("div","visualTools");
     let index=0,timer=null;
     const total=spec.frames.length;
     const prev=mini("back","上一步",()=>{pause();show(index-1)}), next=mini("next","下一步",()=>{pause();show(index+1)});
     const play=mini("play","播放步骤",()=>{
       if(timer){pause();return}
       if(index===total-1)show(0);
       play.replaceChildren(ico("pause",15));play.title="暂停";play.setAttribute("aria-label",play.title);
       timer=setInterval(()=>{
         if(!fig.isConnected || page){pause();return}
         show(index+1);
         if(index===total-1)pause();
       },2600);
     });
     const counter=el("span","stepCount"),track=el("div","stepTrack");
     function pause(){
       if(timer){clearInterval(timer);timer=null}
       play.replaceChildren(ico("play",15));play.title="播放步骤";play.setAttribute("aria-label",play.title);
     }
     function expand(){
       pause();
       openViewer(spec.title,j=>render(spec,j),index);
       const bar=el("div","largeTools"),cap=el("p","note");
       const enlarged=content.querySelector(".zoomScroll");
       function refresh(j) {
          show(j);const visual=render(spec,index);
          visual.style.width=enlarged.firstElementChild.style.width;enlarged.replaceChildren(visual);
          enlarged.scrollLeft=0;enlarged.scrollTop=0;
          cap.textContent=(index+1)+"/"+total+"　"+clean(spec.frames[index].caption,500);
          left.disabled=index===0;right.disabled=index===total-1;
       }
       const left=button("上一步",()=>refresh(index-1),"","back");
       const right=button("下一步",()=>refresh(index+1),"","next");
       if(total>1)bar.append(left,right);
       bar.append(button("保存",()=>save("savePNG"),"","download"));
       content.append(cap,bar);refresh(index);
     }
     function save(action){
       pause();
       try {bridge(action,png(spec,index))}
       catch(_){toast("这张图暂时无法导出。")}
     }
     function show(i) {
       index=Math.min(total-1,Math.max(0,i));
       const f=spec.frames[index];
       let image;
       try{image=render(spec,index)}
       catch(_){image=el("div","problem","这一步的图形数据不完整，可查看解说。")}
       stage.replaceChildren(image);stage.title="点击放大";
       info.replaceChildren();
       if(clean(f.label))info.append(el("b","",clean(f.label,96)));
       if(clean(f.caption))info.append(el("span","",clean(f.caption,660)));
       info.hidden=!info.hasChildNodes();
       prev.disabled=index===0;next.disabled=index===total-1;
       counter.textContent=(index+1)+" / "+total;
       Array.from(track.children).forEach((b,i)=>{
         b.classList.toggle("on",i<=index);b.setAttribute("aria-pressed",i===index);
       });
     }
     for(let i=0;i<total;i++){
       const tick=button("",()=>{pause();show(i)});
       tick.title="第 "+(i+1)+" 步";tick.setAttribute("aria-label",tick.title);track.append(tick);
     }
     const ask=button(total>1?"问这一步":"追问这张图",()=>{
       pause();
       const f=spec.frames[index],t=clean(f.caption||f.label,320);
       askAbout("关于《"+spec.title+"》"+(total>1?"第 "+(index+1)+" 步":"")+(t?"「"+t+"」":"")+"，");
     },"askVisual","chat",13);
     head.append(ico("diagram",16),el("strong","",spec.title),mini("expand","放大查看",expand));
     stage.setAttribute("aria-label","放大查看"+spec.title);
     steps.append(play,prev,track,next,counter);steps.hidden=total<=1;
     info.setAttribute("aria-live","polite");
     tools.append(ask,mini("copy","复制这张图",()=>save("copyPNG")),mini("download","保存当前图为 PNG",()=>save("savePNG")));
     fig.append(head,stage,steps,info,tools);show(0);
     pre.replaceWith(fig);
   } catch(_) {
     const bad=el("div","diagramError");
     bad.append(note("图解数据不完整，文字解释仍可阅读。"),button("重新画图",()=>askAbout("请把上一条回答重新画成图解，","diagram"),"","redo"));
     pre.replaceWith(bad);
   }
 }
 function picture(id) {
    const fig=el("figure","diagram picture"),header=el("div","visualHead"),actions=el("div","visualTools"),stage=button("",expand,"stage");
    fig.dataset.picture=id;
    const img=el("img");img.alt="旁问生成的插图";
    const wait=el("div","drawingWait","正在读取插图…");
    function expand(){
      if(img.src)openViewer("插图",()=>img.cloneNode(true),0);
    }
    header.append(ico("photo",16),el("strong","","教学插图"),mini("expand","放大查看",expand));
    actions.append(button("追问这张图",()=>{
      bridge("attach",view.id,id);input.focus();
    },"askVisual","chat",13),mini("copy","复制插图",()=>bridge("copyPNG","",id)),mini("download","保存插图",()=>bridge("savePNG","",id)));
    stage.setAttribute("aria-label","放大查看插图");
    stage.append(wait);fig.append(header,stage,actions);
    fig.showImage=url=>{
      if(!url?.startsWith("data:image/png;base64,")){
        wait.textContent="插图文件已不可用。";actions.hidden=true;return;
      }
      img.onload=()=>{const sticky=followBottom;stage.replaceChildren(img);if(sticky)bottom()};
      img.onerror=()=>{wait.textContent="图片暂时无法显示。"};
      img.src=url;
    };
    bridge("picture",view.id,id);
    return fig;
 }
 return {parse,render,mount,png,picture};
})();
