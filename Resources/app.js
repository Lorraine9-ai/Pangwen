"use strict";
const $ = id => document.getElementById(id);
const icons = {
 sync:'<path d="M3 11a9 9 0 0 1 15.4-5.4L21 9m0-6v6h-6M21 13a9 9 0 0 1-15.4 5.4L3 15m0 6v-6h6"/>',
 diagram:'<rect x="3" y="3" width="7" height="6" rx="1.6"/><rect x="14" y="15" width="7" height="6" rx="1.6"/><path d="M6.5 10v6q0 2 2 2h5M14 6h3q1 0 1 2v3m-3-2 3 3 3-3"/>',
 photo:'<rect x="3" y="3" width="18" height="18" rx="3"/><circle cx="8.5" cy="8.5" r="1.5"/><path d="m3 17 5-5 5 5 4-5 4 4"/>',
 expand:'<path d="M9 4H4v5m11-5h5v5M4 15v5h5m6 0h5v-5"/>',
 download:'<path d="M4 15v4q0 1 2 1h12q2 0 2-1v-4M12 3v12m-5-5 5 5 5-5"/>',
 next:'<path d="m10 5 7 7-7 7"/>',
 play:'<path fill="currentColor" stroke="none" d="M6 4q0-2 2-1l13 8q1.6 1 0 2L8 21q-2 1-2-1Z"/>',
 pause:'<path stroke-width="4" d="M8 5v14M16 5v14"/>',
 quote:'<path d="M9 6H4v7h5q0 4-5 5m16-12h-5v7h5q0 4-5 5"/>',
 history:'<path d="M3 12a9 9 0 1 0 2-5.7L3 9m0-5v5h5"/><path d="M12 7v5l3 2"/>',
 plus:'<path d="M12 4v16M4 12h16"/>',
 pin:'<path d="m15 3 6 6-3 1-4 5v4l-9-9h4l5-4zM9.5 14.5 4 20"/>',
 more:'<g fill="currentColor" stroke="none"><circle cx="4.5" cy="12" r="1.65"/><circle cx="12" cy="12" r="1.65"/><circle cx="19.5" cy="12" r="1.65"/></g>',
 x:'<path d="m6 6 12 12M18 6 6 18"/>',
 down:'<path d="m6 9 6 6 6-6"/>',
 back:'<path d="m14 5-7 7 7 7"/>',
 up:'<path d="M12 20V4m-7 7 7-7 7 7"/>',
 arrowDown:'<path d="M12 4v16m-7-7 7 7 7-7"/>',
 book:'<path d="M3 5q4-2 9 1 5-3 9-1v14q-4-2-9 1-5-3-9-1zM12 6v14"/>',
 copy:'<rect x="8" y="8" width="13" height="13" rx="3"/><path d="M15 5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2"/>',
 check:'<path d="m4 12 5 5L20 6"/>',
 trash:'<path d="M4 6h16m-14 0 1 15h10l1-15M9 6V3h6v3M10 10v7m4-7v7"/>',
 stop:'<rect fill="currentColor" stroke="none" x="5" y="5" width="14" height="14" rx="3"/>',
 chat:'<path d="M20 14a4 4 0 0 1-4 4H9l-5 3V7q0-4 4-4h8q4 0 4 4zM8 9h8m-8 4h5"/>',
 sparkle:'<path d="M10 3c1.5 7.1 2.5 8 9 9-6.5 1-7.5 2-9 9-1.2-7-2.5-8-8-9 5.5-1 6.8-2 8-9Zm9 0v5m-2.5-2.5h5"/>',
 follow:'<circle cx="12" cy="12" r="7.5"/><circle cx="12" cy="12" r="2.3"/><path d="M12 2v3m0 14v3M2 12h3m14 0h3"/>',
 export:'<path d="M4 14v4q0 3 3 3h10q3 0 3-3v-4M12 15V3m-5 5 5-5 5 5"/>',
 dock:'<rect x="2.5" y="4" width="19" height="16" rx="3"/><path d="M15 4v16"/>',
 enter:'<path d="M20 5v9H4m5-5-5 5 5 5"/>',
 minus:'<path d="M5 12h14"/>',
 font:'<path d="m3 19 6-14 6 14M6 14h6m3 5 3.5-8 3.5 8m-5-3h3"/>',
 off:'<path d="M12 2v10M6 6a9 9 0 1 0 12 0"/>',
 edit:'<path d="m4 16 12-12 4 4L8 20H4zm10-9 3 3"/>',
 shield:'<path d="m12 3 8 3v6c0 5-5 8-8 9-3-1-8-4-8-9V6zM8.5 12l2.5 2.5 4.5-5"/>',
 redo:'<path d="M3 11a9 9 0 1 1 2.5 7M3 5v6h6"/>',
};
function ico(name,size=17) {
 const svg = document.createElementNS("http://www.w3.org/2000/svg","svg");
 for (const [k,v] of Object.entries({width:size,height:size,viewBox:"0 0 24 24",fill:"none",stroke:"currentColor","stroke-width":1.8,"stroke-linecap":"round","stroke-linejoin":"round","aria-hidden":"true"})) svg.setAttribute(k,v);
 svg.innerHTML = icons[name] || "";
 return svg;
}
document.querySelectorAll("[data-ico]").forEach(el => {
 const n = el.dataset.ico;
 el.append(ico(n,n==="down"?13:n==="book"?15:17));
 if(el.title) el.setAttribute("aria-label",el.title);
});
function el(tag,cls="",txt="") {
 const node = document.createElement(tag);
 if(cls) node.className = cls;
 if(txt) node.textContent = txt;
 return node;
}
function button(label,fn,cls="",icon="",size=15) {
 const b=el("button",cls);
 if(icon) b.append(ico(icon,size));
 if(label) b.append(document.createTextNode(label));
 b.onclick=fn;
 return b;
}
function mini(icon,title,fn) {
 const b=button("",fn,"",icon);
 b.title=title;b.setAttribute("aria-label",title);
 return b;
}
function bridge(action,value="",id="",extra={}) {window.webkit.messageHandlers.bridge.postMessage({action,value,id,...extra})}
let view = null, page="", hotkey=false, toastTimer, followBottom=true, composing=false, focusReturn, sendLock=false;
let sources=[], turns=[], previewBack="", openOriginal="", turnQuery="", searchDelay, previewQuery="";
const log=$("log"),input=$("input"),content=$("content");
const efforts={low:"快速",medium:"均衡",high:"深入"};
const renderer=window.markdownit({html:false,breaks:true,linkify:false,typographer:false,highlight:null});
renderer.disable("image");
// Parse TeX before Markdown processes backslashes or emphasis, never inside code spans.
renderer.inline.ruler.before("escape","formula",(state,silent)=>{
 const s=state.src,i=state.pos;
 let open,close,display;
 if(s.startsWith("$$",i)){open=close="$$";display=true}
 else if(s.startsWith("\\[",i)){open="\\[";close="\\]";display=true}
 else if(s.startsWith("\\(",i)){open="\\(";close="\\)";display=false}
 else if(s[i]==="$"&&!/\s/.test(s[i+1]||" ")){open=close="$";display=false}
 else return false;
 let end=s.indexOf(close,i+open.length);
 while(end!==-1&&s[end-1]==="\\")end=s.indexOf(close,end+close.length);
 if(end<0 || end+close.length>state.posMax || end===i+open.length)return false;
 if(open==="$"&&(/\s/.test(s[end-1])||/\d/.test(s[end+1]||"")))return false;
 const tex=s.slice(i+open.length,end);
 if(tex.length>12000 || (!display && tex.includes("\n")))return false;
 if(!silent){
  const token=state.push("formula","math",0);
  token.content=tex;token.meta={display,raw:s.slice(i,end+close.length)};
 }
 state.pos=end+close.length;
 return true;
});
renderer.renderer.rules.formula=(tokens,index,options,env)=>{
 const t=tokens[index];
 if(env.final && window.katex){
   try {return window.katex.renderToString(t.content,{displayMode:t.meta.display,throwOnError:true,trust:false,strict:"ignore",maxExpand:350,maxSize:12})}
   catch(_){}
 }
 return renderer.utils.escapeHtml(t.meta.raw);
};

