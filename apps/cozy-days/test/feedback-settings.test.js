import test from 'node:test';
import assert from 'node:assert/strict';
// Import the actual runtime helper with browser capabilities stubbed; no DOM
// animation is involved. Each test file runs in its own Node worker.
const settings=new Map(),calls=[];
globalThis.localStorage={getItem:key=>settings.get(key)??null};
globalThis.document={hidden:false,addEventListener(){}};
let systemReduced=false;
globalThis.matchMedia=()=>({matches:systemReduced});
Object.defineProperty(globalThis,'navigator',{configurable:true,value:{vibrate:p=>{calls.push(p);return true;}}});
const {haptic,flashAllowed,motionAllowed}=await import('../examples/feedback.js');
test('haptics are opt-in and respect disabled motion, hidden pages and unsupported devices',()=>{
 assert.equal(haptic(18),false);assert.equal(calls.length,0);
 settings.set('sorting-haptics','on');assert.equal(haptic(18),true);assert.deepEqual(calls,[18]);
 settings.set('sorting-haptics','off');assert.equal(haptic(18),false);
 settings.set('sorting-haptics','on');settings.set('sorting-motion','off');assert.equal(haptic(18),false);
 settings.set('sorting-motion','on');systemReduced=true;assert.equal(haptic(18),false);systemReduced=false;
 document.hidden=true;assert.equal(haptic(18),false);document.hidden=false;
 navigator.vibrate=undefined;assert.equal(haptic(18),false);assert.equal(calls.length,1);
});
test('reduced-light and reduced-motion preferences gate their own runtime channels',()=>{
 settings.clear();assert.equal(flashAllowed(),true);assert.equal(motionAllowed(),true);
 settings.set('sorting-flash','off');assert.equal(flashAllowed(),false);assert.equal(motionAllowed(),true);
 settings.set('sorting-motion','off');assert.equal(motionAllowed(),false);
});
// C-14 (Claude QA round 3): cleanup must not touch the vibration API unless a vibration was started.
test('cleanup cancels vibration only after a vibration was started', async () => {
 const {cleanupFeedback}=await import('../examples/feedback.js');
 navigator.vibrate=p=>{calls.push(p);return true;};
 cleanupFeedback(); // settle any vibration left by the previous test
 settings.clear();calls.length=0;
 cleanupFeedback();assert.deepEqual(calls,[]);
 settings.set('sorting-haptics','on');haptic(18);cleanupFeedback();assert.deepEqual(calls,[18,0]);
 cleanupFeedback();assert.deepEqual(calls,[18,0]);
});
