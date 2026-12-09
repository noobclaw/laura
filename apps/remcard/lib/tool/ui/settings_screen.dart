import 'package:flutter/material.dart';
import 'package:in_app_review/in_app_review.dart';

import '../../core/branding.dart';
import '../../core/l10n.dart';
import '../../core/purchase.dart';
import '../fsrs.dart';
import '../store.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';
import 'rc_tokens.dart';
import 'rc_widgets.dart';

/// Settings in the redesign order: Pro card → Language → Privacy policy →
/// app controls (target retention, how SRS works, import) → Rate this app →
/// Restore purchases → About.
class RcSettingsScreen extends StatelessWidget {
  const RcSettingsScreen({super.key, required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    Widget row(String t, String? s, IconData icon, VoidCallback onTap) =>
        RcRow(title: t, subtitle: s, onTap: onTap, trailing: Icon(icon, size: 20, color: c.muted));
    return Scaffold(
      backgroundColor: c.bg,
      appBar: RcTopBar(title: tr(zh: '设置', en: 'Settings', zht: '設定', ja: '設定', ko: '설정', de: 'Einstellungen', fr: 'Réglages', es: 'Ajustes', pt: 'Ajustes', it: 'Impostazioni')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: Listenable.merge([store, AppLanguage.override]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            children: [
              _ProCard(store: store),
              const SizedBox(height: 10),
              row(tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'), AppLanguage.label(AppLanguage.override.value), Icons.language,
                  () => pickLanguage(context)),
              row(tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), tr(zh: '数据只在本机', en: 'Your data stays on this device', zht: '資料只留在本機', ja: 'データはこの端末の中だけ', ko: '데이터는 이 기기에만 남습니다', de: 'Deine Daten bleiben auf diesem Gerät', fr: 'Vos données restent sur cet appareil', es: 'Tus datos se quedan en este dispositivo', pt: 'Seus dados ficam neste aparelho', it: 'I tuoi dati restano su questo dispositivo'),
                  Icons.lock_outline, () => openTextPage(context, tr(zh: '隐私政策', en: 'Privacy policy', zht: '隱私權政策', ja: 'プライバシーポリシー', ko: '개인정보 처리방침', de: 'Datenschutz', fr: 'Confidentialité', es: 'Privacidad', pt: 'Privacidade', it: 'Privacy'), Branding.privacyPolicy)),
              _RetentionRow(store: store),
              row(tr(zh: '间隔重复原理', en: 'How spaced repetition works', zht: '間隔重複的原理', ja: '間隔反復のしくみ', ko: '간격 반복의 원리', de: 'So funktioniert verteiltes Lernen', fr: 'Comment marche la répétition espacée', es: 'Cómo funciona la repetición espaciada', pt: 'Como funciona a repetição espaçada', it: 'Come funziona la ripetizione dilazionata'), tr(zh: '下次复习是怎么排的', en: 'How your next review is chosen', zht: '下次複習是怎麼排的', ja: '次の復習日の決まり方', ko: '다음 복습일이 정해지는 방식', de: 'Wie die nächste Wiederholung geplant wird', fr: 'Comment la prochaine révision est choisie', es: 'Cómo se elige el próximo repaso', pt: 'Como a próxima revisão é escolhida', it: 'Come viene scelto il prossimo ripasso'),
                  Icons.chevron_right, () => openTextPage(context, tr(zh: '间隔重复原理', en: 'How spaced repetition works', zht: '間隔重複的原理', ja: '間隔反復のしくみ', ko: '간격 반복의 원리', de: 'So funktioniert verteiltes Lernen', fr: 'Comment marche la répétition espacée', es: 'Cómo funciona la repetición espaciada', pt: 'Como funciona a repetição espaçada', it: 'Come funziona la ripetizione dilazionata'), srsExplainText())),
              row(tr(zh: '导入牌组文件', en: 'Import a deck file', zht: '匯入牌組檔案', ja: 'デッキファイルを読み込む', ko: '덱 파일 가져오기', de: 'Stapeldatei importieren', fr: 'Importer un fichier de paquet', es: 'Importar archivo de mazo', pt: 'Importar arquivo de baralho', it: 'Importa file di mazzo'), 'CSV / TSV / Anki .apkg', Icons.chevron_right,
                  () => openImport(context, store)),
              row(tr(zh: '给我们评分', en: 'Rate this app', zht: '為這個 App 評分', ja: 'このアプリを評価', ko: '앱 평가하기', de: 'App bewerten', fr: 'Noter l’app', es: 'Valorar la app', pt: 'Avaliar o app', it: 'Valuta l’app'), null, Icons.star_outline,
                  () => InAppReview.instance.openStoreListing(appStoreId: Branding.appStoreId)),
              row(tr(zh: '恢复购买', en: 'Restore purchases', zht: '恢復購買', ja: '購入を復元', ko: '구매 복원', de: 'Käufe wiederherstellen', fr: 'Restaurer les achats', es: 'Restaurar compras', pt: 'Restaurar compras', it: 'Ripristina acquisti'), null, Icons.restore, () => PurchaseService.instance.restore()),
              row(tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Info'), '${Branding.appName} · ${tr(zh: '版本', en: 'Version', zht: '版本', ja: 'バージョン', ko: '버전', de: 'Version', fr: 'Version', es: 'Versión', pt: 'Versão', it: 'Versione')} ${Branding.version}',
                  Icons.info_outline, () => openTextPage(context, tr(zh: '关于', en: 'About', zht: '關於', ja: 'このアプリについて', ko: '정보', de: 'Über', fr: 'À propos', es: 'Acerca de', pt: 'Sobre', it: 'Info'), Branding.aboutText)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard({required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(RcRadius.card),
        border: Border.all(color: c.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Remcard Pro', style: RcText.item(c))),
          if (!store.pro)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(RcRadius.control)),
              child: ProPriceText(fallback: r'$4.99', style: sys(12, FontWeight.w600, color: c.accent)),
            ),
        ]),
        const SizedBox(height: 6),
        Text(
          store.pro
              ? tr(zh: '已解锁：牌组不限数量。谢谢支持。', en: 'Unlocked: unlimited decks. Thank you.', zht: '已解鎖:牌組不限數量。謝謝支持。', ja: '解除済み:デッキ数は無制限です。ありがとうございます。', ko: '잠금 해제됨: 덱 개수 무제한. 감사합니다.', de: 'Freigeschaltet: unbegrenzt viele Stapel. Danke!', fr: 'Débloqué : paquets illimités. Merci.', es: 'Desbloqueado: mazos ilimitados. Gracias.', pt: 'Desbloqueado: baralhos ilimitados. Obrigado.', it: 'Sbloccato: mazzi illimitati. Grazie.')
              : tr(zh: '牌组不限数量，卡片一直不限。', en: 'Unlimited decks. Unlimited cards are always free.', zht: '牌組不限數量。卡片一直都不限。', ja: 'デッキ数が無制限に。カードはずっと無制限です。', ko: '덱 개수 무제한. 카드는 언제나 무제한입니다.', de: 'Unbegrenzt viele Stapel. Karten sind immer unbegrenzt.', fr: 'Paquets illimités. Les cartes sont toujours illimitées.', es: 'Mazos ilimitados. Las tarjetas siempre son ilimitadas.', pt: 'Baralhos ilimitados. Cartões são sempre ilimitados.', it: 'Mazzi illimitati. Le carte sono sempre illimitate.'),
          style: RcText.small(c).copyWith(fontSize: 14),
        ),
        if (!store.pro) RcLink(label: tr(zh: '了解 Pro', en: 'Explore Pro', zht: '了解 Pro', ja: 'Pro について', ko: 'Pro 알아보기', de: 'Pro ansehen', fr: 'Découvrir Pro', es: 'Ver Pro', pt: 'Conhecer o Pro', it: 'Scopri Pro'), icon: Icons.chevron_right, onPressed: () => showPaywall(context)),
        if (store.pro) const SizedBox(height: 6),
      ]),
    );
  }
}

/// Inline target-retention slider (FSRS 80–95 %), with what it trades.
class _RetentionRow extends StatelessWidget {
  const _RetentionRow({required this.store});

