// Local display-name translations only; category IDs and rules are unchanged.
// Automated coverage is complete; native-speaker editorial review remains pending.
import second from './categories-2.js';
import third from './categories-3.js';
import fourth from './categories-4.js';
const locales=['ja','ko','de','fr','es','it','pt-BR','ar'];
const table=String.raw`
File Folders|ファイル|파일 폴더|Aktenordner|Chemises|Carpetas|Cartelle|Pastas|مجلدات ملفات
Throw Blankets|ひざ掛け|담요|Wohndecken|Plaids|Mantas|Coperte|Mantas|بطانيات
Yoga Mats|ヨガマット|요가 매트|Yogamatten|Tapis de yoga|Esterillas de yoga|Tappetini yoga|Tapetes de ioga|حصائر يوغا
Yoga Blocks|ヨガブロック|요가 블록|Yogablöcke|Briques de yoga|Bloques de yoga|Blocchi yoga|Blocos de ioga|مكعبات يوغا
Pilates Rings|ピラティスリング|필라테스 링|Pilatesringe|Anneaux de Pilates|Aros de pilates|Anelli Pilates|Aros de pilates|حلقات بيلاتس
Foam Rollers|フォームローラー|폼롤러|Faszienrollen|Rouleaux en mousse|Rodillos de espuma|Rulli in schiuma|Rolos de espuma|أسطوانات تدليك
Loop Resistance Bands|トレーニングバンド|루프 밴드|Fitnessbänder|Bandes de résistance|Bandas elásticas|Elastici fitness|Faixas elásticas|أشرطة مقاومة
Dumbbells|ダンベル|덤벨|Hanteln|Haltères|Mancuernas|Manubri|Halteres|أثقال يدوية
Hair Brushes|ヘアブラシ|헤어브러시|Haarbürsten|Brosses à cheveux|Cepillos de pelo|Spazzole per capelli|Escovas de cabelo|فرش شعر
Neck Dusting Brushes|ネックブラシ|목 브러시|Nackenpinsel|Blaireaux de nuque|Brochas de nuca|Spazzole da collo|Espanadores de nuca|فرش تنظيف الرقبة
Haircutting Shears|散髪ばさみ|이발 가위|Friseurscheren|Ciseaux de coiffure|Tijeras de peluquería|Forbici da parrucchiere|Tesouras de cabeleireiro|مقصات حلاقة
Hair Clippers|バリカン|이발기|Haarschneider|Tondeuses|Máquinas cortapelo|Tagliacapelli|Máquinas de cortar cabelo|آلات قص الشعر
Animal Figures|動物フィギュア|동물 피규어|Tierfiguren|Figurines d’animaux|Figuras de animales|Statuine di animali|Miniaturas de animais|مجسمات حيوانات
Animal Plush Toys|動物のぬいぐるみ|동물 인형|Tierkuscheltiere|Peluches d’animaux|Peluches de animales|Peluche di animali|Bichos de pelúcia|دمى حيوانات محشوة
Apple Juice|リンゴジュース|사과 주스|Apfelsaft|Jus de pomme|Zumo de manzana|Succo di mela|Suco de maçã|عصير تفاح
Apples|リンゴ|사과|Äpfel|Pommes|Manzanas|Mele|Maçãs|تفاح
Aprons|エプロン|앞치마|Schürzen|Tabliers|Delantales|Grembiuli|Aventais|مآزر
Baby Bottles|哺乳瓶|젖병|Babyflaschen|Biberons|Biberones|Biberon|Mamadeiras|رضّاعات
Backpacks|リュック|배낭|Rucksäcke|Sacs à dos|Mochilas|Zaini|Mochilas|حقائب ظهر
Badges|バッジ|배지|Anstecker|Badges|Insignias|Spille|Broches|شارات
Bank Cards|銀行カード|은행 카드|Bankkarten|Cartes bancaires|Tarjetas bancarias|Carte bancarie|Cartões bancários|بطاقات مصرفية
Banknotes|紙幣|지폐|Geldscheine|Billets|Billetes|Banconote|Cédulas|أوراق نقدية
Bar Soap|固形石けん|고형 비누|Seifenstücke|Pains de savon|Pastillas de jabón|Saponette|Sabonetes em barra|صابون قطع
Basins|洗面器|대야|Waschschüsseln|Bassines|Palanganas|Bacinelle|Bacias|أحواض
Baskets|かご|바구니|Körbe|Paniers|Cestas|Cesti|Cestas|سلال
Bath Poufs|バススポンジ|샤워볼|Badeschwämme|Fleurs de douche|Esponjas de baño|Spugne da bagno|Esponjas de banho|ليف استحمام
Bath Towels|バスタオル|목욕 수건|Badetücher|Serviettes de bain|Toallas de baño|Teli da bagno|Toalhas de banho|مناشف حمام
Batteries|電池|건전지|Batterien|Piles|Pilas|Batterie|Pilhas|بطاريات
Bear|クマ|곰|Bär|Ours|Oso|Orso|Urso|دب
Bells|ベル|방울|Glocken|Cloches|Campanas|Campanelle|Sinos|أجراس
Belts|ベルト|벨트|Gürtel|Ceintures|Cinturones|Cinture|Cintos|أحزمة
Blind Boxes|サプライズボックス|랜덤 상자|Überraschungsboxen|Boîtes surprises|Cajas sorpresa|Scatole sorpresa|Caixas surpresa|صناديق مفاجآت
Blocks|積み木|블록|Bauklötze|Cubes|Bloques|Mattoncini|Blocos|مكعبات
Blood Pressure Monitors|血圧計|혈압계|Blutdruckmesser|Tensiomètres|Tensiómetros|Misuratori di pressione|Medidores de pressão|أجهزة قياس الضغط
Books|本|책|Bücher|Livres|Libros|Libri|Livros|كتب
Bouquets|花束|꽃다발|Blumensträuße|Bouquets|Ramos|Mazzi di fiori|Buquês|باقات زهور
Bowling Bag|ボウリングバッグ|볼링 가방|Bowlingtasche|Sac de bowling|Bolsa de bolos|Borsa da bowling|Bolsa de boliche|حقيبة بولينغ
Bowling Ball|ボウリングボール|볼링공|Bowlingkugel|Boule de bowling|Bola de bolos|Palla da bowling|Bola de boliche|كرة بولينغ
Bowling Pin|ボウリングピン|볼링 핀|Bowlingpin|Quille|Bolo|Birillo|Pino de boliche|قنينة بولينغ
Bowling Shoes|ボウリングシューズ|볼링화|Bowlingschuhe|Chaussures de bowling|Zapatos de bolos|Scarpe da bowling|Sapatos de boliche|أحذية بولينغ
Bowls|ボウル|그릇|Schüsseln|Bols|Cuencos|Ciotole|Tigelas|أوعية
Boxes|箱|상자|Kisten|Boîtes|Cajas|Scatole|Caixas|صناديق
Bracelets|ブレスレット|팔찌|Armbänder|Bracelets|Pulseras|Bracciali|Pulseiras|أساور
Bread|パン|빵|Brot|Pain|Pan|Pane|Pães|خبز
Brooms|ほうき|빗자루|Besen|Balais|Escobas|Scope|Vassouras|مكانس
Brushes|ブラシ|솔|Bürsten|Brosses|Cepillos|Spazzole|Escovas|فرش
Bubble Tea Cups|タピオカドリンク|버블티 컵|Bubble-Tea-Becher|Gobelets de bubble tea|Vasos de té de burbujas|Bicchieri di bubble tea|Copos de chá com bolhas|أكواب شاي الفقاعات
Bubble Toys|シャボン玉のおもちゃ|비눗방울 장난감|Seifenblasenspielzeug|Jouets à bulles|Juguetes de burbujas|Giochi di bolle|Brinquedos de bolhas|ألعاب فقاعات
Buckets|バケツ|양동이|Eimer|Seaux|Cubos|Secchi|Baldes|دلاء
Buns|丸パン|빵 롤|Brötchen|Petits pains|Panecillos|Panini|Pãezinhos|لفائف خبز
Burgers|ハンバーガー|햄버거|Burger|Burgers|Hamburguesas|Hamburger|Hambúrgueres|برغر
Cables|ケーブル|케이블|Kabel|Câbles|Cables|Cavi|Cabos|كابلات
Cake Boxes|ケーキ箱|케이크 상자|Kuchenschachteln|Boîtes à gâteaux|Cajas de pastel|Scatole per torte|Caixas de bolo|علب كعك
Calculators|電卓|계산기|Taschenrechner|Calculatrices|Calculadoras|Calcolatrici|Calculadoras|آلات حاسبة
Cameras|カメラ|카메라|Kameras|Appareils photo|Cámaras|Fotocamere|Câmeras|كاميرات
Camping Torches|キャンプ用ライト|캠핑 손전등|Campinglampen|Lampes de camping|Linternas de camping|Torce da campeggio|Lanternas de camping|مصابيح تخييم
Candles|ろうそく|양초|Kerzen|Bougies|Velas|Candele|Velas|شموع
Candy|キャンディ|사탕|Süßigkeiten|Bonbons|Caramelos|Caramelle|Balas|حلوى
Candy Baskets|お菓子かご|사탕 바구니|Süßigkeitenkörbe|Paniers à bonbons|Cestas de caramelos|Cesti di caramelle|Cestas de doces|سلال حلوى
Candy Jars|キャンディジャー|사탕 병|Bonbongläser|Bocaux à bonbons|Tarros de caramelos|Barattoli di caramelle|Potes de doces|مرطبانات حلوى
Canned Food|缶詰|통조림|Konserven|Conserves|Conservas|Cibo in scatola|Enlatados|أطعمة معلبة
Cans|缶|캔|Dosen|Canettes|Latas|Lattine|Latas|علب معدنية
Canvas Bags|キャンバスバッグ|캔버스 가방|Stofftaschen|Sacs en toile|Bolsas de lona|Borse di tela|Bolsas de lona|حقائب قماش
Car Keys|車の鍵|자동차 열쇠|Autoschlüssel|Clés de voiture|Llaves del coche|Chiavi dell’auto|Chaves de carro|مفاتيح سيارة
Card Terminals|カード決済端末|카드 단말기|Kartenterminals|Terminaux de paiement|Terminales de pago|Terminali di pagamento|Máquinas de cartão|أجهزة دفع بالبطاقة
Cassette Tapes|カセットテープ|카세트테이프|Kassetten|Cassettes|Casetes|Musicassette|Fitas cassete|أشرطة كاسيت
Cat|ネコ|고양이|Katze|Chat|Gato|Gatto|Gato|قط
Cat Food|キャットフード|고양이 사료|Katzenfutter|Nourriture pour chats|Comida para gatos|Cibo per gatti|Ração para gatos|طعام قطط
Cat Litter|猫砂|고양이 모래|Katzenstreu|Litière|Arena para gatos|Lettiera per gatti|Areia para gatos|رمل قطط
Cat Wands|猫じゃらし|고양이 낚싯대|Katzenangeln|Cannes à chat|Varitas para gatos|Bacchette per gatti|Varinhas para gatos|عصي لعب للقطط
Ceramic Cups|陶器のカップ|도자기 컵|Keramiktassen|Tasses en céramique|Tazas de cerámica|Tazze in ceramica|Canecas de cerâmica|أكواب خزفية
Cheese|チーズ|치즈|Käse|Fromage|Queso|Formaggio|Queijo|جبن
Chew Toys|かむおもちゃ|씹는 장난감|Kauspielzeug|Jouets à mâcher|Mordedores|Giochi da mordere|Brinquedos de morder|ألعاب مضغ
Chewing Gum|ガム|껌|Kaugummi|Chewing-gums|Chicles|Gomme da masticare|Chicletes|علكة
Chips|ポテトチップス|감자칩|Chips|Chips|Patatas fritas|Patatine|Batatas chips|رقائق بطاطس
Chocolate|チョコレート|초콜릿|Schokolade|Chocolat|Chocolate|Cioccolato|Chocolate|شوكولاتة
Christmas Trees|クリスマスツリー|크리스마스트리|Weihnachtsbäume|Sapins de Noël|Árboles de Navidad|Alberi di Natale|Árvores de Natal|أشجار عيد الميلاد
Cleaner|洗剤|세정제|Reinigungsmittel|Nettoyant|Limpiador|Detergente|Limpador|منظف
Clippers|爪切り|손톱깎이|Knipser|Coupe-ongles|Cortauñas|Tagliaunghie|Cortadores de unha|قصّافات
Cloaks|マント|망토|Umhänge|Capes|Capas|Mantelli|Capas|عباءات
Cloth Shoes|布靴|천 신발|Stoffschuhe|Chaussures en toile|Zapatos de tela|Scarpe di tela|Sapatos de tecido|أحذية قماشية
Clothes|衣類|옷|Kleidung|Vêtements|Ropa|Vestiti|Roupas|ملابس
Coffee Beans|コーヒー豆|원두|Kaffeebohnen|Grains de café|Café en grano|Chicchi di caffè|Grãos de café|حبوب قهوة
Coffee Cups|コーヒーカップ|커피잔|Kaffeetassen|Tasses à café|Tazas de café|Tazze da caffè|Xícaras de café|أكواب قهوة
Coffee Supplies|コーヒー用品|커피 도구|Kaffeezubehör|Accessoires de café|Utensilios de café|Accessori da caffè|Utensílios de café|لوازم قهوة
Colorful Balls|カラーボール|알록달록 공|Bunte Bälle|Balles colorées|Pelotas de colores|Palline colorate|Bolas coloridas|كرات ملونة
Combs|くし|빗|Kämme|Peignes|Peines|Pettini|Pentes|أمشاط
Commemorative Coins|記念硬貨|기념주화|Gedenkmünzen|Pièces commémoratives|Monedas conmemorativas|Monete commemorative|Moedas comemorativas|عملات تذكارية
Computer accessories|パソコン周辺機器|컴퓨터 주변기기|Computerzubehör|Accessoires informatiques|Accesorios de ordenador|Accessori per computer|Acessórios de computador|ملحقات حاسوب
Cookies|クッキー|쿠키|Kekse|Biscuits|Galletas|Biscotti|Biscoitos|بسكويت
Cooking Oil|食用油|식용유|Speiseöl|Huile de cuisson|Aceite de cocina|Olio da cucina|Óleo de cozinha|زيت طهي
Cooking Pots|鍋|냄비|Kochtöpfe|Marmites|Ollas|Pentole|Panelas|قدور
Corn|トウモロコシ|옥수수|Mais|Maïs|Maíz|Mais|Milho|ذرة
Correction Tools|修正用品|수정 도구|Korrekturmittel|Correcteurs|Correctores|Correttori|Corretivos|أدوات تصحيح
Cosmetics|化粧品|화장품|Kosmetik|Cosmétiques|Cosméticos|Cosmetici|Cosméticos|مستحضرات تجميل
Cotton Rolls|綿ロール|솜 롤|Watterollen|Rouleaux de coton|Rollos de algodón|Rotoli di cotone|Rolos de algodão|لفائف قطن
Cotton Swabs|綿棒|면봉|Wattestäbchen|Cotons-tiges|Bastoncillos|Bastoncini cotonati|Cotonetes|أعواد قطن
Craft Knives|カッター|공예용 칼|Bastelmesser|Cutters|Cúteres|Taglierini|Estiletes|مشارط أشغال
Cranberry Sauce|クランベリーソース|크랜베리 소스|Cranberrysoße|Sauce aux canneberges|Salsa de arándanos|Salsa di mirtilli rossi|Molho de cranberry|صلصة توت بري
Crayon Tins|クレヨン缶|크레용 통|Wachsmalstiftdosen|Boîtes de crayons gras|Latas de ceras|Scatole di pastelli|Latas de giz de cera|علب ألوان شمعية
Crystal Balls|水晶玉|수정구|Kristallkugeln|Boules de cristal|Bolas de cristal|Sfere di cristallo|Bolas de cristal|كرات بلورية
Cupcakes & Puddings|カップケーキとプリン|컵케이크와 푸딩|Cupcakes und Pudding|Cupcakes et flans|Magdalenas y pudines|Cupcake e budini|Cupcakes e pudins|كعك صغير وبودينغ
Cups|カップ|컵|Tassen|Tasses|Tazas|Tazze|Copos|أكواب
Curling Irons|ヘアアイロン|고데기|Lockenstäbe|Fers à boucler|Rizadores|Arricciacapelli|Modeladores de cachos|مكواة تجعيد
Cushions|クッション|쿠션|Kissen|Coussins|Cojines|Cuscini|Almofadas|وسائد
Cutlery|カトラリー|식기류|Besteck|Couverts|Cubiertos|Posate|Talheres|أدوات مائدة
Cutting Boards|まな板|도마|Schneidebretter|Planches à découper|Tablas de cortar|Taglieri|Tábuas de corte|ألواح تقطيع
`;
export const cleanCategory=name=>String(name).replace(/^(?:c?\d+)\s+/i,'').replace(/^pose\s+/i,'').trim();
export const categoryTranslations=new Map([table,second,third,fourth].map(s=>s.trim()).join('\n').split('\n').map(line=>{const [name,...values]=line.split('|');if(values.length!==8)throw Error(`Category translation columns: ${name}`);return [cleanCategory(name).toLowerCase(),Object.fromEntries(locales.map((locale,i)=>[locale,values[i]]))];}));
export function localizedCategory(name,locale){return categoryTranslations.get(cleanCategory(name).toLowerCase())?.[locale]??null;}
