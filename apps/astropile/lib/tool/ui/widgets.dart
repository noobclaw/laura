import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../app_theme.dart';
import '../engine/asterism.dart';
import '../engine/pipeline.dart';
import '../engine/stack.dart';
import '../models.dart';
import 'ds_tokens.dart';

/// Localise a per-frame alignment failure. The worker isolates hand back the
/// enum, never a string — a fresh isolate does not carry the user's manual
/// language choice.
String alignFailureText(AlignFailure f) => switch (f) {
      AlignFailure.sizeMismatch => tr(
          zh: '画幅和参考帧不一致,无法叠加',
          en: 'A different pixel size than the reference frame', zht: '尺寸和參考幀不一致，無法疊加', ja: '基準フレームと画素サイズが違います', ko: '기준 프레임과 픽셀 크기가 다릅니다', de: 'Andere Pixelgröße als das Referenzbild', fr: 'Taille différente de l’image de référence', es: 'Tamaño distinto al del fotograma de referencia', pt: 'Tamanho diferente do quadro de referência', it: 'Dimensione diversa dal fotogramma di riferimento'),
      AlignFailure.tooLarge => tr(
          zh: '照片像素太多,这台设备处理不了',
          en: 'Too many pixels for this device to process', zht: '照片像素太多，這台裝置處理不了', ja: '画素数が多すぎて、この端末では処理できません', ko: '픽셀이 너무 많아 이 기기에서 처리할 수 없습니다', de: 'Zu viele Pixel für dieses Gerät', fr: 'Trop de pixels pour cet appareil', es: 'Demasiados píxeles para este dispositivo', pt: 'Pixels demais para este aparelho', it: 'Troppi pixel per questo dispositivo'),
      AlignFailure.tooFewMatches => tr(
          zh: '和参考帧对上的星点太少,不足以定位',
          en: 'Too few stars matched the reference frame to place it reliably', zht: '和參考幀對上的星點太少，不足以定位', ja: '基準と一致した星が少なすぎて、位置を決められません', ko: '기준과 일치한 별이 너무 적어 위치를 정할 수 없습니다', de: 'Zu wenige Sterne passen zur Referenz, um das Bild sicher zu platzieren', fr: 'Trop peu d’étoiles appariées à la référence pour la placer', es: 'Muy pocas estrellas coinciden con la referencia para situarlo', pt: 'Poucas estrelas casam com a referência para posicioná-lo', it: 'Troppo poche stelle combaciano con il riferimento per collocarlo'),
      AlignFailure.tooFewStars => tr(
          zh: '检出的星点太少(至少要 3 颗)',
          en: 'Too few stars detected (three is the minimum)', zht: '偵測到的星點太少（至少要 3 顆）', ja: '検出した星が少なすぎます(最低 3 個)', ko: '검출된 별이 너무 적습니다(최소 3개)', de: 'Zu wenige Sterne gefunden (mindestens drei)', fr: 'Trop peu d’étoiles détectées (trois au minimum)', es: 'Muy pocas estrellas detectadas (mínimo tres)', pt: 'Poucas estrelas detectadas (mínimo de três)', it: 'Troppo poche stelle trovate (minimo tre)'),
      AlignFailure.tooBright => tr(
          zh: '画面过亮,分不出星点',
          en: 'The frame is too bright to separate stars from the sky', zht: '畫面過亮，分不出星點', ja: '明るすぎて星と空を区別できません', ko: '너무 밝아 별과 하늘을 구분할 수 없습니다', de: 'Das Bild ist zu hell, um Sterne vom Himmel zu trennen', fr: 'Image trop claire pour distinguer les étoiles du ciel', es: 'La imagen es demasiado clara para separar estrellas y cielo', pt: 'A imagem está clara demais para separar estrelas e céu', it: 'L’immagine è troppo chiara per separare stelle e cielo'),
      AlignFailure.noMatch => tr(
          zh: '找不到与参考帧相符的星阵',
          en: 'No star pattern matches the reference frame', zht: '找不到與參考幀相符的星群', ja: '基準と一致する星の並びがありません', ko: '기준과 맞는 별 배열이 없습니다', de: 'Kein Sternmuster passt zur Referenz', fr: 'Aucun motif d’étoiles ne correspond à la référence', es: 'Ningún patrón de estrellas coincide con la referencia', pt: 'Nenhum padrão de estrelas bate com a referência', it: 'Nessuno schema di stelle corrisponde al riferimento'),
      AlignFailure.highResidual => tr(
          zh: '对齐误差过大(可能中途移动或换了镜头)',
          en: 'The fit is too loose — the phone moved a lot, or the lens changed', zht: '對齊誤差過大（可能中途移動或換了鏡頭）', ja: '合わせの誤差が大きすぎます(大きく動いたか、レンズが変わった)', ko: '정렬 오차가 너무 큽니다(크게 움직였거나 렌즈가 바뀜)', de: 'Die Passung ist zu ungenau – das Telefon hat sich stark bewegt oder das Objektiv gewechselt', fr: 'Ajustement trop lâche – le téléphone a beaucoup bougé ou l’objectif a changé', es: 'El ajuste es demasiado flojo: el teléfono se movió mucho o cambió el objetivo', pt: 'O ajuste ficou frouxo demais: o celular mexeu muito ou a lente mudou', it: 'L’adattamento è troppo impreciso: il telefono si è mosso molto o è cambiato obiettivo'),
      AlignFailure.decodeFailed =>
        tr(zh: '这张照片无法解码', en: 'This photo could not be decoded', zht: '這張照片無法解碼', ja: 'この写真は読み込めません', ko: '이 사진을 해독할 수 없습니다', de: 'Dieses Foto ließ sich nicht dekodieren', fr: 'Cette photo n’a pas pu être décodée', es: 'No se pudo decodificar esta foto', pt: 'Não foi possível decodificar esta foto', it: 'Impossibile decodificare questa foto'),
      AlignFailure.blurry => tr(
          zh: '星点比参考帧粗一倍以上(失焦、手抖或有薄云)',
          en: 'Stars are more than twice as fat as on the reference (defocus, shake or haze)', zht: '星點比參考幀粗一倍以上（失焦、手震或有薄雲）', ja: '星像が基準の 2 倍以上太い(ピンぼけ、手ぶれ、薄雲)', ko: '별이 기준보다 두 배 넘게 퍼짐(초점, 흔들림, 옅은 구름)', de: 'Sterne mehr als doppelt so dick wie auf der Referenz (Unschärfe, Verwacklung oder Dunst)', fr: 'Étoiles plus de deux fois plus grosses que sur la référence (flou, bougé ou brume)', es: 'Estrellas más del doble de gruesas que en la referencia (desenfoque, movimiento o bruma)', pt: 'Estrelas com mais do dobro da largura da referência (desfoque, tremor ou névoa)', it: 'Stelle più del doppio più grosse che nel riferimento (sfocatura, mosso o foschia)'),
    };

