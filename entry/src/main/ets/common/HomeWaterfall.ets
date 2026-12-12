/** 保留网页的虚拟列表和翻页哨兵，每个单元只占用两列排版后增加的高度。 */
export const HOME_WATERFALL_CSS: string = `
[data-crux-cell]{overflow:visible!important;min-height:1px!important;border:0!important}
[data-crux-cell]>:not(.crux-slot){display:none!important}
.crux-slot{height:1px;overflow:visible;pointer-events:none;direction:ltr}
.crux-card{display:block;position:relative;box-sizing:border-box;width:calc(50% - 9px);
  margin:0 6px;padding:0;border:0;border-radius:9px;overflow:hidden;pointer-events:auto;
  color:var(--crux-ink);background:var(--crux-paper);font:inherit;text-align:start;cursor:pointer;
  box-shadow:0 0 0 1px rgba(128,128,128,.14)}
.crux-card[data-right]{margin-left:calc(50% + 3px);margin-right:0}
.crux-card img{display:block;object-fit:cover;background:rgba(128,128,128,.12)}
.crux-cover{width:100%}
.crux-kind{position:absolute;top:7px;right:7px;border-radius:14px;background:rgba(0,0,0,.56);
  padding:3px 7px;color:white;font-size:12px}
.crux-summary{display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;
  overflow:hidden;overflow-wrap:anywhere;margin:8px 9px 0;font-size:15px;font-weight:500;line-height:1.35}
.crux-author{display:flex;align-items:center;gap:5px;padding:9px;font-size:12px;line-height:1.4}
.crux-author img{width:19px;height:19px;border-radius:50%}
.crux-author span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;flex:1}
.crux-author small{font:inherit;white-space:nowrap;font-variant-numeric:tabular-nums}
`;

