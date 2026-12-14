// Loaded before the platform adapter and Three.js. Leave native implementations intact.
(function(root){
  'use strict';
  const SG=root.SG=root.SG||{};
  function install(obj,name,value){
    if(obj && typeof obj[name]==='undefined')
      Object.defineProperty(obj,name,{value,writable:true,configurable:true});
  }
  if(typeof globalThis==='undefined')install(root,'globalThis',root);
  // Non-secure LAN origins lack SubtleCrypto. SHA-256 on padded big-endian words.
  SG.portableSha256=function(bytes){
    const data=new DataView(new ArrayBuffer((bytes.length+72)&~63));
    new Uint8Array(data.buffer).set(bytes);data.setUint8(bytes.length,128);
    data.setUint32(data.byteLength-4,bytes.length*8);
    const state=new Uint32Array(8),k=new Uint32Array(64),w=new Uint32Array(64);
    for(let p=2,i=0;i<64;p++){
      let prime=true;
      for(let j=2;j*j<=p;j++)if(p%j===0){prime=false;break;}
      if(prime){
        if(i<8)state[i]=Math.sqrt(p)*4294967296;
        k[i++]=Math.cbrt(p)*4294967296;
      }
    }
    const r=(x,n)=>x>>>n|x<<(32-n);
    for(let off=0;off<data.byteLength;off+=64){
      let [a,b,c,d,e,f,g,h]=state;
      for(let i=0;i<64;i++){
        if(i<16)w[i]=data.getUint32(off+i*4);
        else{
          const u=w[i-15],v=w[i-2];
          w[i]=w[i-16]+(r(u,7)^r(u,18)^u>>>3)+w[i-7]+(r(v,17)^r(v,19)^v>>>10);
        }
        const t=h+(r(e,6)^r(e,11)^r(e,25))+((e&f)^(~e&g))+k[i]+w[i];
        const q=(r(a,2)^r(a,13)^r(a,22))+((a&b)^(a&c)^(b&c));
        h=g;g=f;f=e;e=d+t|0;d=c;c=b;b=a;a=t+q|0;
      }
      [a,b,c,d,e,f,g,h].forEach((v,i)=>state[i]+=v);
    }
    return Array.from(state,x=>x.toString(16).padStart(8,'0')).join('');
  };

  function requireValue(value){
    if(value==null)throw new TypeError('Missing receiver');
    return value;
  }
  function property(obj,key,value){
    Object.defineProperty(obj,key,{value,writable:true,configurable:true,enumerable:true});
  }
  install(Object,'hasOwn',function(obj,key){
    return Object.prototype.hasOwnProperty.call(requireValue(obj),key);
  });
  install(Object,'fromEntries',function(entries){
    const obj={};
    for(const pair of entries){
      if(Object(pair)!==pair)throw new TypeError('Invalid entry');
      property(obj,pair[0],pair[1]);
    }
    return obj;
  });
  const integer=n=>Math.trunc(+n)||0;
  const lengthOf=obj=>Math.max(0,Math.min(Number.MAX_SAFE_INTEGER,integer(obj.length)));
  function at(index){
    const obj=Object(requireValue(this)),len=lengthOf(obj),i=integer(index);
    return i>=len||i< -len?undefined:obj[i<0?len+i:i];
  }
  install(Array.prototype,'at',at);
  install(String.prototype,'at',function(index){return at.call(String(requireValue(this)),index);});
  const typed=Object.getPrototypeOf(Uint8Array.prototype);
  install(typed,'at',function(index){
    const len=Object.getOwnPropertyDescriptor(typed,'length').get.call(this),i=integer(index);
    return i>=len||i< -len?undefined:this[i<0?len+i:i];
  });
  function flatten(receiver,depth,map,self){
    const obj=Object(requireValue(receiver)),len=lengthOf(obj);
    if(map!==undefined&&typeof map!=='function')throw new TypeError('Invalid mapper');
    let C=Array.isArray(obj)?obj.constructor:undefined;
    if(Object(C)===C)C=C[Symbol.species];
    const out=C==null?[]:new C(0);
    let next=0;
    function visit(src,size,d,mapper){
      for(let i=0;i<size;i++){
        if(!(i in src))continue;
        const item=mapper?mapper.call(self,src[i],i,src):src[i];
        if(d>0&&Array.isArray(item))visit(item,item.length,d-1);
        else property(out,next++,item);
      }
    }
    visit(obj,len,depth,map);
    return out;
  }
  install(Array.prototype,'flat',function(depth){return flatten(this,depth===undefined?1:integer(depth));});
  install(Array.prototype,'flatMap',function(map,self){return flatten(this,1,map===undefined?null:map,self);});
  install(String.prototype,'replaceAll',function(search,replacement){
    requireValue(this);
    if(search!=null){
      const match=search[Symbol.match];
      if((match===undefined?search instanceof RegExp:match)&&!String(requireValue(search.flags)).includes('g'))
        throw new TypeError('replaceAll requires a global RegExp');
      const replace=search[Symbol.replace];
      if(replace!=null)return replace.call(search,this,replacement);
    }
    // A literal global pattern preserves replacement tokens, callbacks and empty matches.
    const str=String(this),pattern=String(search).replace(/[.*+?^${}()|[\]\\]/g,'\\$&');
    return str.replace(new RegExp(pattern,'g'),replacement);
  });
  install(Promise,'allSettled',function(items){
    const C=this;
    return new C((resolve,reject)=>{
      const pending=[],wrap=C.resolve;
      for(const item of items)pending.push(wrap.call(C,item).then(
        value=>({status:'fulfilled',value}),reason=>({status:'rejected',reason})));
      C.all(pending).then(resolve,reject);
    });
  });
  if(!root.AggregateError){
    class AggregateError extends Error{
      constructor(errors,message){
        super(message);
        install(this,'errors',Array.from(errors));
      }
    }
    Object.defineProperty(AggregateError.prototype,'name',{value:'AggregateError',writable:true,configurable:true});
    install(root,'AggregateError',AggregateError);
  }
  install(Promise,'any',function(items){
    const C=this;
    return new C((resolve,reject)=>{
      const errors=[],wrap=C.resolve;
      let pending=1,i=0;
      function done(){
        if(!--pending)reject(new root.AggregateError(errors,'All promises were rejected'));
      }
      for(const item of items){
        const index=i++;
        pending++;
        wrap.call(C,item).then(resolve,reason=>{errors[index]=reason;done();});
      }
      done();
    });
  });

  function replaceChildren(){
    const doc=this.ownerDocument,fragment=doc.createDocumentFragment();
    for(const child of arguments){
      if(child instanceof root.Node&&(child===this||child.contains(this)))
        throw new DOMException('Invalid child','HierarchyRequestError');
    }
    fragment.append.apply(fragment,arguments);
    this.textContent='';
    this.appendChild(fragment);
  }
  if(root.Element){
    const proto=root.Element.prototype;
    install(proto,'replaceChildren',replaceChildren);
    install(root.DocumentFragment.prototype,'replaceChildren',replaceChildren);
    install(proto,'matches',proto.webkitMatchesSelector||function(selector){
      return Array.prototype.indexOf.call(this.ownerDocument.querySelectorAll(selector),this)>=0;
    });
    install(proto,'closest',function(selector){
      for(let e=this;e;e=e.parentElement)if(e.matches(selector))return e;
      return null;
    });
    const dialog=document.createElement('dialog');
    if(!root.HTMLDialogElement||!dialog.showModal||!dialog.close){
      const target=root.HTMLDialogElement?root.HTMLDialogElement.prototype:root.HTMLElement.prototype;
      install(target,'showModal',function(){
        if(this.tagName!=='DIALOG')return;
        this.open=true;
        this.setAttribute('open','');
        this.classList.add('compat-dialog');
      });
      install(target,'close',function(value){
        if(this.tagName!=='DIALOG'||!this.open)return;
        if(value!==undefined)this.returnValue=String(value);
        this.open=false;
        this.removeAttribute('open');
        const ev=new Event('close'),callback=this.onclose;
        // An unknown element may expose onclose as a plain data property.
        const manual=Object.hasOwn(this,'onclose')&&typeof callback==='function';
        this.dispatchEvent(ev);
        if(manual)callback.call(this,ev);
      });
    }
  }
  if(root.AbortSignal){
    const reasons=new WeakMap();
    install(AbortSignal,'timeout',function(ms){
      ms=Math.trunc(+ms);
      if(!Number.isFinite(ms)||ms<0||ms>Number.MAX_SAFE_INTEGER)throw new TypeError('Invalid timeout');
      const controller=new AbortController();
      function schedule(left){
        const delay=Math.min(left,2147483647);
        setTimeout(()=>{
          if(left>delay)return schedule(left-delay);
          const err=new DOMException('Timed out','TimeoutError');
          reasons.set(controller.signal,err);
          controller.abort(err);
        },delay);
      }
      schedule(ms);
      return controller.signal;
    });
    install(AbortSignal.prototype,'throwIfAborted',function(){
      if(this.aborted)throw this.reason!==undefined?this.reason:
        reasons.get(this)||new DOMException('Aborted','AbortError');
    });
  }
  install(root,'structuredClone',function(value,options){
    const seen=new Map();
    function invalid(){throw new DOMException('Unsupported clone','DataCloneError');}
    if(options&&options.transfer&&options.transfer.length)invalid();
    function copy(x){
      if(typeof x==='symbol'||typeof x==='function')invalid();
      if(x===null||typeof x!=='object')return x;
      if(seen.has(x))return seen.get(x);
      let y;
      if(x instanceof Date)y=new Date(+x);
      else if(x instanceof RegExp)y=new RegExp(x.source,x.flags);
      else if(x instanceof ArrayBuffer)y=x.slice(0);
      else if(ArrayBuffer.isView(x))y=new x.constructor(copy(x.buffer),x.byteOffset,x instanceof DataView?x.byteLength:x.length);
      else if(x instanceof Map||x instanceof Set){
        y=x instanceof Map?new Map():new Set();
        seen.set(x,y);
        x.forEach((v,k)=>x instanceof Map?y.set(copy(k),copy(v)):y.add(copy(v)));
      }else{
        if(!Array.isArray(x)&&Object.prototype.toString.call(x)!=='[object Object]')invalid();
        y=Array.isArray(x)?new Array(x.length):{};
        seen.set(x,y);
        for(const key of Object.keys(x))property(y,key,copy(x[key]));
      }
      seen.set(x,y);
      return y;
    }
    return copy(value);
  });
  install(root,'crypto',{});
  install(root.crypto,'randomUUID',function(){
    const bytes=new Uint8Array(16);
    if(root.crypto.getRandomValues)root.crypto.getRandomValues(bytes);
    else for(let i=0;i<16;i++)bytes[i]=Math.random()*256;
    bytes[6]=(bytes[6]&15)|64;
    bytes[8]=(bytes[8]&63)|128;
    return Array.from(bytes,(n,i)=>([4,6,8,10].includes(i)?'-':'')+n.toString(16).padStart(2,'0')).join('');
  });
  // The lobby sign uses the uniform numeric radius overload.
  if(root.CanvasRenderingContext2D)install(CanvasRenderingContext2D.prototype,'roundRect',function(x,y,w,h,r){
    r=Math.min(+r||0,Math.abs(w)/2,Math.abs(h)/2);
    this.moveTo(x+Math.sign(w)*r,y);
    this.arcTo(x+w,y,x+w,y+h,r);
    this.arcTo(x+w,y+h,x,y+h,r);
    this.arcTo(x,y+h,x,y,r);
    this.arcTo(x,y,x+w,y,r);
    this.closePath();
    this.moveTo(x,y);
  });
  if(root.Blob)install(Blob.prototype,'stream',function(){return new Response(this).body;});
})(window);