/// One-line hint for what to do about a failure. The wedge is not "we told
/// you it failed" but "we told you what to change".
String alignFailureHint(AlignFailure f) => switch (f) {
      AlignFailure.sizeMismatch => tr(
          zh: '同一次拍摄里不要切换镜头或画幅比例。',
          en: 'Keep the same lens and aspect ratio across the burst.', zht: '整組連拍保持同一顆鏡頭與畫面比例。', ja: '連写の間は同じレンズと縦横比のままにしてください。', ko: '연사 내내 같은 렌즈와 화면비를 유지하세요.', de: 'Bleib bei derselben Linse und demselben Seitenverhältnis.', fr: 'Gardez le même objectif et le même format pendant la rafale.', es: 'Usa el mismo objetivo y la misma proporción en toda la ráfaga.', pt: 'Mantenha a mesma lente e proporção em toda a sequência.', it: 'Mantieni lo stesso obiettivo e lo stesso formato per tutta la raffica.'),
      AlignFailure.tooLarge => tr(
          zh: '关掉相机的最高像素模式,或先把照片缩小后再叠。',
          en: 'Turn off the camera\'s highest-megapixel mode, or shrink the photos first.', zht: '關掉相機的最高畫素模式，或先把照片縮小。', ja: 'カメラの最高画素モードをオフにするか、先に写真を縮小してください。', ko: '카메라 최고 화소 모드를 끄거나 사진을 먼저 줄이세요.', de: 'Schalte den Höchstauflösungsmodus der Kamera aus oder verkleinere die Fotos zuerst.', fr: 'Désactivez le mode haute définition maximale ou réduisez d’abord les photos.', es: 'Desactiva el modo de máxima resolución de la cámara o reduce antes las fotos.', pt: 'Desligue o modo de resolução máxima da câmera ou reduza as fotos antes.', it: 'Disattiva la modalità alla massima risoluzione o riduci prima le foto.'),
      AlignFailure.tooFewMatches => tr(
          zh: '换一张星点更多的照片作参考帧,或把这帧勾掉。',
          en: 'Use a frame with more stars as the reference, or untick this one.', zht: '改用星點更多的那張當參考幀，或取消勾選這一張。', ja: '星の多いフレームを基準にするか、このフレームを外してください。', ko: '별이 더 많은 프레임을 기준으로 하거나 이 프레임을 빼세요.', de: 'Nimm ein Bild mit mehr Sternen als Referenz oder wähle dieses ab.', fr: 'Prenez comme référence une image plus étoilée, ou décochez celle-ci.', es: 'Usa como referencia un fotograma con más estrellas o desmarca este.', pt: 'Use como referência um quadro com mais estrelas ou desmarque este.', it: 'Usa come riferimento un fotogramma con più stelle o deseleziona questo.'),
      AlignFailure.tooFewStars => tr(
          zh: '延长曝光、提高 ISO,或换一张星点更多的照片作参考帧。',
          en: 'Expose longer, raise the ISO, or pick a frame with more stars as the reference.', zht: '拍久一點、調高 ISO，或挑星點更多的那張當參考幀。', ja: '露出を長くするか ISO を上げるか、星の多いフレームを基準にしてください。', ko: '노출을 늘리거나 ISO를 높이거나 별이 많은 프레임을 기준으로 고르세요.', de: 'Länger belichten, ISO erhöhen oder ein sternreicheres Bild als Referenz wählen.', fr: 'Posez plus longtemps, montez l’ISO ou prenez une image plus étoilée comme référence.', es: 'Expón más, sube el ISO o elige un fotograma con más estrellas como referencia.', pt: 'Exponha por mais tempo, suba o ISO ou escolha um quadro com mais estrelas como referência.', it: 'Esponi più a lungo, alza gli ISO o scegli come riferimento un fotogramma con più stelle.'),
      AlignFailure.tooBright => tr(
          zh: '避开路灯与月亮,或缩短曝光。',
          en: 'Keep street lights and the moon out of frame, or shorten the exposure.', zht: '讓路燈與月亮避開畫面，或縮短曝光。', ja: '街灯や月を画面に入れないか、露出を短くしてください。', ko: '가로등과 달을 화면 밖에 두거나 노출을 줄이세요.', de: 'Straßenlaternen und Mond aus dem Bild lassen oder kürzer belichten.', fr: 'Évitez lampadaires et lune dans le cadre, ou raccourcissez la pose.', es: 'Deja las farolas y la luna fuera del encuadre o acorta la exposición.', pt: 'Deixe postes e a lua fora do quadro ou encurte a exposição.', it: 'Lascia lampioni e luna fuori dall’inquadratura o accorcia l’esposizione.'),
      AlignFailure.noMatch => tr(
          zh: '这帧可能拍的是别的方向,或者中间隔得太久。',
          en: 'This frame may point somewhere else, or too much time passed since the reference.', zht: '這張可能拍到別處，或離參考幀隔了太久。', ja: 'このフレームは別の方向を向いているか、基準から時間が空きすぎています。', ko: '이 프레임은 다른 곳을 향했거나 기준과 시간이 너무 벌어졌을 수 있습니다.', de: 'Dieses Bild zeigt vielleicht woandershin, oder seit der Referenz ist zu viel Zeit vergangen.', fr: 'Cette image vise peut-être ailleurs, ou trop de temps s’est écoulé depuis la référence.', es: 'Este fotograma quizá apunta a otra zona o pasó demasiado tiempo desde la referencia.', pt: 'Este quadro pode apontar para outro lugar ou passou tempo demais desde a referência.', it: 'Questo fotogramma forse punta altrove, o è passato troppo tempo dal riferimento.'),
      AlignFailure.highResidual => tr(
          zh: '把手机架稳一点,或把这帧勾掉再叠一次。',
          en: 'Steady the phone, or untick this frame and stack again.', zht: '把手機架穩，或取消勾選這張再疊一次。', ja: 'スマホを固定するか、このフレームを外して重ね直してください。', ko: '휴대폰을 고정하거나 이 프레임을 빼고 다시 합성하세요.', de: 'Telefon stabilisieren oder dieses Bild abwählen und neu stapeln.', fr: 'Stabilisez le téléphone, ou décochez cette image et réempilez.', es: 'Estabiliza el teléfono o desmarca este fotograma y vuelve a apilar.', pt: 'Estabilize o celular ou desmarque este quadro e empilhe de novo.', it: 'Stabilizza il telefono o deseleziona questo fotogramma e reimpila.'),
      AlignFailure.decodeFailed =>
        tr(zh: '换一张导出格式正常的照片。', en: 'Try a photo saved in a normal format.', zht: '改用一般格式儲存的照片試試。', ja: '一般的な形式で保存した写真をお試しください。', ko: '일반 형식으로 저장한 사진으로 해 보세요.', de: 'Versuche ein Foto in einem üblichen Format.', fr: 'Essayez une photo enregistrée dans un format courant.', es: 'Prueba con una foto guardada en un formato normal.', pt: 'Tente uma foto salva em formato comum.', it: 'Prova con una foto salvata in un formato normale.'),
      AlignFailure.blurry => tr(
          zh: '叠进去只会把成片糊掉;若整组都这样,换这帧作参考帧。',
          en: 'Stacking it would only smear the result; if the whole burst looks like this, make it the reference.', zht: '疊進去只會讓結果變糊；如果整組都是這樣，就把它設為參考幀。', ja: '重ねても結果がぼやけるだけです。全体がこうなら、これを基準にしてください。', ko: '합성하면 결과만 흐려집니다. 전체가 이렇다면 이 프레임을 기준으로 하세요.', de: 'Mitstapeln würde das Ergebnis nur verschmieren; sieht die ganze Serie so aus, mach es zur Referenz.', fr: 'L’empiler ne ferait que flouter le résultat ; si toute la rafale est ainsi, prenez-la comme référence.', es: 'Apilarlo solo emborronaría el resultado; si toda la ráfaga es así, úsalo como referencia.', pt: 'Empilhar só borraria o resultado; se toda a sequência estiver assim, use-o como referência.', it: 'Impilarlo sfocherebbe solo il risultato; se tutta la raffica è così, usalo come riferimento.'),
    };

