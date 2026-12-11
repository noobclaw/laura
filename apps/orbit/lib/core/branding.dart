import 'package:flutter/material.dart';
import 'l10n.dart';

/// All per-app identity lives here. `scripts/new_app.mjs` rewrites the
/// string constants; tweak colors/links by hand per app.
///
/// i18n: the script seeds the same display name into both languages — set the
/// proper per-locale names by hand (store/listing.md has both). Same for the
/// android side: android/app/src/main/res/values{,-zh}/strings.xml.
abstract final class Branding {
  static const String appNameEn = 'Orbit';
  static const String appNameZh = appNameEn;
  static String get appName => tr(zh: appNameZh, en: appNameEn, zht: appNameEn);

  static const String version = '1.1.3';

  /// App Store ID, for the Settings "Rate this app" row.
  static const String appStoreId = '6806894318';

  /// Seed for the Material 3 color scheme — the blue of a deep, clear night.
  static const Color seedColor = Color(0xFF2F6BFF);

  /// Shown in Settings > About. Keep the no-network promise accurate:
  /// the app ships without the INTERNET permission.
  static String get aboutText => tr(
        zh: 'Orbit 告诉你头顶那颗人造卫星几点几分、从哪个方位过境。轨道推演(SGP4)、日照判定、方位对齐全部在你的手机上算完——不申请网络权限,没有账号,没有广告。\n\n'
            '应用内置一份公开的轨道根数快照,你也可以随时粘贴导入更新的数据。',
        en: 'Orbit tells you when the satellite overhead passes, and which way to look. Orbital propagation (SGP4), sunlight geometry and compass alignment all run on your phone — no network permission, no account, no ads.\n\n'
            'A public snapshot of orbital elements ships with the app, and you can paste in fresher data any time.', zht: 'Orbit 告訴你頭頂那顆人造衛星幾點幾分、從哪個方位過境。軌道推算（SGP4）、日照判定、方位對準全部在你的手機上完成——不需要網路權限，沒有帳號，沒有廣告。\n\n應用程式內建一份公開的軌道根數快照，你也可以隨時貼上更新的資料。', ja: 'Orbit は、頭上を通る人工衛星がいつ、どの方角から見えるかを教えます。軌道計算(SGP4)、日照判定、方位合わせはすべてスマホの中で行い、ネットワーク権限・アカウント・広告はありません。\n\n公開されている軌道要素のスナップショットを内蔵しており、新しいデータはいつでも貼り付けで更新できます。', ko: 'Orbit은 머리 위를 지나는 인공위성이 언제, 어느 방향으로 지나가는지 알려 줍니다. 궤도 계산(SGP4), 햇빛 판정, 방위 맞추기는 모두 휴대폰 안에서 처리하며 네트워크 권한·계정·광고가 없습니다.\n\n공개된 궤도 요소 스냅샷이 앱에 들어 있고, 더 최신 데이터는 언제든 붙여 넣어 갱신할 수 있습니다.', de: 'Orbit sagt dir, wann der Satellit über dir vorbeizieht und wohin du schauen musst. Bahnberechnung (SGP4), Beleuchtung durch die Sonne und Kompassausrichtung laufen komplett auf deinem Telefon – ohne Netzwerkzugriff, ohne Konto, ohne Werbung.\n\nEin öffentlicher Satz Bahnelemente ist eingebaut; neuere Daten kannst du jederzeit einfügen.', fr: 'Orbit vous dit quand le satellite passe au-dessus de vous et dans quelle direction regarder. Le calcul d’orbite (SGP4), l’éclairage solaire et l’alignement à la boussole se font entièrement sur votre téléphone – sans accès réseau, sans compte, sans publicité.\n\nUn instantané public des éléments orbitaux est inclus, et vous pouvez coller des données plus récentes à tout moment.', es: 'Orbit te dice cuándo pasa el satélite sobre ti y hacia dónde mirar. La propagación orbital (SGP4), la iluminación solar y la orientación con la brújula se calculan en tu teléfono: sin acceso a la red, sin cuenta y sin anuncios.\n\nLa app incluye una copia pública de elementos orbitales y puedes pegar datos más recientes cuando quieras.', pt: 'O Orbit diz quando o satélite passa sobre você e para onde olhar. A propagação orbital (SGP4), a iluminação solar e o alinhamento pela bússola são calculados no seu celular: sem acesso à rede, sem conta e sem anúncios.\n\nO app traz uma cópia pública dos elementos orbitais, e você pode colar dados mais recentes a qualquer momento.', it: 'Orbit ti dice quando il satellite passa sopra di te e dove guardare. Propagazione orbitale (SGP4), illuminazione solare e allineamento con la bussola avvengono tutti sul telefono: niente accesso alla rete, niente account, niente pubblicità.\n\nL’app include un’istantanea pubblica degli elementi orbitali e puoi incollare dati più recenti quando vuoi.',
      );

