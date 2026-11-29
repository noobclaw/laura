import ar from './ar.js';
import ja from './ja.js';
import ko from './ko.js';
import europe from './europe.js';
import ux from './ux.js';
const base={ar,ja,ko,...europe};
export const translations=Object.fromEntries(Object.entries(base).map(([id,rows])=>[id,{...rows,...(ux[id]??{})}]));
const musicNames={ar:'موسيقى الخلفية',ja:'BGM',ko:'배경 음악',de:'Hintergrundmusik',fr:'Musique de fond',es:'Música de fondo',it:'Musica di sottofondo','pt-BR':'Música de fundo'};
for(const [locale,name] of Object.entries(musicNames))translations[locale].music=name;
export const languageOptions=[['zh-CN','简体中文'],['zh-TW','繁體中文'],['en','English'],['ja','日本語'],['ko','한국어'],['de','Deutsch'],['fr','Français'],['es','Español'],['it','Italiano'],['pt-BR','Português (Brasil)'],['ar','العربية']];
export function supportedLocale(tags=[]){
 for(const tag of tags){
  const code=String(tag).toLowerCase();
  if(/^zh-(tw|hk|mo|hant)/.test(code))return 'zh-TW';
  if(code.startsWith('zh'))return 'zh-CN';
  if(/^pt(?:-|$)/.test(code))return 'pt-BR';
  const base=code.split('-')[0];
  if(languageOptions.some(([id])=>id===base))return base;
 }
 return 'en';
}
export const directionFor=locale=>locale==='ar'?'rtl':'ltr';