/// Localise a whole-run failure.
String runFailureText(RunFailure f, String? detail) => switch (f) {
      RunFailure.referenceUnreadable => tr(
          zh: '参考帧读不出来,请换一张作参考帧。',
          en: 'The reference frame could not be read — pick another one.', zht: '參考幀無法讀取——請換一張。', ja: '基準フレームを読み込めません。別の 1 枚を選んでください。', ko: '기준 프레임을 읽을 수 없습니다. 다른 프레임을 고르세요.', de: 'Das Referenzbild ließ sich nicht lesen – wähle ein anderes.', fr: 'La référence est illisible – choisissez-en une autre.', es: 'No se pudo leer la referencia; elige otra.', pt: 'Não foi possível ler a referência; escolha outra.', it: 'Impossibile leggere il riferimento: scegline un altro.'),
      RunFailure.referenceTooLarge => tr(
          zh: '参考帧的像素太多,这台设备处理不了。关掉相机的最高像素模式,或先把照片缩小后再叠。',
          en: 'The reference frame has too many pixels for this device. Turn off the camera\'s highest-megapixel mode, or shrink the photos first.', zht: '參考幀像素太多，這台裝置處理不了。關掉相機的最高畫素模式，或先把照片縮小。', ja: '基準フレームの画素数が多すぎて、この端末では処理できません。最高画素モードをオフにするか、先に縮小してください。', ko: '기준 프레임 픽셀이 너무 많아 이 기기에서 처리할 수 없습니다. 최고 화소 모드를 끄거나 먼저 줄이세요.', de: 'Das Referenzbild hat zu viele Pixel für dieses Gerät. Schalte den Höchstauflösungsmodus aus oder verkleinere die Fotos zuerst.', fr: 'La référence a trop de pixels pour cet appareil. Désactivez le mode haute définition maximale ou réduisez d’abord les photos.', es: 'La referencia tiene demasiados píxeles para este dispositivo. Desactiva la máxima resolución o reduce antes las fotos.', pt: 'A referência tem pixels demais para este aparelho. Desligue a resolução máxima ou reduza as fotos antes.', it: 'Il riferimento ha troppi pixel per questo dispositivo. Disattiva la massima risoluzione o riduci prima le foto.'),
      RunFailure.referenceTooFewStars => tr(
          zh: '参考帧上检出的星点太少,叠加无从对齐。请换一张星点更多的照片作参考帧。',
          en: 'Too few stars on the reference frame to align anything. Pick a frame with more stars as the reference.', zht: '參考幀上的星點太少，無法對齊。請挑星點更多的那張當參考幀。', ja: '基準フレームの星が少なすぎて合わせられません。星の多いフレームを基準にしてください。', ko: '기준 프레임에 별이 너무 적어 정렬할 수 없습니다. 별이 많은 프레임을 기준으로 고르세요.', de: 'Auf dem Referenzbild sind zu wenige Sterne zum Ausrichten. Wähle ein sternreicheres Bild als Referenz.', fr: 'Trop peu d’étoiles sur la référence pour aligner. Choisissez une image plus étoilée.', es: 'La referencia tiene muy pocas estrellas para alinear. Elige un fotograma con más estrellas.', pt: 'A referência tem poucas estrelas para alinhar. Escolha um quadro com mais estrelas.', it: 'Troppo poche stelle nel riferimento per allineare. Scegli un fotogramma con più stelle.'),
      RunFailure.referenceTooBright => tr(
          zh: '参考帧太亮,分不出星点。请避开路灯和月亮,或换一张更暗的照片作参考帧。',
          en: 'The reference frame is too bright to find stars. Avoid street lights and the moon, or choose a darker frame.', zht: '參考幀過亮，找不到星點。避開路燈與月亮，或換一張更暗的。', ja: '基準フレームが明るすぎて星が見つかりません。街灯や月を避けるか、暗いフレームを選んでください。', ko: '기준 프레임이 너무 밝아 별을 찾을 수 없습니다. 가로등과 달을 피하거나 더 어두운 프레임을 고르세요.', de: 'Das Referenzbild ist zu hell, um Sterne zu finden. Laternen und Mond meiden oder ein dunkleres Bild wählen.', fr: 'La référence est trop claire pour trouver des étoiles. Évitez lampadaires et lune, ou choisissez une image plus sombre.', es: 'La referencia es demasiado clara para hallar estrellas. Evita farolas y luna o elige una más oscura.', pt: 'A referência está clara demais para achar estrelas. Evite postes e a lua ou escolha uma mais escura.', it: 'Il riferimento è troppo chiaro per trovare stelle. Evita lampioni e luna o scegline uno più scuro.'),
      // Worded for both paths: in star-trail mode nothing is aligned by
      // design, and the frames that dropped out did so on decode or size.
      RunFailure.notEnoughAligned => tr(
          zh: '能用上的照片不足 2 张,没有可叠加的内容。看看下面每一帧的原因。',
          en: 'Fewer than two frames could be used, so there is nothing to stack. The per-frame reasons are below.', zht: '能用的照片不到 2 張，沒有東西可疊。每一張的原因列在下面。', ja: '使えるフレームが 2 枚未満のため、重ねられません。理由は下に 1 枚ずつ示します。', ko: '쓸 수 있는 프레임이 2장 미만이라 합성할 수 없습니다. 각 이유는 아래에 있습니다.', de: 'Weniger als zwei Bilder waren verwendbar, es gibt nichts zu stapeln. Die Gründe stehen unten.', fr: 'Moins de deux images utilisables : rien à empiler. Les raisons sont ci-dessous.', es: 'Menos de dos fotogramas eran utilizables, así que no hay nada que apilar. Los motivos están abajo.', pt: 'Menos de dois quadros puderam ser usados, então não há o que empilhar. Os motivos estão abaixo.', it: 'Meno di due fotogrammi utilizzabili: niente da impilare. I motivi sono sotto.'),
      RunFailure.diskFull => '${tr(zh: '存储空间不足,叠加中断。清理一些空间,或改用半分辨率再试。', en: 'Out of storage — the stack stopped. Free some space, or switch to half resolution.', zht: '儲存空間不足——疊加已停止。請清出空間，或改用半解析度。', ja: '空き容量がなく、合成を止めました。容量を空けるか、半分の解像度にしてください。', ko: '저장 공간이 부족해 합성을 멈췄습니다. 공간을 비우거나 절반 해상도로 바꾸세요.', de: 'Kein Speicher mehr – der Stapel wurde gestoppt. Platz schaffen oder halbe Auflösung wählen.', fr: 'Stockage plein – l’empilement s’est arrêté. Libérez de l’espace ou passez en demi-résolution.', es: 'Sin espacio: la pila se detuvo. Libera espacio o usa media resolución.', pt: 'Sem espaço: a pilha parou. Libere espaço ou use meia resolução.', it: 'Spazio esaurito: l’impilamento si è fermato. Libera spazio o passa a metà risoluzione.')}'
          '${detail == null || detail.isEmpty ? '' : '\n$detail'}',
      RunFailure.calibrationUnreadable => tr(
          zh: '校准帧一张都读不出来,叠加没有开始。请换一组暗场/平场照片,或先把校准关掉再叠。',
          en: 'None of the calibration frames could be read, so nothing was stacked. Pick another set of dark/flat shots, or turn calibration off.', zht: '校正幀全部讀不出來，所以沒有疊加。換一組暗場/平場，或關掉校正。', ja: '補正用画像を 1 枚も読めなかったため、合成していません。別のダーク/フラットを選ぶか、補正をオフにしてください。', ko: '보정 프레임을 하나도 읽지 못해 합성하지 않았습니다. 다른 다크/플랫을 고르거나 보정을 끄세요.', de: 'Keines der Kalibrierbilder war lesbar, daher wurde nichts gestapelt. Wähle andere Darks/Flats oder schalte die Kalibrierung aus.', fr: 'Aucune image de calibrage n’était lisible : rien n’a été empilé. Choisissez d’autres darks/flats ou désactivez le calibrage.', es: 'No se pudo leer ningún fotograma de calibración, así que no se apiló nada. Elige otros darks/flats o desactiva la calibración.', pt: 'Nenhum quadro de calibração pôde ser lido, então nada foi empilhado. Escolha outros darks/flats ou desligue a calibração.', it: 'Nessun fotogramma di calibrazione era leggibile: non è stato impilato nulla. Scegli altri dark/flat o disattiva la calibrazione.'),
      RunFailure.calibrationMismatch => tr(
          zh: '校准帧的画幅和这组照片不一致 —— 暗场和平场必须用同一台相机、同一个画幅比例拍。',
          en: 'The calibration frames are a different pixel size than this stack. Darks and flats must come from the same camera at the same aspect ratio.', zht: '校正幀的尺寸和這一疊不同。暗場與平場必須來自同一台相機、同樣的畫面比例。', ja: '補正用画像のサイズがこのセットと違います。ダークとフラットは同じカメラ・同じ縦横比で撮ってください。', ko: '보정 프레임 크기가 이번 합성과 다릅니다. 다크와 플랫은 같은 카메라, 같은 화면비여야 합니다.', de: 'Die Kalibrierbilder haben eine andere Pixelgröße als dieser Stapel. Darks und Flats müssen von derselben Kamera im selben Seitenverhältnis stammen.', fr: 'Les images de calibrage n’ont pas la même taille que cette pile. Darks et flats doivent venir du même appareil, au même format.', es: 'Los fotogramas de calibración tienen otro tamaño. Darks y flats deben venir de la misma cámara con la misma proporción.', pt: 'Os quadros de calibração têm outro tamanho. Darks e flats precisam vir da mesma câmera, com a mesma proporção.', it: 'I fotogrammi di calibrazione hanno un’altra dimensione. Dark e flat devono venire dalla stessa fotocamera con lo stesso formato.'),
      RunFailure.calibrationFlatTooDark => tr(
          zh: '平场帧几乎是全黑的,不能拿来做除法。平场要对着均匀的亮面拍(晨昏天空或白墙),不是盖着镜头盖拍。',
          en: 'The flat frames are almost black, so dividing by them is meaningless. Shoot flats against an evenly lit surface — twilight sky or a white wall — not with the lens cap on.', zht: '平場幾乎全黑，拿它來除沒有意義。請對著均勻的亮面（黃昏天空或白牆）拍平場，不要蓋著鏡頭蓋拍。', ja: 'フラットがほぼ真っ黒なので、割り算の意味がありません。夕方の空や白い壁など均一に明るい面で撮り、レンズキャップは外してください。', ko: '플랫이 거의 검어서 나누는 의미가 없습니다. 해 질 녘 하늘이나 흰 벽 같은 고르게 밝은 면을 찍고, 렌즈 캡은 빼세요.', de: 'Die Flats sind fast schwarz, Teilen durch sie ist sinnlos. Nimm Flats gegen eine gleichmäßig helle Fläche auf – Dämmerungshimmel oder weiße Wand –, nicht mit Objektivdeckel.', fr: 'Les flats sont presque noirs : diviser par eux n’a pas de sens. Prenez-les face à une surface uniforme – ciel crépusculaire ou mur blanc –, pas avec le bouchon.', es: 'Los flats son casi negros, así que dividir por ellos no tiene sentido. Tómalos ante una superficie iluminada por igual, como el cielo al atardecer o una pared blanca, sin tapa.', pt: 'Os flats estão quase pretos, então dividir por eles não faz sentido. Fotografe uma superfície iluminada por igual, como céu ao entardecer ou parede branca, sem a tampa.', it: 'I flat sono quasi neri: dividere per loro non ha senso. Riprendili contro una superficie uniforme, cielo al crepuscolo o muro bianco, senza tappo.'),
      RunFailure.unknown =>
        '${tr(zh: '叠加失败', en: 'Stacking failed', zht: '疊加失敗', ja: '合成に失敗しました', ko: '합성 실패', de: 'Stapeln fehlgeschlagen', fr: 'Échec de l’empilement', es: 'Falló el apilado', pt: 'O empilhamento falhou', it: 'Impilamento non riuscito')}${detail == null || detail.isEmpty ? '' : ': $detail'}',
    };