  static Uri get privacyPolicyUri => Uri.https(
        '256btc.com',
        '/privacy/orbit/',
        {'lang': switch (AppLanguage.effectiveCode) {
          'zh' => 'zh-Hans',
          'zht' => 'zh-Hant',
          'pt' => 'pt-BR',
          final code => code,
        }},
      );

  static String get privacyPolicy => tr(
        zh: "所有处理均在你的设备本地完成。应用不申请网络权限,不包含任何统计或广告 SDK,也不使用任何第三方服务。\n\n定位权限是可选的,只用于取一次坐标来计算过境时刻,坐标只保存在本机;你也可以完全不给权限,手动输入经纬度。\n\n你在应用内创建的数据仅保存在你的设备上,卸载应用即被删除。\n\n卫星目录随应用提供。你可以粘贴轨道数据（TLE）在本机导入。分享对象是你选择的应用或服务，内容可能包含观测点名称，但不含坐标。\n\nlineascription@gmail.com",
        en: "All processing happens locally on your device. The app does not request network access, does not contain analytics or advertising SDKs, and does not use third-party services.\n\nLocation permission is optional and used only to take a single fix for computing pass times. Coordinates stay on this device, and you can skip the permission entirely and type coordinates instead.\n\nData you create in the app stays on your device and is removed when you uninstall the app.\n\nThe satellite catalog is included in the app. You can paste orbital data (TLE) to import it on your device. Shares go to the app or service you choose and can include the observing site name, without coordinates.\n\nlineascription@gmail.com",
        zht: "所有處理都在你的裝置本機完成。應用程式不需要網路權限，不含任何統計或廣告 SDK，也不使用任何第三方服務。\n\n定位權限是選擇性的，只用來取得一次座標以計算過境時刻，座標只儲存在本機；你也可以完全不給權限，手動輸入經緯度。\n\n你在應用程式中建立的資料只儲存在你的裝置上，解除安裝即刪除。\n\n衛星目錄隨 App 提供。你可以貼上軌道資料（TLE）在裝置上匯入。分享內容由你指定的 App 或服務接收，可能包含觀測點名稱，但不含座標。\n\nlineascription@gmail.com",
        ja: "すべての処理は端末内で行われます。ネットワーク権限を求めず、解析や広告の SDK も第三者サービスも使いません。\n\n位置情報の許可は任意で、通過時刻を計算するために一度だけ座標を取得します。座標は端末内にのみ保存され、許可せずに緯度経度を手入力することもできます。\n\nアプリで作成したデータは端末内にのみ保存され、アプリを削除すると消去されます。\n\n衛星カタログはアプリに含まれます。軌道データ（TLE）を貼り付けて端末内に読み込めます。共有先は選択したアプリやサービスで、観測地点名が含まれる場合がありますが、座標は含まれません。\n\nlineascription@gmail.com",
        ko: "모든 처리는 기기 안에서 이루어집니다. 네트워크 권한을 요청하지 않으며 분석·광고 SDK나 외부 서비스를 사용하지 않습니다.\n\n위치 권한은 선택 사항이며, 통과 시각 계산을 위해 좌표를 한 번만 가져옵니다. 좌표는 기기에만 저장되며, 권한 없이 위도·경도를 직접 입력할 수도 있습니다.\n\n앱에서 만든 데이터는 기기에만 저장되고 앱을 삭제하면 함께 지워집니다.\n\n위성 목록은 앱에 포함됩니다. 궤도 데이터(TLE)를 붙여 넣어 기기로 가져올 수 있습니다. 공유하면 선택한 앱이나 서비스로 보내며, 관측지 이름이 포함될 수 있지만 좌표는 포함되지 않습니다.\n\nlineascription@gmail.com",
        de: "Alle Berechnungen laufen lokal auf deinem Gerät. Die App fordert keinen Netzwerkzugriff an, enthält keine Analyse- oder Werbe-SDKs und nutzt keine Drittanbieterdienste.\n\nDie Standortfreigabe ist optional und dient nur dazu, einmal Koordinaten für die Überflugzeiten zu bestimmen. Die Koordinaten bleiben auf dem Gerät; du kannst die Freigabe auch ablehnen und die Koordinaten eintippen.\n\nDaten, die du in der App anlegst, bleiben auf deinem Gerät und werden beim Löschen der App entfernt.\n\nDer Satellitenkatalog ist in der App enthalten. Du kannst Bahndaten (TLE) auf dem Gerät einfügen und importieren. Beim Teilen gehen die Daten an die von dir gewählte App oder den Dienst und können den Namen des Beobachtungsorts ohne Koordinaten enthalten.\n\nlineascription@gmail.com",
        fr: "Tous les traitements ont lieu sur votre appareil. L’app ne demande pas d’accès réseau, ne contient aucun SDK d’analyse ou de publicité et n’utilise aucun service tiers.\n\nL’autorisation de localisation est facultative et ne sert qu’à relever une fois vos coordonnées pour calculer les heures de passage. Elles restent sur l’appareil, et vous pouvez refuser l’autorisation pour saisir vos coordonnées à la main.\n\nLes données créées dans l’app restent sur votre appareil et sont supprimées avec l’app.\n\nLe catalogue de satellites est inclus. Vous pouvez importer des données orbitales (TLE) en les collant sur l’appareil. Le partage se fait vers l’application ou le service choisi et peut inclure le nom du lieu d’observation, sans ses coordonnées.\n\nlineascription@gmail.com",
        es: "Todo el procesamiento se hace en tu dispositivo. La app no solicita acceso a la red, no contiene SDK de analítica ni de publicidad y no usa servicios de terceros.\n\nEl permiso de ubicación es opcional y solo se usa para tomar una vez tus coordenadas y calcular los pasos. Las coordenadas se quedan en el dispositivo; también puedes no dar el permiso y escribirlas a mano.\n\nLos datos que crees en la app se quedan en tu dispositivo y se borran al desinstalarla.\n\nEl catálogo de satélites está incluido. Puedes pegar datos orbitales (TLE) para importarlos en el dispositivo. Al compartir, la información se envía a la app o al servicio elegido y puede incluir el nombre del lugar de observación, sin coordenadas.\n\nlineascription@gmail.com",
        pt: "Todo o processamento acontece no seu aparelho. O app não pede acesso à rede, não contém SDKs de análise ou publicidade e não usa serviços de terceiros.\n\nA permissão de localização é opcional e serve apenas para obter uma vez as coordenadas e calcular as passagens. As coordenadas ficam no aparelho, e você pode recusar a permissão e digitá-las.\n\nOs dados criados no app ficam no seu aparelho e são apagados ao desinstalá-lo.\n\nO catálogo de satélites está incluído. Você pode colar dados orbitais (TLE) para importá-los no dispositivo. O compartilhamento envia as informações ao app ou serviço escolhido e pode incluir o nome do local de observação, sem coordenadas.\n\nlineascription@gmail.com",
        it: "Tutta l’elaborazione avviene sul dispositivo. L’app non richiede accesso alla rete, non contiene SDK di analisi o pubblicità e non usa servizi di terze parti.\n\nIl permesso di posizione è facoltativo e serve solo a rilevare una volta le coordinate per calcolare i passaggi. Le coordinate restano sul dispositivo e puoi anche negare il permesso e inserirle a mano.\n\nI dati creati nell’app restano sul dispositivo e vengono eliminati quando disinstalli l’app.\n\nIl catalogo satellitare è incluso. Puoi importare i dati orbitali (TLE) sul dispositivo incollandoli. La condivisione invia i dati all’app o al servizio scelto e può includere il nome del luogo di osservazione, senza coordinate.\n\nlineascription@gmail.com",
      );
}
