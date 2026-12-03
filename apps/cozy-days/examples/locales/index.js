import ar from './ar.js';
import ja from './ja.js';
import ko from './ko.js';
import europe from './europe.js';
import ux from './ux.js';
import ads from './ads.js';
const base={ar,ja,ko,...europe};
export const translations=Object.fromEntries(Object.entries(base).map(([id,rows])=>[id,{...rows,...(ux[id]??{}),...(ads[id]??{})}]));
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

const requestHelpNames={ja:'追加リクエストのブースターで3つ目の箱を開けます。ブースターはショップで入手できます。',ko:'요청 추가 부스터로 세 번째 요청 상자를 여세요. 부스터는 상점에서 구할 수 있어요.',de:'Öffne die dritte Auftragsbox mit einem Zusatzauftrag-Booster. Weitere Booster gibt es im Shop.',fr:'Ouvrez la troisième caisse avec un bonus de commande. Trouvez des bonus dans la boutique.',es:'Abre la tercera caja con un potenciador de pedido. Consigue más en la tienda.',it:'Apri la terza cassa con un potenziamento ordine. Trovi altri potenziamenti nel negozio.','pt-BR':'Abra a terceira caixa com um reforço de pedido. Encontre mais reforços na loja.',ar:'افتح صندوق الطلب الثالث باستخدام معزّز إضافة طلب. يمكنك الحصول على المزيد من المعزّزات من المتجر.'};
for(const [locale,text] of Object.entries(requestHelpNames))translations[locale].requestHelp=text;

const offerNames = {
 ar:['عرض لمرة واحدة','يتضمن {n} أدوات'],ja:['1回限定','道具 {n} 個入り'],ko:['1회 한정','도구 {n}개 포함'],de:['Einmaliges Angebot','{n} Hilfsmittel enthalten'],fr:['Offre unique','{n} outils inclus'],es:['Oferta única','Incluye {n} herramientas'],it:['Offerta unica','{n} strumenti inclusi'],'pt-BR':['Oferta única','{n} ferramentas incluídas']
};
for (const [locale, names] of Object.entries(offerNames)) Object.assign(translations[locale], {onceOffer:names[0],toolBundleCount:names[1]});