String stackModeLabel(StackMode m) => switch (m) {
      StackMode.mean => tr(zh: '平均叠加', en: 'Mean', zht: '平均疊加', ja: '平均', ko: '평균', de: 'Mittelwert', fr: 'Moyenne', es: 'Media', pt: 'Média', it: 'Media'),
      StackMode.median => tr(zh: '中值叠加', en: 'Median', zht: '中值疊加', ja: '中央値', ko: '중앙값', de: 'Median', fr: 'Médiane', es: 'Mediana', pt: 'Mediana', it: 'Mediana'),
      StackMode.kappaSigma => tr(zh: 'κ-σ 剪切', en: 'Kappa-sigma', zht: 'κ-σ 剪裁', ja: 'κ-σ クリップ', ko: 'κ-σ 클리핑', de: 'Kappa-Sigma', fr: 'Kappa-sigma', es: 'Kappa-sigma', pt: 'Kappa-sigma', it: 'Kappa-sigma'),
      StackMode.max => tr(zh: '星轨(最大值)', en: 'Star trails', zht: '星軌（最大值）', ja: '星の軌跡', ko: '별 궤적', de: 'Strichspuren', fr: 'Filés d’étoiles', es: 'Trazas estelares', pt: 'Rastros de estrelas', it: 'Scie stellari'),
    };