  final RemcardStore store;

  @override
  Widget build(BuildContext context) {
    final c = RcColors.of(context);
    final v = store.desiredRetention;
    return Container(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(tr(zh: '目标记忆保持率', en: 'Target retention', zht: '目標記憶保持率', ja: '目標保持率', ko: '목표 기억률', de: 'Ziel-Behaltensrate', fr: 'Rétention visée', es: 'Retención objetivo', pt: 'Retenção desejada', it: 'Ritenzione obiettivo'), style: sys(16, FontWeight.w600, color: c.ink))),
          Text('${(v * 100).round()}%', style: nunito(22, FontWeight.w700, color: c.accent, tabular: true)),
        ]),
        Slider(
          value: v,
          min: Fsrs.minRetention,
          max: Fsrs.maxRetention,
          divisions: ((Fsrs.maxRetention - Fsrs.minRetention) * 100).round(),
          label: '${(v * 100).round()}%',
          onChanged: store.previewRetention,
          onChangeEnd: store.setDesiredRetention,
        ),
        Row(children: [
          Expanded(child: Text(tr(zh: '${(Fsrs.minRetention * 100).round()}% · 复习更少', en: '${(Fsrs.minRetention * 100).round()}% · fewer reviews', zht: '${(Fsrs.minRetention * 100).round()}% · 複習更少', ja: '${(Fsrs.minRetention * 100).round()}% · 復習が少ない', ko: '${(Fsrs.minRetention * 100).round()}% · 복습 적게', de: '${(Fsrs.minRetention * 100).round()} % · weniger Wiederholungen', fr: '${(Fsrs.minRetention * 100).round()} % · moins de révisions', es: '${(Fsrs.minRetention * 100).round()} % · menos repasos', pt: '${(Fsrs.minRetention * 100).round()}% · menos revisões', it: '${(Fsrs.minRetention * 100).round()}% · meno ripassi'), style: RcText.caption(c))),
          Text(tr(zh: '${(Fsrs.maxRetention * 100).round()}% · 记得更牢', en: '${(Fsrs.maxRetention * 100).round()}% · stronger recall', zht: '${(Fsrs.maxRetention * 100).round()}% · 記得更牢', ja: '${(Fsrs.maxRetention * 100).round()}% · しっかり記憶', ko: '${(Fsrs.maxRetention * 100).round()}% · 더 단단한 기억', de: '${(Fsrs.maxRetention * 100).round()} % · festeres Wissen', fr: '${(Fsrs.maxRetention * 100).round()} % · mémoire plus solide', es: '${(Fsrs.maxRetention * 100).round()} % · recuerdo más firme', pt: '${(Fsrs.maxRetention * 100).round()}% · memória mais firme', it: '${(Fsrs.maxRetention * 100).round()}% · ricordo più solido'), style: RcText.caption(c)),
        ]),
      ]),
    );
  }
}