renderer.validateLink = url => /^https?:\/\/[^\s]+$/i.test(url);
function rich(value,box,final=true,message=null) {
 // Disable user HTML and all network-backed embeds. Parse math only on complete messages.
 box.innerHTML=renderer.render(value,{final});
 for (const a of box.querySelectorAll("a")) {
   const href=a.getAttribute("href");a.removeAttribute("href");a.tabIndex=0;a.setAttribute("role","link");a.title=href;
   a.onclick=e=>{e.preventDefault();if(href)bridge("link",href)};
   a.onkeydown=e=>{if(e.key==="Enter")a.click()};
 }
 for(const table of Array.from(box.querySelectorAll("table"))) {
   const wrap=el("div","table");table.replaceWith(wrap);wrap.append(table);
 }
 for(const pre of Array.from(box.querySelectorAll("pre"))) {
   const code=pre.querySelector("code");
   if(!code) continue;
   const wrap=el("div","codebox"),bar=el("div","codebar");
   const lang=(code.className.match(/language-([a-z0-9_.+-]+)/i)||[])[1]||"code";
   if(message && (["pangwen","diagram"].includes(lang.toLowerCase()) ||
     (lang==="json" && /"kind"\s*:\s*"(array|flow|drawing|bars|plot)"/.test(code.textContent) && code.textContent.includes('"frames"')))){
     PangwenVisual.mount(pre,code.textContent,final);continue;
   }
   bar.append(el("span","",lang),button("复制",()=>bridge("copy",code.textContent),"","copy",12));
   pre.replaceWith(wrap);wrap.append(bar,pre);
 }
 if(final&&message?.links)linkCitations(box,message.links);
}
function linkCitations(box,links) {
 const walker=document.createTreeWalker(box,NodeFilter.SHOW_TEXT),items=[];
 while(walker.nextNode()){
   const t=walker.currentNode;
   if(t.data.includes("轮")&&!t.parentElement.closest("pre,code,a,.katex,button,figure"))items.push(t);
 }
 for(const t of items){
   const src=t.data,frag=document.createDocumentFragment();let at=0;
   for(const m of src.matchAll(/[\[【]第\s*(\d{1,5})\s*轮[\]】]/g)){
      const id=links[m[1]];if(!id)continue;
      const b=button("第 "+m[1]+" 轮",()=>preview(id),"citation","book",11);
      b.title="查看本次引用的原文";
      frag.append(src.slice(at,m.index),b);at=m.index+m[0].length;
   }
   if(at){frag.append(src.slice(at));t.replaceWith(frag)}
 }
}
function askAbout(text,mode="") {
 if(view.busy){toast("请等待当前回复完成。");return}
 if(mode)bridge("choose","visual",mode);
 setInput((input.value?input.value.trimEnd()+"\n":"")+text);
}
function visualSheet() {
 if(view.busy)return;
 sheet("visual","这次怎样讲解");
 const options=[
  ["auto","自动","按问题需要配图，也可以直接说“画图解释”。","sparkle"],
  ["diagram","分步图解","画出过程、比较、函数或示意图，可逐步播放。","diagram"],
  ["illustration","生成插图","调用图像生成，适合场景、结构和教学插画。","photo"]
 ];
 for(const [id,name,sub,icon] of options)content.append(row(name,sub,()=>{choose("visual",id);focus()},icon,view.visual===id));
 content.append(note("选择只对下一次提问生效。生成插图需要更多时间，使用当前 ChatGPT 账号的图像额度。"));
}
function rangeSheet() {
 if(view.busy)return;
 sheet("range","同步上下文");
 const num=view.passage?.number||0;
 for(const [k,label,desc] of [
   ["through","到这条回答为止","包含第 1 至 "+num+" 轮。跟随最新回答时会持续更新。"],
   ["all","整个会话","带入当前会话的 "+view.count+" 轮，包括指定回答之后的补充。"],
   ["one","仅这一轮","只带入第 "+num+" 轮的问题和可见回复。"]]){
    content.append(row(label,desc,()=>{choose("scope",k);focus()},"book",view.scope===k));
 }
 content.append(separator(),row("独立侧聊","不附带 Codex 原文",()=>choose("none"),"chat"),
   note("上下文只在发送时交给模型。超长会话会优先选取指定段落、相关问答和近期内容。当前侧聊中最近 12 次已完成的问答另行带入。"));
}
function toast(text) {
 clearTimeout(toastTimer);$("toast").textContent=text;$("toast").hidden=false;
 toastTimer=setTimeout(()=>$("toast").hidden=true,2600);
}
function resizeInput() {
 input.style.height="0px";input.style.height=(input.scrollHeight+1)+"px";
 $("send").disabled=!view || (!view.busy && (!input.value.trim() || !view.cli || sendLock));
 if(followBottom) bottom();
}
function setInput(text) {
 input.value=text;bridge("edit",text,view.id);resizeInput();input.focus();
 input.setSelectionRange(text.length,text.length);
}
function bottom() {
 log.scrollTop=log.scrollHeight;followBottom=true;$("bottom").hidden=true;
}
log.onscroll=()=>{followBottom=log.scrollHeight-log.scrollTop-log.clientHeight<46;$("bottom").hidden=followBottom || !view?.messages.length};
$("bottom").onclick=bottom;
function focus() { if(!page) input.focus() }
function choose(value,id="") {
 if(view.busy) {toast("请先停止或等待当前回复完成。");return}
 closeSheet(false);bridge("choose",value,id);
}
function setting(id,value) { bridge("settings",String(value),id) }
function send() {
 if(view.busy) {bridge("stop");return}
 if(!input.value.trim() || sendLock || !view.cli) return;
 sendLock=true;followBottom=true;resizeInput();
 bridge("send",input.value,view.id,{seen:view.passage?.id||"",quote:view.quote,image:view.attached,scope:view.scope,visual:view.visual});
}
$("send").onclick=send;
input.oninput=()=>{if(!view)return;bridge("edit",input.value,view.id);resizeInput()};
input.oncompositionstart=()=>composing=true;
input.oncompositionend=()=>composing=false;
input.onkeydown=e=>{
 if(!view || e.key!=="Enter" || e.isComposing || composing || e.keyCode===229) return;
 if(!e.shiftKey && (e.metaKey || (view.enterSends && !e.altKey && !e.ctrlKey))) {
    e.preventDefault();
    if(!view.busy)send();
 }
};
document.addEventListener("keydown",e=>{
 if(e.isComposing || composing || e.keyCode===229)return;
 if(e.key==="Escape") {
    e.preventDefault();
    if(page)closeSheet();
    else bridge("hide");
 }else if(page && e.key==="Tab"){
   const all=[...$("sheet").querySelectorAll("button:not([disabled]):not([hidden]),input,a[tabindex]")].filter(x=>x.getClientRects().length);
   if(!all.length)return;
   if(e.shiftKey && document.activeElement===all[0]) {e.preventDefault();all.at(-1).focus()}
   else if(!e.shiftKey && document.activeElement===all.at(-1)) {e.preventDefault();all[0].focus()}
 }
});
$("pin").onclick=()=>setting("floating",view.floating?"no":"yes");
$("hide").onclick=()=>bridge("hide");
$("new").onclick=()=>{choose("new");focus()};
$("source").onclick=()=>bridge("sources");
$("ref").onclick=()=>{turnQuery="";bridge("passages")};
$("range").onclick=rangeSheet;
$("visual").onclick=visualSheet;
$("resync").onclick=()=>{
 if(view.busy)return;
 if(!view.follow||view.route!==view.source||!view.source)choose("follow");else bridge("sync");
};
$("inspect").onclick=()=>preview(view.passage?.id);
$("history").onclick=historySheet;
$("more").onclick=settingsSheet;
$("effort").onclick=effortSheet;
function updateAlert(v){
 const a=$("alert");a.replaceChildren();
 if(v.storageError) a.textContent=v.storageError;
 else if(!v.cli) a.textContent="找不到 Codex CLI，请安装并登录 ChatGPT 桌面端。";
 else if(v.follow && v.route!==v.source && v.source && !v.busy){
    a.append(el("div","",v.route?"Codex 已切换对话，草稿还在这里。":"未识别当前对话。请确认是否继续使用原文。"),
             button("留在原对话",()=>choose("pin")));
    if(v.route) a.append(button("切到新对话",()=>choose("follow")));
    else a.append(button("独立侧聊",()=>choose("none")));
 }else if(!v.follow && v.source && v.route && v.source!==v.route){
    a.append(el("span","","已固定到另一条会话。"),button("同步当前窗口",()=>choose("follow")));
 }else if(v.error) {
    a.append(el("span","",v.error),button("选择对话",()=>bridge("sources")));
 }else if(v.follow && !v.source && v.route) {
    a.append(el("div","","已检测到本机对话。"),button("跟随 Codex",()=>choose("follow")),button("独立侧聊",()=>choose("none")));
 }
 a.hidden=!a.hasChildNodes();
}
function empty(v) {
 const bound=!!v.source;
 $("welcome").textContent=bound?"想追问哪一点？":"从这里开始侧聊";
 $("explain").textContent=bound?"已关联上方的 Codex 对话。你可以直接问，\n也能按轮次找原文，或让旁问画图讲解。":"可以独立提问，也可以关联一条 Codex 对话。\n侧聊会自动保存在这台 Mac 上。";
 const ideas=$("ideas");ideas.replaceChildren();
 if(bound) {
   ideas.append(button("举个例子",()=>setInput("能举个具体的例子解释这条回答吗？")),button("提炼重点",()=>setInput("请用三句话概括这条回答的重点。")),button("画图解释",()=>askAbout("请把这条回答的重点画成分步图解。","diagram"),"","diagram",14));
 } else {
   ideas.append(button("选择 Codex 对话",()=>bridge("sources"),"","chat"));
   if(v.route)ideas.append(button("跟随当前对话",()=>choose("follow"),"","follow"));
 }
}
function renderTurn(m,node) {
 let body=node.querySelector(".answer"),status=node.querySelector(".answerStatus"),foot=node.querySelector(".msgfoot");
 if(!body){
    node.className="exchange";
    const question=el("div","qside");
    if(m.reference) {
        const ref=button("",()=>preview(m.referenceID),"qmeta","book",12);
        const where=m.number?"第 "+m.number+" 轮 · ":"";
        ref.title=[m.contextInfo,m.reference,m.quote].filter(Boolean).join("\n");
        ref.append(el("span","",where+(m.quote?"“"+m.quote+"”":m.reference)));
        question.append(ref);
    }
    const qbody=el("div","qbody",m.question);question.append(qbody);
    const by=el("div","msgmeta");
    const stamp=new Date(m.created*1000).toLocaleTimeString("zh-CN",{hour:"2-digit",minute:"2-digit",hour12:false});
    by.append(ico("sparkle",15),el("span","","GPT-6.3 Astra"),el("time","",stamp));
    if(m.contextInfo && m.number)by.append(button(m.contextInfo,()=>preview(m.referenceID),"contextInfo"));
    body=el("div","rich answer");status=el("div","answerStatus");foot=el("div","msgfoot");
    node.append(question,by,el("div","media"),body,status,foot);
 }
 if(node._reply===m.reply && node._state===m.state && node._pic===m.picture && node._warning===m.mediaWarning)return;
 node._reply=m.reply;node._state=m.state;node._warning=m.mediaWarning;
 if(node._pic!==m.picture){
   node._pic=m.picture;
   const media=node.querySelector(".media");media.replaceChildren();
   if(m.picture)media.append(PangwenVisual.picture(m.picture));
 }
 const streaming=["connecting","waiting","streaming","drawing"].includes(m.state);
 body.hidden=!m.reply;
 if(m.reply)rich(m.reply,body,!streaming,m);
 else body.replaceChildren();
 status.replaceChildren();foot.replaceChildren();
 if(streaming && (!m.reply || m.state==="drawing")){
    const state=m.state==="drawing"?"正在生成插图…":m.state==="connecting"?"正在连接 Codex…":m.visual==="diagram"?"正在构思图解…":m.picture?"正在补充解释…":"正在思考…";
    const w=el("div","waiting");w.setAttribute("role","status");w.append(el("i","spinner"),el("span","",state));status.append(w);
 }
 if(m.error || m.mediaWarning)status.append(el("div","problem",m.error||m.mediaWarning));
 if(!streaming) {
    if(m.reply)foot.append(mini("copy","复制回答",()=>bridge("copy",m.reply)));
    if(m.error)foot.append(button("重新提问",()=>{ if(m.referenceID && m.referenceID!==view.passage?.id)choose("passage",m.referenceID);if(m.visual)bridge("choose","visual",m.visual);setInput(m.question) },"retry","redo",13));
    else {
       foot.append(mini("edit","再次编辑问题",()=>setInput(m.question)));
       if(m.reply && !body.querySelector(".diagram")&&!m.picture)foot.append(button("用图解释",()=>{
          if(view.busy)return;
          if(m.referenceID&&m.referenceID!==view.passage?.id)choose("passage",m.referenceID);
          askAbout("请画图解释这次问答中的重点。\n问题是“"+m.question.slice(0,240)+"”\n回答片段是“"+m.reply.slice(0,480)+"”","diagram");
       },"retry","diagram",13));
    }
 }
 foot.hidden=!foot.childElementCount;
}
function composeChips(v){
 const box=$("attached");box.replaceChildren();
 if(v.quote) {
    const chip=el("div","chip"),q=button("",()=>preview(v.passage?.id),"","quote",14);
    q.append(el("span","crop",v.quote));q.title=v.quote;chip.append(q,mini("x","取消段落引用",()=>choose("clearQuote")));
    box.append(chip);
 }
 if(v.attached){
    const chip=el("div","chip");chip.append(ico("photo",14),el("span","crop","发送时附上这张插图"),mini("x","移除图片",()=>bridge("attach",v.id)));
    box.append(chip);
 }
 box.hidden=!box.children.length;
}
function draw(v) {
 const prior=view,changed=v.id!==prior?.id;
 const added=v.messages.length>(prior?.messages.length??0);
 const oldTop=log.scrollTop;
 const stick=changed || added || followBottom;
 view=v;sendLock=false;
 document.documentElement.style.setProperty("--text",v.fontSize+"px");
 if(document.activeElement!==$("darkness")||!$("darkness"))document.documentElement.style.setProperty("--tint",v.darkness/100);
 $("context").classList.toggle("manual",!v.follow);
 const active=v.follow && v.source && v.route===v.source && !v.error;
 $("mode").textContent=active?"已同步 "+v.count+" 轮":v.follow?"等待同步":v.source?"已固定":"独立";
 $("resync").title=active?"重新读取这条对话":"同步当前 Codex 对话  ⌘1";
 $("resync").setAttribute("aria-label",$("resync").title);
 $("resync").disabled=v.busy || (!active&&!v.route);
 $("range").textContent=v.scope==="one"?"仅本轮":v.scope==="all"?"全会话":"含前文";
 $("range").disabled=v.busy;
 $("context").classList.toggle("synced",!!active);
 $("visual").disabled=v.busy;
 $("visual").classList.toggle("active",v.visual!=="auto");
 $("visualText").textContent=v.visual==="illustration"?"插图":"图解";
 $("visual").firstElementChild.replaceChildren(ico(v.visual==="illustration"?"photo":"diagram",15));
 $("visual").setAttribute("aria-pressed",v.visual!=="auto");
 composeChips(v);
 $("topic").textContent=v.source?v.topic:"不附带主对话";
 $("topic").title=v.topic;$("source").title="选择对话或设置自动跟随";
 $("refrow").hidden=!v.source;
 const turn=v.passage?.number?"第 "+v.passage.number+" 轮":"";
 $("refmode").textContent=v.selected?"指定 "+turn:v.draftPinned?"草稿 "+turn:v.passage?.status==="inProgress"?"回答中":turn||"最新回答";
 $("reftext").textContent=v.passage?.title || "选择要引用的原文";
 $("ref").title="选择回答"+(v.passage?" · "+v.passage.title:"");
 $("inspect").disabled=!v.passage;
 $("pin").classList.toggle("active",v.floating);$("pin").setAttribute("aria-pressed",v.floating);
 $("pin").title=v.floating?"取消置顶，恢复系统窗口顺序":"手动置顶，显示在其他窗口上方";
 $("pin").setAttribute("aria-label",$("pin").title);
 $("new").disabled=v.busy;
 $("depth").textContent=efforts[v.effort];$("effort").disabled=v.busy;
 $("hint").textContent=v.enterSends?"↵ 发送　⇧↵ 换行":"⌘↵ 发送　↵ 换行";
 $("saved").replaceChildren(ico("shield",12),el("span","",v.storageError?"保存异常":"本机自动保存"));
 $("saved").title="侧聊记录保存在本机。发送时由 Codex 连接 ChatGPT。";
 $("send").replaceChildren(ico(v.busy?"stop":"up",v.busy?16:19));
 $("send").title=v.busy?"停止生成":"发送";$("send").setAttribute("aria-label",$("send").title);
 input.placeholder=v.busy?"可以先写下一条问题…":v.attached?"想问这张插图的哪一处？":v.visual==="diagram"?"想把什么画成图解？":v.visual==="illustration"?"描述你想生成的教学插图…":v.quote?"关于这段原文，继续问…":v.source?"关于这条回答，继续问…":"输入你的问题…";
 if(changed || (added && v.busy) || (document.activeElement!==input && !composing && input.value!==v.draft)) input.value=v.draft;
 updateAlert(v);
 $("empty").hidden=v.messages.length>0;
 if(!v.messages.length)empty(v);
 if(changed)$("messages").replaceChildren();
 else {
   const activeIDs=new Set(v.messages.map(m=>"msg-"+m.id));
   for(const n of [...$("messages").children])if(!activeIDs.has(n.id))n.remove();
 }
 for(const m of v.messages){
   let node=$("msg-"+m.id);
   if(!node){node=el("article");node.id="msg-"+m.id;$("messages").append(node)}
   renderTurn(m,node);
 }
 followBottom=stick;
 resizeInput();
 if(stick)bottom();else log.scrollTop=oldTop;
 if(changed && page && page!=="history")closeSheet(false);
 if(page==="settings" && document.activeElement!==$("darkness"))settingsSheet();
 if(added && v.busy)focus();
}
function stream(m) {
 const node=$("msg-"+m.id);if(!node)return;
 const sticky=followBottom,top=log.scrollTop;
 renderTurn(m,node);
 if(sticky)bottom();else log.scrollTop=top;
}
function sheet(name,title,back=null) {
 if(!page) focusReturn=document.activeElement;
 page=name;$("heading").textContent=title;
 $("overlay").hidden=false;$("main").inert=true;$("top").inert=true;
 $("back").hidden=!back;$("back").onclick=back;
 content.replaceChildren();content.scrollTop=0;
 $("dismiss").focus({preventScroll:true});
}
function closeSheet(returnFocus=true) {
 if(!page)return;
 page="";$("main").inert=false;$("top").inert=false;$("overlay").hidden=true;
 content.replaceChildren();
 if(returnFocus && focusReturn?.isConnected)focusReturn.focus({preventScroll:true});
}
$("dismiss").onclick=()=>closeSheet();
$("overlay").onclick=e=>{if(e.target===$("overlay"))closeSheet()};
function row(name,sub,fn,icon="",active=false,end="") {
 const b=button("",fn,"row"+(active?" selected":""),icon,16);
 const label=el("div","label");label.append(el("b","",name));
 if(sub)label.append(el("span","",sub));
 b.append(label);b.title=name+(sub?"\n"+sub:"");
 if(end)b.append(el("span","end",end));
 if(active)b.append(ico("check",15));
 return b;
}
function separator(){return el("div","sep")}
function note(text){return el("p","note",text)}
function search(hint,fn) {
 const field=el("input","search");field.placeholder=hint;field.type="search";
 field.setAttribute("aria-label",hint);field.oninput=()=>fn(field.value.trim());
 content.append(field);field.focus();return field;
}
function historySheet() {
 sheet("history","侧聊记录");
 search("搜索问题、回复和草稿",q=>bridge("history",q));
 const list=el("div");list.id="found";content.append(list);
 bridge("history");
}
function historyList(list) {
 if(page!=="history")return;
 const found=$("found");found.replaceChildren();
 if(!list.length){found.append(note("没有匹配的记录。发送问题或输入草稿后，会自动保存在这里。"));return}
 for(const item of list) {
    const date=new Date(item.updated*1000).toLocaleString("zh-CN",{month:"numeric",day:"numeric",hour:"2-digit",minute:"2-digit",hour12:false});
    const group=el("div","group");
    const b=row(item.title,item.topic+" · "+date+" · "+(item.count?item.count+" 问":"草稿"),()=>choose("history",item.id),"",item.id===view.id);
    group.append(b,mini("trash","删除这条侧聊",()=>confirmDelete(item)));
    found.append(group);
 }
}
function confirmDelete(item) {
 sheet("delete","删除这条侧聊？",historySheet);
 content.append(el("div","snippet",item.title),note("本机的这条侧聊与草稿将被删除，不能撤销。Codex 原对话不受影响。"),
  button("确认删除",()=>{bridge("remove","",item.id);historySheet()},"primary danger"),row("取消","",historySheet));
}
function sourcesSheet(list) {
 sources=list;
 sheet("sources","关联 Codex 对话");
 content.append(row("自动跟随当前对话","打开其他本机对话时自动切换侧聊",()=>choose("follow"),"follow",view.follow,"⌘1"));
 if(view.source)content.append(row("固定在此对话",view.topic,()=>choose("pin"),"pin",!view.follow));
 content.append(row("独立侧聊","不附带 Codex 原文",()=>choose("none"),"chat",!view.follow && !view.source),separator());
 const box=el("div");
 const filter=q=>{
   box.replaceChildren();
   const matching=sources.filter(t=>t.title.toLowerCase().includes(q.toLowerCase()));
   if(!matching.length)box.append(note("没有找到匹配的本机对话。"));
   for(const t of matching)box.append(row(t.title,"",()=>choose("topic",t.id),"",view.source===t.id));
 };
 const field=search("查找本机对话",filter);
 content.append(box);filter("");field.blur();$("dismiss").focus({preventScroll:true});
}
function passagesSheet(list,q="") {
 if(!view.source)return;
 if(page==="passages" && $("turnResults")){
   if(q!==turnQuery)return;
   turns=list;showTurns();return;
 }
 if(q!==turnQuery)return;
 turns=list;
 sheet("passages","查找主对话里的回答",()=>bridge("sources"));
 const field=search("搜索完整问题、回答或 #轮次",q=>{
   turnQuery=q;
   clearTimeout(searchDelay);searchDelay=setTimeout(()=>{if(page==="passages")bridge("passages",q)},100);
 });
 field.value=q;
 content.append(row("始终跟随最新回答","自动更新当前会话的引用",()=>choose("passage"),"follow",!view.selected&&!view.draftPinned),separator());
 const results=el("div");results.id="turnResults";content.append(results);
 showTurns();
}
function showTurns() {
 const box=$("turnResults");if(!box)return;
 box.replaceChildren();
 if(!turns.length)box.append(note(turnQuery?"全文里没有找到这一项。试试关键词或 #3。":"这条对话暂时没有可引用的回答。"));
 for(const t of turns) {
   const group=el("div","group"),sub=t.snippet||"暂时还没有回复";
   const b=row("第 "+t.number+" 轮 · "+t.title,sub,()=>choose("passage",t.id),"",t.id===view.selected);
   group.append(b,mini("book","查看原文并选段",()=>preview(t.id)));box.append(group);
 }
}
function preview(id) {
 if(!id)return;
 previewBack=page;openOriginal=id;previewQuery=page==="passages"?turnQuery:"";bridge("preview","",id);
}
function original(p,id) {
 if(id!==openOriginal)return;
 const q=previewQuery;
 sheet("preview","第 "+p.number+" 轮 · 原文",previewBack==="passages"?()=>passagesSheet(turns,turnQuery):null);
 const doc=el("div","original");
 doc.append(el("div","snippet",p.question||"本轮没有文字问题"));
 if(p.partial)doc.append(note("这是此刻已保存的进度文字，完整回答尚未生成。"));
 const select=button(view.selected===id?"追问整条回答":"指定这一轮并追问",()=>{choose("passage",id);focus()},"primary");
 select.disabled=view.busy;
 doc.append(select,note("也可以点段落右边的引号，单独引用这一段。"));
 const body=el("div","originalBlocks"),text=(p.answer||"").replace(/\r\n?/g,"\n");
 const lines=text.split("\n"),matches=[];
 function block(raw){
   if(!raw.trim())return;
   const wrap=el("div","originalBlock"),b=el("div","rich");
   rich(raw,b);wrap.append(b);
   const value=raw.replace(/\n/g,p.answer.includes("\r\n")?"\r\n":"\n").trim();
   const quote=mini("quote","引用这段原文",()=>{
      if(view.busy)return;
      closeSheet(false);bridge("quote",value,id,{chat:view.id});focus();
   });
   quote.disabled=view.busy||Array.from(raw).length>8000;
   if(quote.disabled)quote.title=view.busy?"等当前回复完成后再引用":"段落超过 8,000 字，请引用整轮";
   wrap.append(quote);
   if(q&&raw.toLocaleLowerCase().includes(q.toLocaleLowerCase())){matches.push(wrap);wrap.classList.add("match")}
   if(id===view.selected && value===view.quote)wrap.classList.add("highlight");
   body.append(wrap);
 }
 let last=0;
 for(const t of renderer.parse(text,{final:true})){
   if(t.level!==0||!t.map||t.map[0]<last)continue;
   if(t.map[0]>last)block(lines.slice(last,t.map[0]).join("\n"));
   block(lines.slice(t.map[0],t.map[1]).join("\n"));last=t.map[1];
 }
 block(lines.slice(last).join("\n"));
 if(!text)body.append(note("尚未收到文字回复。"));
 if(matches.length){
    let at=0;
    const nav=el("div","matchNav"),count=el("span","","1 / "+matches.length);
    const go=d=>{
       at=(at+d+matches.length)%matches.length;
       count.textContent=(at+1)+" / "+matches.length;
       matches[at].scrollIntoView({block:"center"});
    };
    nav.append(el("b","crop","“"+q+"”"),count,mini("back","上一处",()=>go(-1)),mini("next","下一处",()=>go(1)));
    doc.append(nav);
    requestAnimationFrame(()=>go(0));
 }else if(id===view.selected&&view.quote){
    requestAnimationFrame(()=>body.querySelector(".highlight")?.scrollIntoView({block:"center"}));
 }
 doc.append(body);content.append(doc);
}
function effortSheet(){
 sheet("effort","GPT-6.3 Astra");
 for(const [e,desc] of [["low","简短答疑，优先响应速度"],["medium","推理与速度兼顾"],["high","适合推导、复杂代码和长问题"]]){
  content.append(row(efforts[e],desc,()=>{setting("effort",e);closeSheet();focus()},"",view.effort===e));
 }
 content.append(note("通过已登录的 ChatGPT 使用 Codex 额度。调整思考深度不会更换模型。"));
}
function settingsSheet(){
 const oldY=page==="settings"?content.scrollTop:0;
 sheet("settings","更多设置");
 content.append(row("窗口置顶",view.floating?"会遮住其他窗口，点击恢复系统层级":"已按 macOS 正常窗口顺序显示",()=>setting("floating",view.floating?"no":"yes"),"pin",view.floating),
  row("自动靠近 Codex","拖动窗口可改为自由摆放",()=>setting("dock",view.autoDock?"no":"yes"),"dock",view.autoDock),
  row("回到 Codex 旁边","",()=>{closeSheet();bridge("dock")},"follow"),separator());
 const tint=el("div","shadeSetting"),caption=el("label","","背景深浅"),percent=el("output","",view.darkness+"%");
 const slider=el("input");
 slider.id="darkness";slider.type="range";slider.min="48";slider.max="100";slider.step="1";slider.value=view.darkness;
 caption.htmlFor=slider.id;
 const hints=el("div","shadeHints");hints.append(el("span","","更透明"),el("span","","更深"));
 slider.oninput=()=>{
    document.documentElement.style.setProperty("--tint",slider.value/100);
    percent.value=slider.value+"%";
 };
 slider.onchange=()=>setting("darkness",slider.value);
 tint.append(caption,percent,slider,hints);content.append(tint);
 const size=el("div","row");const label=el("div","label","文字大小"),control=el("div","btns");
 control.append(mini("minus","缩小",()=>setting("size",view.fontSize-1)),el("span","",String(view.fontSize)),mini("plus","放大",()=>setting("size",view.fontSize+1)));
 size.append(ico("font",16),label,control);
 content.append(size,row("回车键发送",view.enterSends?"Shift + 回车换行":"使用 ⌘ + 回车发送",()=>setting("enter",view.enterSends?"no":"yes"),"enter",view.enterSends),
  separator(),row("导出当前侧聊","保存为 Markdown 文件",()=>{closeSheet();bridge("export")},"export"),
  row("使用与隐私说明","",about,"shield"),row("退出旁问","",()=>bridge("quit"),"off",false,"⌘Q"),
  note(hotkey?"⌥⌘J 显示或隐藏　·　⌘K 历史　·　⌘N 新建":"从 Mac 菜单栏的双气泡图标重新打开旁问。"));
 content.scrollTop=oldY;
}
function about() {
 sheet("about","旁问 · Side Chat",settingsSheet);
 for(const [label,text] of [
  ["阅读时直接提问","顶部显示关联对话和问题。点击第二行可选择较早的回答，书本图标可查看原文。跟随模式根据桌面端保存的当前本地对话识别，不会跟踪你的滚动位置。"],
  ["发送给 GPT-6.3 Astra","按下发送后，Codex 使用当前的 ChatGPT 登录与额度。按所选范围发送主对话可见文字、引用段落、最近 12 次已完成的侧聊和本次问题。超长会话按相关性节选。不读取工具日志和主对话的附件。只有明确点了“追问这张图”才会附上这张插图。"],
  ["画图讲解","点输入框下的“图解”可选分步图解或生成插图。举例说“画图解释这个排序”会自动使用分步图解。插图调用图像生成，Codex 也可能在本机保存一份图片。"],
  ["只在本机保存记录","旁问将侧聊与草稿存入本机用户目录的 Library/Application Support/Pangwen 文件夹，使用普通 JSON 文件。历史记录中可以单独删除。原对话内容的处理仍遵循你的 ChatGPT 账号设置。"],
  ["窗口外观","黑色背景的深浅可在更多设置中调节。正文、公式和插图保持清晰。"],
  ["窗口层级","默认遵循系统窗口顺序。被遮住时按 ⌥⌘J 可唤回，只有手动点亮图钉后才会保持置顶。"],
  ["随时收起","点击右上角关闭按钮只会隐藏窗口。点击菜单栏双气泡图标可再次打开。隐藏窗口后会继续生成，完全退出时停止。"],
 ])content.append(el("div","sublabel",label),note(text));
 content.append(separator(),note("旁问 1.1　·　独立 macOS 伴侣应用\n使用 markdown-it 和 KaTeX 进行本地排版。"));
}
window.receive = data => {
 switch(data.kind) {
  case "keys": hotkey=data.shortcut;break;
  case "view": draw(data);break;
  case "stream": stream(data.message);break;
  case "history":historyList(data.list);break;
  case "sources":sourcesSheet(data.list);break;
  case "passages":if(view.id===data.chat)passagesSheet(data.list,data.query);break;
  case "preview":if(view.id===data.chat)original(data.content,data.id);break;
  case "picture":
    if(view.id===data.chat)for(const fig of document.querySelectorAll(".picture"))if(fig.dataset.picture===data.id)fig.showImage(data.url);
    break;
  case "focus":closeSheet(false);focus();break;
  case "shortcut":if(data.name==="history")historySheet();break;
  case "toast":sendLock=false;resizeInput();toast(data.text);break;
 }
};
window.addEventListener("resize",()=>resizeInput());
bridge("ready");
