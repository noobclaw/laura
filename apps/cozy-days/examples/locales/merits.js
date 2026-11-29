const languages=['ja','ko','de','fr','es','it','pt-BR','ar'];
const templates={
 shipping:['依頼を{n}個完成','요청 {n}개 완성','{n} Aufträge erfüllen','Remplir {n} demandes','Completa {n} pedidos','Completa {n} richieste','Complete {n} pedidos','الطلبات المكتملة: {n}'],
 sorting:['物を{n}個届ける','물건 {n}개 배달','{n} Dinge abliefern','Livrer {n} objets','Entrega {n} objetos','Consegna {n} oggetti','Entregue {n} objetos','الأغراض المسلّمة: {n}'],
 stage:['レベル{n}クリア','레벨 {n} 완료','Level {n} schaffen','Terminer le niveau {n}','Completa el nivel {n}','Completa il livello {n}','Conclua a fase {n}','إكمال المستوى {n}'],
 perfect:['{n}レベルでスター3個','{n}개 레벨에서 별 3개','3 Sterne in {n} Leveln','3 étoiles sur {n} niveaux','3 estrellas en {n} niveles','3 stelle in {n} livelli','3 estrelas em {n} fases','مستويات بثلاث نجوم: {n}'],
 unaided:['道具なしで{n}レベルクリア','도구 없이 {n}개 레벨 완료','{n} Level ohne Hilfen','{n} niveaux sans outils','{n} niveles sin herramientas','{n} livelli senza strumenti','{n} fases sem ferramentas','مستويات دون أدوات: {n}'],
 days:['{n}日プレイ','{n}일 플레이','An {n} Tagen spielen','Jouer pendant {n} jours','Juega durante {n} días','Gioca per {n} giorni','Jogue em {n} dias','أيام اللعب: {n}'],
 'first-finish':['初クリア','첫 클리어','Erster Abschluss','Première réussite','Primera victoria','Prima vittoria','Primeira vitória','أول فوز'],
 'first-perfect':['初のスター3個','첫 별 3개 클리어','Erstmals 3 Sterne','Premières 3 étoiles','Primeras 3 estrellas','Prime 3 stelle','Primeiras 3 estrelas','أول فوز بثلاث نجوم'],
 'improved-rating':['スター1〜2個から3個へ','별 1~2개에서 3개로 향상','Von 1–2 auf 3 Sterne verbessern','Passer de 1–2 à 3 étoiles','Mejora de 1–2 a 3 estrellas','Migliora da 1–2 a 3 stelle','Melhore de 1–2 para 3 estrelas','تحسين النتيجة إلى ثلاث نجوم'],
 'first-unaided':['初の道具なしクリア','첫 도구 없이 클리어','Erstmals ohne Hilfen','Première réussite sans outils','Primera victoria sin herramientas','Prima vittoria senza strumenti','Primeira vitória sem ferramentas','أول فوز دون أدوات'],
 'first-attempt-perfect':['レベル3以降で初挑戦スター3個','레벨 3부터 첫 시도에 별 3개','Ab Level 3 beim ersten Versuch 3 Sterne','3 étoiles au premier essai dès le niveau 3','3 estrellas al primer intento desde el nivel 3','3 stelle al primo tentativo dal livello 3','3 estrelas na primeira tentativa a partir da fase 3','ثلاث نجوم من أول محاولة بدءًا من المستوى 3'],
 'narrow-escape':['ぎりぎりセーフ','아슬아슬한 탈출','Knapp geschafft','De justesse','Por los pelos','Per un soffio','Por um triz','نجاة في اللحظة الأخيرة']
};
export function localizedMerit(key,locale){
 const index=languages.indexOf(locale);if(index<0)return null;
 const numbered=/^(shipping|sorting|stage|perfect|unaided|days)-(\d+)$/.exec(key);
 const text=templates[numbered?.[1]??key]?.[index];
 return text?.replace('{n}',numbered?new Intl.NumberFormat(locale).format(Number(numbered[2])):'')??null;
}
