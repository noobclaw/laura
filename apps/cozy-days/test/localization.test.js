import test from 'node:test';
import assert from 'node:assert/strict';
import {rows,translator,meritNames,meritTitle} from '../examples/strings.js';
import {translations,languageOptions,supportedLocale,directionFor} from '../examples/locales/index.js';
const placeholders=s=>[...s.matchAll(/\{(\w+)\}/g)].map(x=>x[1]).sort();
test('all 11 interface locales contain every key with matching placeholders',()=>{
 assert.equal(languageOptions.length,11);
 for(const [locale,strings] of Object.entries(translations)){
  assert.deepEqual(Object.keys(strings).sort(),Object.keys(rows).sort(),locale);
  for(const [key,source] of Object.entries(rows)){
   assert.ok(strings[key]?.trim(),`${locale}/${key}`);
   assert.deepEqual(placeholders(strings[key]),placeholders(source[2]),`${locale}/${key}`);
  }
 }
});
test('system language matching and Arabic bidirectional values',()=>{
 for(const [tag,want]of [['ar-SA','ar'],['pt-PT','pt-BR'],['zh-Hant-HK','zh-TW'],['ko-KR','ko'],['de-AT','de'],['ja-JP','ja'],['xx','en']])assert.equal(supportedLocale([tag]),want);
 assert.equal(directionFor('ar'),'rtl');assert.equal(directionFor('en'),'ltr');
 assert.ok(translator('ar')('energy',{n:3,max:5}).includes(`\u2068${new Intl.NumberFormat('ar',{useGrouping:false}).format(3)}\u2069`));
 assert.equal(translator('de')('cancel'),'Abbrechen');
});

test('achievement names are localized in every added locale',()=>{
 for(const locale of Object.keys(translations))for(const key of Object.keys(meritNames)){
  const text=meritTitle(key,locale);assert.ok(text&&text!==key,`${locale}/${key}`);
  assert.ok(!text.includes('{n}'));assert.notEqual(text,meritNames[key][1]);
 }
});

test('every category resolves in all added languages without changing group identity',async()=>{
 const {default:labels}=await import('../data/request-labels.json',{with:{type:'json'}});
 const {requestLabel}=await import('../src/requests.js');
 const {localizedCategory}=await import('../src/locales/categories.js');
 for(const group of Object.keys(labels)){
  const english=requestLabel(group,'en');
  for(const locale of Object.keys(translations)){
   const expected=localizedCategory(english,locale);
   assert.ok(expected,`${locale}/${english}`);
   assert.equal(requestLabel(group,locale),expected,`${group}/${locale}`);
  }
 }
 assert.notEqual(requestLabel('nonexistent','ar'),'Items');
});