/// Follow the system language, or pin one; rebuilds the app at once.
Future<void> pickLanguage(BuildContext context) async {
  const system = '_system';
  final current = AppLanguage.override.value;
  final chosen = await rcSheet<String>(
    context,
    title: tr(zh: '语言', en: 'Language', zht: '語言', ja: '言語', ko: '언어', de: 'Sprache', fr: 'Langue', es: 'Idioma', pt: 'Idioma', it: 'Lingua'),
    builder: (ctx) => Column(children: [
      for (final code in <String?>[null, ...AppLanguage.choices])
        RcRow(
          title: AppLanguage.label(code),
          trailing: code == current ? Icon(Icons.check, color: RcColors.of(ctx).accent) : null,
          onTap: () => Navigator.pop(ctx, code ?? system),
        ),
    ]),
  );
  if (chosen == null) return;
  await AppLanguage.set(chosen == system ? null : chosen);
}

String srsExplainText() => tr(
      zh: '''
Remcard 用 FSRS 算法安排复习——Anki 也已内置采用的开源间隔重复算法。

它给每张卡片记两个数:「稳定度」(记忆还能撑多少天)和「难度」(这张卡有多难记)。每次复习后,算法按你给的评价更新这两个数,再算出记忆刚好要降到目标保持率(默认 90%)的那一天,把卡片排在那天。

复习一张卡片后,你会给出 4 档评价:
• 重来 — 没记住,本轮稍后再问一次;稳定度大幅回落,过几天再来。
• 困难 — 勉强想起,间隔小幅增加,难度上调。
• 良好 — 顺利答对,间隔按正常节奏拉长。
• 简单 — 秒答,间隔拉得更长,难度下调。

和传统的 SM-2 相比,FSRS 会考虑你复习时离「要忘记」还有多远:拖了几天才复习却仍然记得,间隔会拉得更长;提前复习则增长有限。在公开的复习数据上,达到同样的记忆效果,FSRS 需要的复习次数比 SM-2 少 20–30%。

在设置里可以调「目标记忆保持率」(80%–95%):调低复习更少,调高记得更牢。

全部计算都在这台手机上完成,不联网。
''',
      en: '''
Remcard schedules reviews with FSRS, the open-source spaced-repetition algorithm built into Anki as well.

It tracks two numbers per card: stability (how many days the memory will hold) and difficulty (how hard the card is to keep). After each review the algorithm updates both from your grade, works out the day your recall would drop to the target retention (90% by default), and schedules the card for that day.

After reviewing a card, you grade it on four levels:
• Again — you forgot; it comes back later this session, stability falls sharply and it returns within days.
• Hard — barely recalled; the interval grows a little and difficulty goes up.
• Good — recalled correctly; the interval grows at the normal pace.
• Easy — instant recall; the interval grows more and difficulty goes down.

Unlike classic SM-2, FSRS accounts for how close you were to forgetting: recall a card days late and its interval grows more; review early and it grows less. On public review data FSRS reaches the same memory with 20–30% fewer reviews than SM-2.

Target retention (80–95%) is adjustable in Settings: lower means fewer reviews, higher means stronger memory.

Every calculation happens on this phone, offline.
''',
      zht: 'Remcard 用 FSRS 安排複習——這是 Anki 也內建採用的開源間隔重複演算法。\n\n它幫每張卡片記兩個數字:「穩定度」(記憶還能維持幾天)和「難度」(這張卡有多難記)。每次複習後,演算法依你的評分更新這兩個數字,算出記憶剛好降到目標保持率(預設 90%)的那一天,把卡片排在那天。\n\n複習一張卡片後,你會給出 4 級評分:\n• 重來:沒記住,本輪稍後再問一次;穩定度大幅下降,幾天內會再出現。\n• 困難:勉強想起,間隔小幅增加,難度上調。\n• 良好:順利答對,間隔照正常步調拉長。\n• 簡單:秒答,間隔拉得更長,難度下調。\n\n和傳統的 SM-2 相比,FSRS 會考慮你複習時離「快要忘記」還有多遠:晚了幾天才複習卻仍記得,間隔會拉得更長;提早複習則增加有限。在公開的複習資料上,達到同樣的記憶效果,FSRS 需要的複習次數比 SM-2 少 20–30%。\n\n目標保持率(80–95%)可在設定中調整:調低複習較少,調高記得更牢。\n\n所有計算都在這支手機上離線完成。',
      ja: 'Remcard は FSRS で復習を組み立てます。Anki にも組み込まれているオープンソースの間隔反復アルゴリズムです。\n\nカードごとに「安定度」(記憶が何日もつか)と「難易度」(どれだけ覚えにくいか)の2つの数値を記録します。復習するたびに評価をもとに両方を更新し、記憶が目標保持率(初期値 90%)まで下がる日を計算して、その日にカードを出します。\n\nカードを復習したら、4段階で評価します:\n• もう一度:忘れていた。このセッション内でもう一度出題され、安定度が大きく下がり、数日以内に戻ってきます。\n• 難しい:なんとか思い出せた。間隔は少しだけ伸び、難易度が上がります。\n• 正解:正しく思い出せた。間隔は通常のペースで伸びます。\n• 簡単:すぐ思い出せた。間隔は大きく伸び、難易度が下がります。\n\n従来の SM-2 と違い、FSRS は忘れかけていた度合いを考慮します。数日遅れても思い出せたカードは間隔が大きく伸び、早めに復習すると伸びは小さくなります。公開されている復習データでは、FSRS は SM-2 より 20〜30% 少ない復習回数で同じ記憶を保てます。\n\n目標保持率(80〜95%)は設定で変更できます。低いほど復習が少なく、高いほど記憶が強くなります。\n\n計算はすべてこのスマホ上でオフラインで行われます。',
      ko: 'Remcard는 FSRS로 복습 일정을 정합니다. Anki에도 내장된 오픈소스 간격 반복 알고리즘입니다.\n\n카드마다 두 가지 수치를 기록합니다. 안정도(기억이 며칠 유지되는지)와 난이도(카드를 기억하기 얼마나 어려운지)입니다. 복습할 때마다 평가에 따라 두 값을 갱신하고, 기억이 목표 기억률(기본 90%)까지 떨어질 날을 계산해 그날로 카드를 배정합니다.\n\n카드를 복습한 뒤 네 단계로 평가합니다.\n• 다시: 잊어버림. 이번 세션 안에 다시 나오고, 안정도가 크게 떨어져 며칠 안에 돌아옵니다.\n• 어려움: 겨우 떠올림. 간격이 조금 늘고 난이도가 올라갑니다.\n• 알맞음: 제대로 떠올림. 간격이 보통 속도로 늘어납니다.\n• 쉬움: 바로 떠올림. 간격이 더 늘고 난이도가 내려갑니다.\n\n기존 SM-2와 달리 FSRS는 얼마나 잊어버리기 직전이었는지를 반영합니다. 며칠 늦게 복습했는데도 기억하면 간격이 더 늘고, 일찍 복습하면 덜 늡니다. 공개된 복습 데이터에서 FSRS는 SM-2보다 20–30% 적은 복습으로 같은 기억 수준에 도달합니다.\n\n목표 기억률(80–95%)은 설정에서 바꿀 수 있습니다. 낮추면 복습이 줄고, 높이면 기억이 더 단단해집니다.\n\n모든 계산은 이 휴대폰에서 오프라인으로 이루어집니다.',
      de: 'Remcard plant Wiederholungen mit FSRS, dem quelloffenen Algorithmus für verteiltes Lernen, den auch Anki eingebaut hat.\n\nEr führt pro Karte zwei Werte: Stabilität (wie viele Tage die Erinnerung hält) und Schwierigkeit (wie schwer die Karte zu behalten ist). Nach jeder Wiederholung passt der Algorithmus beide an deine Bewertung an, berechnet den Tag, an dem deine Erinnerung auf die Ziel-Behaltensrate (standardmäßig 90 %) fällt, und plant die Karte für diesen Tag.\n\nNach jeder Karte bewertest du in vier Stufen:\n• Nochmal – vergessen; sie kommt in dieser Runde noch einmal, die Stabilität fällt stark und sie kehrt innerhalb weniger Tage zurück.\n• Schwer – knapp gewusst; der Abstand wächst etwas, die Schwierigkeit steigt.\n• Gut – richtig gewusst; der Abstand wächst im normalen Tempo.\n• Einfach – sofort gewusst; der Abstand wächst stärker, die Schwierigkeit sinkt.\n\nAnders als das klassische SM-2 berücksichtigt FSRS, wie knapp du vor dem Vergessen warst: Weißt du eine Karte Tage zu spät noch, wächst der Abstand stärker; wiederholst du früh, wächst er weniger. In öffentlichen Lerndaten erreicht FSRS dasselbe Wissen mit 20–30 % weniger Wiederholungen als SM-2.\n\nDie Ziel-Behaltensrate (80–95 %) lässt sich in den Einstellungen ändern: niedriger heißt weniger Wiederholungen, höher heißt festeres Wissen.\n\nAlle Berechnungen laufen offline auf diesem Handy.',
      fr: 'Remcard planifie les révisions avec FSRS, l’algorithme open source de répétition espacée qu’Anki intègre aussi.\n\nIl suit deux valeurs par carte : la stabilité (combien de jours le souvenir tiendra) et la difficulté (à quel point la carte est dure à retenir). Après chaque révision, l’algorithme les met à jour d’après votre note, calcule le jour où votre rappel tomberait à la rétention visée (90 % par défaut) et programme la carte ce jour-là.\n\nAprès chaque carte, vous la notez sur quatre niveaux :\n• À revoir — oubliée ; elle revient plus tard dans la session, sa stabilité chute et elle revient sous quelques jours.\n• Difficile — retrouvée de justesse ; l’intervalle augmente un peu et la difficulté monte.\n• Correct — bien retrouvée ; l’intervalle augmente au rythme normal.\n• Facile — retrouvée instantanément ; l’intervalle augmente davantage et la difficulté baisse.\n\nContrairement au SM-2 classique, FSRS tient compte de votre proximité avec l’oubli : une carte retrouvée avec des jours de retard voit son intervalle grandir davantage ; révisée en avance, il grandit moins. Sur des données publiques, FSRS atteint la même mémorisation avec 20 à 30 % de révisions en moins que SM-2.\n\nLa rétention visée (80–95 %) se règle dans les Réglages : plus bas, moins de révisions ; plus haut, une mémoire plus solide.\n\nTous les calculs se font sur ce téléphone, hors ligne.',
      es: 'Remcard programa los repasos con FSRS, el algoritmo de repetición espaciada de código abierto que también incluye Anki.\n\nGuarda dos valores por tarjeta: estabilidad (cuántos días durará el recuerdo) y dificultad (cuánto cuesta retenerla). Tras cada repaso, el algoritmo los actualiza según tu respuesta, calcula el día en que tu recuerdo bajaría a la retención objetivo (90 % por defecto) y programa la tarjeta para ese día.\n\nDespués de cada tarjeta, la calificas en cuatro niveles:\n• Otra vez: la olvidaste; vuelve más tarde en esta sesión, su estabilidad cae mucho y regresa en pocos días.\n• Difícil: la recordaste a duras penas; el intervalo crece un poco y la dificultad sube.\n• Bien: la recordaste bien; el intervalo crece al ritmo normal.\n• Fácil: la recordaste al instante; el intervalo crece más y la dificultad baja.\n\nA diferencia del SM-2 clásico, FSRS tiene en cuenta lo cerca que estabas de olvidar: si recuerdas una tarjeta días tarde, su intervalo crece más; si repasas antes, crece menos. Con datos públicos de repaso, FSRS logra la misma memoria con un 20–30 % menos de repasos que SM-2.\n\nLa retención objetivo (80–95 %) se ajusta en Ajustes: más baja, menos repasos; más alta, memoria más firme.\n\nTodos los cálculos se hacen en este móvil, sin conexión.',
      pt: 'O Remcard agenda as revisões com o FSRS, o algoritmo de repetição espaçada de código aberto que o Anki também usa.\n\nEle acompanha dois números por cartão: estabilidade (quantos dias a lembrança dura) e dificuldade (quão difícil é guardar o cartão). Após cada revisão, o algoritmo atualiza os dois com base na sua nota, calcula o dia em que sua lembrança cairia para a retenção desejada (90% por padrão) e agenda o cartão para esse dia.\n\nDepois de cada cartão, você dá uma nota em quatro níveis:\n• De novo: você esqueceu; ele volta mais tarde nesta sessão, a estabilidade cai bastante e ele retorna em poucos dias.\n• Difícil: lembrou com custo; o intervalo cresce um pouco e a dificuldade sobe.\n• Bom: lembrou certo; o intervalo cresce no ritmo normal.\n• Fácil: lembrou na hora; o intervalo cresce mais e a dificuldade cai.\n\nAo contrário do SM-2 clássico, o FSRS considera quão perto você estava de esquecer: lembrar um cartão com dias de atraso faz o intervalo crescer mais; revisar antes faz crescer menos. Em dados públicos de revisão, o FSRS chega à mesma memória com 20–30% menos revisões que o SM-2.\n\nA retenção desejada (80–95%) pode ser ajustada em Ajustes: mais baixa, menos revisões; mais alta, memória mais firme.\n\nTodos os cálculos acontecem neste celular, offline.',
      it: 'Remcard pianifica i ripassi con FSRS, l’algoritmo open source di ripetizione dilazionata integrato anche in Anki.\n\nTiene due valori per ogni carta: stabilità (quanti giorni durerà il ricordo) e difficoltà (quanto è difficile ricordarla). Dopo ogni ripasso l’algoritmo li aggiorna in base al tuo voto, calcola il giorno in cui il ricordo scenderebbe alla ritenzione obiettivo (90% di default) e programma la carta per quel giorno.\n\nDopo ogni carta, la valuti su quattro livelli:\n• Ripeti: l’hai dimenticata; torna più avanti in questa sessione, la stabilità crolla e ricompare entro pochi giorni.\n• Difficile: ricordata a fatica; l’intervallo cresce poco e la difficoltà sale.\n• Bene: ricordata correttamente; l’intervallo cresce al ritmo normale.\n• Facile: ricordata subito; l’intervallo cresce di più e la difficoltà scende.\n\nA differenza del classico SM-2, FSRS considera quanto eri vicino a dimenticare: se ricordi una carta con giorni di ritardo l’intervallo cresce di più; se ripassi in anticipo cresce meno. Su dati pubblici di ripasso, FSRS ottiene la stessa memoria con il 20–30% di ripassi in meno rispetto a SM-2.\n\nLa ritenzione obiettivo (80–95%) si regola nelle Impostazioni: più bassa significa meno ripassi, più alta un ricordo più solido.\n\nTutti i calcoli avvengono su questo telefono, offline.',
    );