/// The sentence under the mode chips: what this mode does, and what it costs.
String stackModeBlurb(StackMode m) => switch (m) {
      StackMode.mean => tr(
          zh: '平均:同样张数下降噪最多,但飞机和卫星会留下淡淡的痕迹。',
          en: 'Mean: the most noise reduction for a given number of frames, but aircraft and satellites leave a faint trace.', zht: '平均：同樣張數下降噪最多，但飛機和衛星會留下淡淡的痕跡。', ja: '平均:同じ枚数で最もノイズが減りますが、飛行機や衛星はうっすら残ります。', ko: '평균: 같은 장수에서 노이즈가 가장 줄지만 비행기·위성 흔적이 옅게 남습니다.', de: 'Mittelwert: die stärkste Rauschminderung je Bildanzahl, aber Flugzeuge und Satelliten hinterlassen eine schwache Spur.', fr: 'Moyenne : la plus forte réduction du bruit pour un nombre d’images donné, mais avions et satellites laissent une trace légère.', es: 'Media: la mayor reducción de ruido para un número de fotogramas, pero aviones y satélites dejan un rastro tenue.', pt: 'Média: a maior redução de ruído para um número de quadros, mas aviões e satélites deixam um rastro leve.', it: 'Media: la massima riduzione del rumore a parità di fotogrammi, ma aerei e satelliti lasciano una traccia leggera.'),
      StackMode.median => tr(
          zh: '中值:自动去掉只出现在少数帧里的东西,降噪略少一点。',
          en: 'Median: drops anything that only a few frames saw, at slightly less noise reduction.', zht: '中值：丟掉只有少數幀看到的東西，降噪略少一點。', ja: '中央値:少数のフレームにしかないものを除きます。ノイズ低減はやや控えめ。', ko: '중앙값: 몇 프레임에만 보인 것을 지우며 노이즈 감소는 조금 덜합니다.', de: 'Median: verwirft, was nur wenige Bilder zeigen, bei etwas geringerer Rauschminderung.', fr: 'Médiane : supprime ce que peu d’images ont vu, avec un peu moins de réduction du bruit.', es: 'Mediana: elimina lo que solo vieron unos pocos fotogramas, con algo menos de reducción de ruido.', pt: 'Mediana: remove o que só poucos quadros viram, com um pouco menos de redução de ruído.', it: 'Mediana: toglie ciò che solo pochi fotogrammi hanno visto, con un po’ meno riduzione del rumore.'),
      StackMode.kappaSigma => tr(
          zh: 'κ-σ 剪切:先算出这一像素的均值与标准差,把偏离超过 ${kKappa.toStringAsFixed(0)}σ 的值扔掉再平均,最多重复 $kKappaIterations 轮。既去掉飞机卫星,又保住大部分平均叠加的降噪 —— 八张以上效果最好。',
          en: 'Kappa-sigma: takes each pixel\'s mean and standard deviation, throws away anything more than ${kKappa.toStringAsFixed(0)}σ off it and averages the rest, up to $kKappaIterations times. Removes aircraft and satellites while keeping most of mean\'s noise reduction — best from about eight frames up.', zht: 'κ-σ：取每個像素的平均與標準差，丟掉偏離超過 ${kKappa.toStringAsFixed(0)}σ 的值再平均，最多 $kKappaIterations 輪。去掉飛機衛星，同時保留大部分平均的降噪——八張以上效果最好。', ja: 'κ-σ:画素ごとの平均と標準偏差を求め、${kKappa.toStringAsFixed(0)}σ を超えて外れた値を除いて平均します(最大 $kKappaIterations 回)。飛行機や衛星を消しつつ平均に近いノイズ低減を保ちます。8 枚以上がおすすめ。', ko: 'κ-σ: 픽셀마다 평균과 표준편차를 구해 ${kKappa.toStringAsFixed(0)}σ 넘게 벗어난 값을 버리고 평균합니다(최대 $kKappaIterations회). 비행기·위성을 지우면서 평균의 노이즈 감소를 대부분 지킵니다. 8장 이상에서 가장 좋습니다.', de: 'Kappa-Sigma: bildet für jedes Pixel Mittelwert und Standardabweichung, verwirft alles, was mehr als ${kKappa.toStringAsFixed(0)}σ abweicht, und mittelt den Rest – bis zu $kKappaIterations-mal. Entfernt Flugzeuge und Satelliten und behält fast die ganze Rauschminderung – am besten ab etwa acht Bildern.', fr: 'Kappa-sigma : calcule la moyenne et l’écart-type de chaque pixel, écarte ce qui s’en éloigne de plus de ${kKappa.toStringAsFixed(0)}σ et moyenne le reste, jusqu’à $kKappaIterations fois. Supprime avions et satellites en gardant l’essentiel de la réduction du bruit – idéal à partir de huit images.', es: 'Kappa-sigma: calcula la media y la desviación típica de cada píxel, descarta lo que se aleje más de ${kKappa.toStringAsFixed(0)}σ y promedia el resto, hasta $kKappaIterations veces. Quita aviones y satélites y conserva casi toda la reducción de ruido; mejor desde unos ocho fotogramas.', pt: 'Kappa-sigma: calcula a média e o desvio-padrão de cada pixel, descarta o que se afasta mais de ${kKappa.toStringAsFixed(0)}σ e faz a média do resto, até $kKappaIterations vezes. Remove aviões e satélites mantendo quase toda a redução de ruído; melhor a partir de uns oito quadros.', it: 'Kappa-sigma: calcola media e deviazione standard di ogni pixel, scarta ciò che se ne allontana oltre ${kKappa.toStringAsFixed(0)}σ e media il resto, fino a $kKappaIterations volte. Toglie aerei e satelliti conservando quasi tutta la riduzione del rumore: meglio da circa otto fotogrammi.'),
      StackMode.max => tr(
          zh: '星轨:取每个像素最亮的一次,而且不做星点对齐 —— 地景不动,星星拉成弧线。需要固定机位的连拍,张数越多弧线越长。',
          en: 'Star trails: keeps the brightest value each pixel ever had, and skips star alignment — the ground stays put and the stars draw arcs. Needs a burst from a fixed position; the more frames, the longer the arc.', zht: '星軌：保留每個像素出現過的最亮值，並且不做星點對齊——地景不動，星星拉成弧線。需要固定機位的連拍；張數越多，弧越長。', ja: '星の軌跡:画素ごとに最も明るい値を残し、星の位置合わせはしません。地上は止まり、星が弧を描きます。固定した位置からの連写が必要で、枚数が多いほど弧が長くなります。', ko: '별 궤적: 픽셀마다 가장 밝았던 값을 남기고 별 정렬은 하지 않습니다. 땅은 그대로, 별은 호를 그립니다. 고정한 위치에서의 연사가 필요하며 장수가 많을수록 호가 길어집니다.', de: 'Strichspuren: behält für jedes Pixel den hellsten Wert und richtet nicht nach Sternen aus – der Vordergrund bleibt stehen, die Sterne ziehen Bögen. Braucht eine Serie vom Stativ; je mehr Bilder, desto länger der Bogen.', fr: 'Filés d’étoiles : garde la valeur la plus claire de chaque pixel et n’aligne pas sur les étoiles – le sol reste fixe et les étoiles tracent des arcs. Il faut une rafale depuis une position fixe ; plus d’images, plus d’arc.', es: 'Trazas estelares: conserva el valor más brillante de cada píxel y no alinea las estrellas; el suelo queda fijo y las estrellas trazan arcos. Necesita una ráfaga desde una posición fija; cuantos más fotogramas, más largo el arco.', pt: 'Rastros de estrelas: mantém o valor mais claro de cada pixel e não alinha as estrelas; o chão fica parado e as estrelas desenham arcos. Precisa de uma sequência de posição fixa; quanto mais quadros, maior o arco.', it: 'Scie stellari: tiene il valore più chiaro di ogni pixel e non allinea le stelle; il paesaggio resta fermo e le stelle disegnano archi. Serve una raffica da posizione fissa; più fotogrammi, arco più lungo.'),
    };