/** 卡片随网页单元回收，跨窗口只保留排版位置，不缓存帖子内容。 */
export const HOME_WATERFALL_SCRIPT: string = `(function(){
  var positions=new Map(),anchor=null,frame=0,enabled=false;
  function part(parent,tag,cls,text){
    var node=document.createElement(tag);
    if(cls)node.className=cls;
    if(text)node.textContent=text;
    parent.appendChild(node);
    return node;
  }
  function label(node){
    if(!node)return '';
    if(!node.querySelector('img[alt]'))return node.textContent.trim();
    var text='',walker=document.createTreeWalker(node,NodeFilter.SHOW_ELEMENT|NodeFilter.SHOW_TEXT);
    while(walker.nextNode()){
      var n=walker.currentNode;
      if(n.nodeType===3)text+=n.nodeValue;
      if(n.tagName==='IMG')text+=n.alt;
    }
    return text.trim();
  }
  function read(post){
    var time=post.querySelector('a[href*="/status/"] time');
    var link=time&&time.closest('a');
    if(!link||link.origin!==location.origin||!/^\\/(?:[a-zA-Z0-9_]{1,15}|i\\/web)\\/status\\/[0-9]+$/.test(link.pathname))return;
    var photos=Array.from(post.querySelectorAll('[data-testid="tweetPhoto"] img')).filter(function(img){
      var owner=img.closest('a[href]');
      return owner&&owner.pathname.startsWith(link.pathname+'/photo/')&&
        !img.closest('[data-testid="card.wrapper"],[data-testid="quoteTweet"]');
    });
    var video=post.querySelector('video[poster],[data-testid="videoPlayer"] img,[data-testid="videoComponent"] img');
    if(video){
      var owner=video.closest('a[href]');
      var quote=video.closest('[data-testid="card.wrapper"],[data-testid="quoteTweet"],[role="link"]:not(a)');
      if((quote&&post.contains(quote)&&quote!==post)||(owner&&!owner.pathname.startsWith(link.pathname+'/video/')))video=null;
    }
    var image=photos[0]||video;
    if(!image)return;
    var src=image.poster||image.currentSrc||image.src;
    if(!src||!/^https:\\/\\/pbs\\.twimg\\.com\\/(media|amplify_video_thumb|ext_tw_video_thumb|tweet_video_thumb)\\//.test(src))return;
    // 网页多图预览常用 120 像素的占位图，双列封面只提升至小图规格。
    if(photos.length)src=src.replace(/([?&]name=)120x120(?=&|$)/,'$1small');
    var user=post.querySelector('[data-testid="User-Name"] a, [data-testid="UserName"] a');
    var avatar=post.querySelector('[data-testid="Tweet-User-Avatar"] img, [data-testid^="UserAvatar-Container-"] img');
    var like=post.querySelector('[data-testid="like"],[data-testid="unlike"]');
    // 点赞数字过渡时新旧文本同时存在，优先读按钮的实时计数。
    var count=like&&(like.getAttribute('aria-label')||'').match(/[0-9]+/);
    var likes=like&&like.textContent.trim();
    if(count)likes=Number(count[0]).toLocaleString(document.documentElement.lang||undefined,{notation:'compact'});
    var width=image.naturalWidth||image.videoWidth||image.width;
    var ratio=width?(image.naturalHeight||image.videoHeight||image.height)/width:0;
    if(!ratio){
      var box=image.closest('[data-testid="tweetPhoto"],[data-testid="videoComponent"]');
      var spacer=box&&box.parentElement.querySelector('[style*="padding-bottom"]');
      if(spacer&&spacer.style.paddingBottom.endsWith('%'))ratio=parseFloat(spacer.style.paddingBottom)/100;
    }
    return {link:link,id:link.pathname.split('/').pop(),src:src,ratio:ratio,
      kind:photos.length>1?'▣ '+photos.length:video?'▶':'',
      text:label(post.querySelector('[data-testid="tweetText"]')),
      name:label(user)||link.pathname.split('/')[1],avatar:avatar&&avatar.src,
      likes:likes,liked:like&&like.dataset.testid==='unlike'};
  }
  function draw(slot,item,ratio){
    var card=part(slot,'button','crux-card');
    card.type='button';
    var cover=part(card,'img','crux-cover');
    cover.alt='';cover.src=item.src;
    cover.style.aspectRatio='1 / '+ratio;
    if(item.kind)part(card,'span','crux-kind',item.kind);
    if(item.text)part(card,'span','crux-summary',item.text).dir='auto';
    var row=part(card,'span','crux-author');
    if(item.avatar){var face=part(row,'img');face.alt='';face.src=item.avatar;}
    part(row,'span','',item.name).dir='auto';
    if(item.likes!==null)part(row,'small','',(item.liked?'♥ ':'♡ ')+item.likes);
    card.onclick=function(event){
      event.stopPropagation();
      // 返回过程中目标卡可能暂时被网页回收，保留同一窗口的相邻卡片位置。
      var nearby=new Map();
      document.querySelectorAll('.crux-card').forEach(function(node){
        nearby.set(node.parentElement.postLink.pathname,node.getBoundingClientRect().top);
      });
      anchor={source:source(),path:slot.postLink.pathname,top:card.getBoundingClientRect().top,y:window.scrollY,nearby:nearby,away:false};
      slot.postLink.click();
    };
  }
  function clear(cell){
    cell.removeAttribute('data-crux-cell');
    var slot=cell.querySelector(':scope > .crux-slot');
    if(slot)slot.remove();
  }
  function source(){
    var tabs=document.querySelectorAll('[data-testid="ScrollSnap-List"] [role="tab"]');
    var tab=Array.from(tabs).findIndex(function(t){return t.getAttribute('aria-selected')==='true';});
    // 首次识别本人也会重置未读数，不能把角标代次当作账号。
    return (window.__otReadAccount?window.__otReadAccount():'')+':'+tab+':';
  }
  // 返回时网页会分批重算虚拟列表高度，待位置稳定后才释放原帖锚点。
  function interrupted(){
    if(enabled&&anchor&&anchor.away)anchor=null;
  }
  function restore(prefix){
    if(!anchor||!anchor.away)return;
    if(performance.now()>anchor.until){anchor=null;return;}
    if(anchor.source!==prefix)return;
    // 定位时重新取当前节点，上一帧的单元可能已全部回收。
    var cards=Array.from(document.querySelectorAll('.crux-card'));
    var target=cards.find(function(card){return card.parentElement.postLink.pathname===anchor.path;});
    var offset=anchor.y-window.scrollY;
    if(target){
      offset=target.getBoundingClientRect().top-anchor.top;
    }else{
      var nearest=Infinity;
      cards.forEach(function(card){
        var top=anchor.nearby.get(card.parentElement.postLink.pathname);
        if(top===undefined||Math.abs(top-anchor.top)>=nearest)return;
        nearest=Math.abs(top-anchor.top);
        offset=card.getBoundingClientRect().top-top;
      });
    }
    if(Math.abs(offset)>1){
      if(target)anchor.y=window.scrollY+offset;
      anchor.settled=0;
      window.scrollBy(0,offset);
    }else if(target){
      if(!anchor.settled)anchor.settled=performance.now();
      if(performance.now()-anchor.settled>900)anchor=null;
    }
  }
  function layout(){
    frame=0;
    if(!enabled||window.__otChromePaused||!/^\\/home\\/?$/.test(location.pathname))return;
    var cells=document.querySelectorAll('main [data-testid="cellInnerDiv"]');
    if(!cells.length)return;
    var prefix=source();
    var seen=new Set(),entries=[],first=true;
    var suggestions=document.querySelector('main [data-testid="cellInnerDiv"] [data-testid="UserCell"]');
    var paper=getComputedStyle(document.body).backgroundColor;
    if(paper==='rgba(0, 0, 0, 0)')paper=getComputedStyle(document.documentElement).backgroundColor;
    var ink=document.querySelector('main article [data-testid="tweetText"],main article [data-testid="User-Name"] a span');
    var color=getComputedStyle(ink||document.body).color;
    cells.forEach(function(cell){
      var post=cell.querySelector('article[data-testid="tweet"]');
      // 关注页的推荐账号独立占用多个单元，保留翻页指示器及错误重试入口。
      var suggestion=!post&&suggestions&&cell.querySelector('[data-testid="UserCell"],[role="heading"],a[href^="/i/connect_people"]');
      if(!suggestion&&(!post||post.closest('[data-testid="cellInnerDiv"]')!==cell)){
        if(cell.hasAttribute('data-crux-cell'))clear(cell);
        first=true;return;
      }
      var item=suggestion||post.closest('[data-testid="placementTracking"]')?null:read(post);
      var slot=cell.querySelector(':scope > .crux-slot');
      if(!slot){slot=part(cell,'div','crux-slot');cell.setAttribute('data-crux-cell','');}
      if(!item||seen.has(item.id)){
        if(slot.firstChild){slot.replaceChildren();slot.signature='';slot.postLink=null;}
        // 回到首页时附件晚于时间戳挂载。先沿用上次占位，避免已读卡片在一帧内缩成一像素。
        var time=!item&&post&&post.querySelector('a[href*="/status/"] time');
        var previous=time&&positions.get(prefix+time.closest('a').pathname.split('/').pop());
        var reserved=previous&&anchor&&anchor.away?previous.rise:'1px';
        if(slot.style.height!==reserved)slot.style.height=reserved;
        return;
      }
      seen.add(item.id);
      var key=prefix+item.id;
      var old=positions.get(key);
      var ratio=old?old.ratio:Math.min(1.5,Math.max(.72,item.ratio||(item.kind==='▶' ? .72 : 1.18)));
      var signature=JSON.stringify([key,item.src,item.kind,item.text,item.name,item.avatar,item.likes,item.liked]);
      slot.postLink=item.link;
      if(slot.signature!==signature){
        slot.replaceChildren();
        draw(slot,item,ratio);
        slot.signature=signature;
      }
      if(slot.style.getPropertyValue('--crux-paper')!==paper)slot.style.setProperty('--crux-paper',paper);
      if(slot.style.getPropertyValue('--crux-ink')!==color)slot.style.setProperty('--crux-ink',color);
      entries.push({slot:slot,card:slot.firstChild,key:key,ratio:ratio,first:first,old:old});
      first=false;
    });
    // 先统一测量，再写入高度，避免每张卡片触发一次强制排版。
    entries.forEach(function(e){e.height=e.card.offsetHeight+6;});
    // 左列比右列高时，下一张卡片从右列底部开始；两列重叠的高度不重复计入滚动距离。
    var delta=0;
    entries.forEach(function(e){
      if(e.first)delta=e.old?e.old.delta:0;
      // 已读卡片优先保留所在列，窗口重建时异步挂载的媒体不应让左右列对调。
      var right=e.old&&Math.abs(delta)<e.height?e.old.right:delta>0;
      var overlap=Math.max(0,right?delta:-delta);
      var rise=Math.max(1,e.height-overlap)+'px',top=(6-overlap)+'px';
      if(e.card.hasAttribute('data-right')!==right)e.card.toggleAttribute('data-right',right);
      if(e.card.style.top!==top)e.card.style.top=top;
      if(e.slot.style.height!==rise)e.slot.style.height=rise;
      positions.set(e.key,{delta:delta,ratio:e.ratio,right:right,rise:rise});
      delta+=right?-e.height:e.height;
      if(positions.size>512)positions.delete(positions.keys().next().value);
    });
    restoreAfterLayout();
  }
  function restoreAfterLayout(){
    if(enabled&&anchor&&anchor.away&&!anchor.timer){
      // 网页先替换节点、再调整 translateY，等待这一轮测量结束再定位。
      var saved=anchor;
      anchor.timer=setTimeout(function(){
        saved.timer=0;
        if(enabled&&anchor===saved&&!window.__otChromePaused){
          restore(source());
        }
      },240);
    }
  }
  function schedule(){
    if(enabled&&!frame&&!window.__otChromePaused)frame=requestAnimationFrame(layout);
  }
  function update(active,reset){
    if(reset){positions.clear();anchor=null;}
    if(active){
      if(!enabled){
        if(anchor&&anchor.away)anchor.until=performance.now()+12000;
        window.addEventListener('scroll',restoreAfterLayout);
        window.addEventListener('pointerdown',interrupted,true);
        window.addEventListener('wheel',interrupted,true);
        window.addEventListener('keydown',interrupted,true);
      }
      enabled=true;schedule();return;
    }
    if(!enabled)return;
    enabled=false;
    window.removeEventListener('scroll',restoreAfterLayout);
    window.removeEventListener('pointerdown',interrupted,true);
    window.removeEventListener('wheel',interrupted,true);
    window.removeEventListener('keydown',interrupted,true);
    if(frame)cancelAnimationFrame(frame);
    frame=0;
    if(anchor){clearTimeout(anchor.timer);anchor.timer=0;anchor.away=true;}
    document.querySelectorAll('[data-crux-cell]').forEach(clear);
  }
  return {update:update,schedule:schedule};
})()`;
