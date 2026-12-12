extends RefCounted
signal closed
signal changed(status: String)
var callback: JavaScriptObject

func present(bytes: PackedByteArray, words: Dictionary, summary: String="") -> void:
	callback=JavaScriptBridge.create_callback(_result)
	JavaScriptBridge.get_interface("window").lanternShareResult=callback
	var options: Dictionary={"data":Marshalls.raw_to_base64(bytes),"title":words.title,"share":words.share_send,"save":words.share_save,"close":words.dismiss,"ready":words.share_ready,"sent":words.share_sent,"download":words.share_download_requested,"cancel":words.share_cancelled,"failed":words.share_failed,"unavailable":words.share_save_fallback}
	options.summary=summary
	JavaScriptBridge.eval(SCRIPT.replace("__OPTIONS__",JSON.stringify(options)))
func _result(arguments: Array) -> void:
	var status: String=str(arguments[0]) if not arguments.is_empty() else "failed"
	if status=="closed":closed.emit()
	else:changed.emit(status)
const SCRIPT: String="""
(()=>{
 const o=__OPTIONS__;
 const old=document.getElementById('lantern-share');if(old)old.remove();
 const raw=atob(o.data),bytes=Uint8Array.from(raw,c=>c.charCodeAt(0));
 const file=new File([bytes],'lantern-bay.png',{type:'image/png'}),url=URL.createObjectURL(file);
 const cover=document.createElement('div');cover.id='lantern-share';cover.setAttribute('role','dialog');cover.setAttribute('aria-modal','true');cover.setAttribute('aria-label',o.title);
 cover.style='position:fixed;inset:0;z-index:1000;background:#153d47c9;display:flex;align-items:center;justify-content:center;padding:16px;box-sizing:border-box';
 const panel=document.createElement('div');panel.style='background:#fff0d4;border:2px solid #d6b77a;border-radius:26px;padding:18px;width:min(420px,94vw);max-height:94dvh;box-sizing:border-box;display:flex;flex-direction:column;gap:12px;align-items:stretch;box-shadow:0 8px 24px #102c3b44;font-family:system-ui;color:#1d5260';
 const heading=document.createElement('strong');heading.textContent=o.title;heading.style='font-size:22px;text-align:center';panel.appendChild(heading);
 const img=document.createElement('img');img.src=url;img.alt=o.title;img.style='width:100%;max-height:57dvh;min-height:0;flex:1 1 auto;object-fit:contain;border-radius:14px';panel.appendChild(img);
 const summary=document.createElement('p');summary.textContent=o.summary;summary.style='margin:0;text-align:center;flex-shrink:0;font-size:18px;line-height:1.4;font-weight:600';panel.appendChild(summary);
 const status=document.createElement('p');status.setAttribute('role','status');status.style='margin:0;text-align:center;min-height:2.4em;font-size:15px';status.textContent=o.ready;panel.appendChild(status);
 const notify=(s)=>{if(window.lanternShareResult)window.lanternShareResult(s)};
 const button=(name,action,primary=false)=>{const b=document.createElement('button');b.type='button';b.textContent=name;b.style='min-height:48px;flex-shrink:0;border:1px solid #cfad72;border-radius:24px;background:'+(primary?'#f6805b':'#fff7df')+';color:'+(primary?'#fff9ed':'#1d5260')+';font:600 18px system-ui;cursor:pointer';b.onclick=action;panel.appendChild(b);return b};
 if(navigator.canShare&&navigator.canShare({files:[file]})){
  const send=button(o.share,async()=>{send.disabled=true;try{await navigator.share({files:[file],title:o.title});status.textContent=o.sent;notify('shared')}catch(e){if(e.name==='AbortError'){status.textContent=o.cancel;notify('cancelled')}else{status.textContent=o.failed;notify('failed')}}finally{send.disabled=false}},true);
 }else status.textContent=o.unavailable;
 button(o.save,()=>{const a=document.createElement('a');a.href=url;a.download='lantern-bay.png';document.body.appendChild(a);a.click();a.remove();status.textContent=o.download;notify('download_requested')});
 const close=()=>{cover.remove();URL.revokeObjectURL(url);document.removeEventListener('keydown',escape);notify('closed')};
 const escape=(e)=>{if(e.key==='Escape')close()};document.addEventListener('keydown',escape);
 button(o.close,close);cover.appendChild(panel);document.body.appendChild(cover);panel.querySelector('button').focus();
})();
"""