String workScaleLabel(WorkScale s) => switch (s) {
      WorkScale.full => tr(zh: '全分辨率', en: 'Full resolution', zht: '全解析度', ja: 'フル解像度', ko: '전체 해상도', de: 'Volle Auflösung', fr: 'Pleine résolution', es: 'Resolución completa', pt: 'Resolução total', it: 'Risoluzione piena'),
      WorkScale.half => tr(zh: '半分辨率', en: 'Half resolution', zht: '半解析度', ja: '半分の解像度', ko: '절반 해상도', de: 'Halbe Auflösung', fr: 'Demi-résolution', es: 'Media resolución', pt: 'Meia resolução', it: 'Metà risoluzione'),
    };

/// A titled tonal card holding one group of content.
class SectionCard extends StatelessWidget {
  const SectionCard({super.key, required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  // 2026-12 observatory-log layout: a condensed section heading over flat
  // controls, no card.
  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(title, style: display(24, FontWeight.w600, color: c.ink))),
          ?trailing,
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

/// Square-ish status tag (radius 2) on a soft tint.
class DsTag extends StatelessWidget {
  const DsTag(this.label, {super.key, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final fg = color ?? c.accent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: color == null ? c.soft : fg.withValues(alpha: .14), borderRadius: BorderRadius.circular(DsRadius.control)),
      child: Text(label, style: sys(11, FontWeight.w600, color: fg)),
    );
  }
}

/// Per-frame residual bars: height = RMS residual (px), accent = used,
/// grey = dropped, faint = still pending. Real data from the run.
class ResidualBars extends StatelessWidget {
  const ResidualBars({super.key, required this.reports, required this.total, this.height = 64});
  final List<FrameReport> reports;
  final int total;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    final n = math.max(total, reports.length);
    final vals = [for (final r in reports) r.ok && !r.unaligned ? math.max(r.rmsPixels, .04) : .35];
    final max = vals.fold<double>(.1, (a, b) => b > a ? b : a);
    final used = reports.where((r) => r.ok).length;
    final dropped = reports.where((r) => !r.ok).length;
    final pending = n - reports.length;
    final small = sys(10, FontWeight.w400, color: c.muted, tabular: true);
    return Semantics(
      label: tr(zh: '逐帧残差:$used 张可用,$dropped 张丢弃', en: 'Per-frame residuals: $used used, $dropped dropped', zht: '逐幀殘差：$used 張可用，$dropped 張丟棄', ja: 'フレームごとの残差:使用 $used、除外 $dropped', ko: '프레임별 잔차: 사용 $used, 제외 $dropped', de: 'Restfehler je Bild: $used genutzt, $dropped verworfen', fr: 'Résidus par image : $used utilisées, $dropped écartées', es: 'Residuos por fotograma: $used usados, $dropped descartados', pt: 'Resíduos por quadro: $used usados, $dropped descartados', it: 'Residui per fotogramma: $used usati, $dropped scartati'),
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: height,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Center(
                    child: AnimatedContainer(
                      duration: animMs(context, 180),
                      width: n > 16 ? 6 : 16,
                      height: i < reports.length ? (vals[i] / max * (height - 6)).clamp(4.0, height) : height * .35,
                      color: i >= reports.length
                          ? c.line
                          : reports[i].ok
                              ? c.accent
                              : c.muted,
                    ),
                  ),
                ),
            ]),
          ),
          Container(height: 1, color: c.line),
          const SizedBox(height: 4),
          if (n <= 16)
            Row(children: [
              for (var i = 0; i < n; i++) Expanded(child: Center(child: Text((i + 1).toString().padLeft(2, '0'), style: small))),
            ]),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(
                tr(
                  zh: '可用 $used · 丢弃 $dropped${pending > 0 ? ' · 待处理 $pending' : ''}',
                  en: '$used aligned · $dropped dropped${pending > 0 ? ' · $pending pending' : ''}', zht: '可用 $used · 丟棄 $dropped${pending > 0 ? ' · 待處理 $pending' : ''}', ja: '使用 $used · 除外 $dropped${pending > 0 ? ' · 待機 $pending' : ''}', ko: '사용 $used · 제외 $dropped${pending > 0 ? ' · 대기 $pending' : ''}', de: '$used ausgerichtet · $dropped verworfen${pending > 0 ? ' · $pending offen' : ''}', fr: '$used alignées · $dropped écartées${pending > 0 ? ' · $pending en attente' : ''}', es: '$used alineados · $dropped descartados${pending > 0 ? ' · $pending pendientes' : ''}', pt: '$used alinhados · $dropped descartados${pending > 0 ? ' · $pending pendentes' : ''}', it: '$used allineati · $dropped scartati${pending > 0 ? ' · $pending in attesa' : ''}',
                ),
                style: small,
              ),
            ),
            Text(tr(zh: 'RMS 残差 · 像素', en: 'RMS residual · px', zht: 'RMS 殘差 · 像素', ja: 'RMS 残差 · px', ko: 'RMS 잔차 · px', de: 'RMS-Restfehler · px', fr: 'Résidu RMS · px', es: 'Residuo RMS · px', pt: 'Resíduo RMS · px', it: 'Residuo RMS · px'), style: small),
          ]),
        ]),
      ),
    );
  }
}

/// A small file thumbnail, decoded at thumbnail size to keep memory low.
class FrameThumb extends StatelessWidget {
  const FrameThumb({super.key, required this.path, this.size = 56, this.radius = 2});
  final String path;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: size,
        height: size,
        color: cs.surfaceContainerHighest,
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          cacheWidth: (size * dpr).round(),
          gaplessPlayback: true,
          errorBuilder: (_, _, _) =>
              Icon(Icons.broken_image_outlined, color: cs.onSurfaceVariant),
        ),
      ),
    );
  }
}

/// Colour for a per-frame quality score, legible on the ambient surface.
Color scoreColor(BuildContext context, int score) {
  final c = AstroColors.of(context);
  if (score >= 75) return c.ok;
  if (score >= 45) return c.warn;
  return c.bad;
}

/// A compact status tag (kept name: used across the frame screens).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, this.label, this.child, required this.color, this.icon})
      : assert(label != null || child != null);
  final String? label;

  /// Replaces [label] — for a counting number ([CountUpText]) inside the tag.
  final Widget? child;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final style = sys(11, FontWeight.w600, color: color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(DsRadius.control),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: color), const SizedBox(width: 4)],
        if (child != null) DefaultTextStyle.merge(style: style, child: child!) else Text(label!, style: style),
      ]),
    );
  }
}

/// Motion helpers. Every animation in the app goes through [animMs] so the
/// system "reduce motion" switch turns the lot off at once.
Duration animMs(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : Duration(milliseconds: ms);

/// Press feedback for the primary buttons: the child scales to 0.96 while a
/// pointer is down (150 ms, standard easing) and springs back on release.
/// Uses a [Listener], not a gesture, so it never competes with the button's
/// own tap recogniser.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child, this.enabled = true});
  final Widget child;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: animMs(context, 150),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// A number that rolls from its previous value to the new one instead of
/// jumping: star counts, scores, percentages. Formats through [format] (an
/// integer by default) and takes any [Text] styling via [style].
class CountUpText extends StatelessWidget {
  const CountUpText(
    this.value, {
    super.key,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.decimals = 0,
    this.ms = 600,
    this.textAlign,
  });
  final num value;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final int decimals;
  final int ms;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: animMs(context, ms),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(
        '$prefix${decimals == 0 ? v.round().toString() : v.toStringAsFixed(decimals)}$suffix',
        style: style,
        textAlign: textAlign,
      ),
    );
  }
}

/// Fade + rise entrance for list items, staggered by [index]. Cheap enough
/// for a whole report page; the stagger is capped so item 30 does not wait
/// three seconds to show up.
class RiseIn extends StatelessWidget {
  const RiseIn({super.key, required this.child, this.index = 0});
  final Widget child;
  final int index;

  @override
  Widget build(BuildContext context) {
    final delay = math.min(index, 8) * 45;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: animMs(context, 260 + delay),
      curve: Interval(delay / (260 + delay), 1, curve: Curves.easeOutCubic),
      child: child,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 10), child: child),
      ),
    );
  }
}

/// Snackbar helper that never stacks.
void showNotice(BuildContext context, String msg, {SnackBarAction? action}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(
        SnackBar(content: Text(msg), action: action, duration: const Duration(seconds: 6)));
}

/// Turn a packed RGB buffer into a paintable image without going through an
/// encoder — the tone sliders repaint on every drag.
Future<ui.Image> rgbToUiImage(Uint8List rgb, int width, int height) {
  final rgba = Uint8List(width * height * 4);
  var s = 0;
  var d = 0;
  while (s < rgb.length) {
    rgba[d++] = rgb[s++];
    rgba[d++] = rgb[s++];
    rgba[d++] = rgb[s++];
    rgba[d++] = 255;
  }
  final completer = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, width, height, ui.PixelFormat.rgba8888, completer.complete);
  return completer.future;
}
