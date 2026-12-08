import 'package:flutter/material.dart';

import '../../core/l10n.dart';
import '../store.dart';
import 'ds_tokens.dart';
import 'ds_widgets.dart';
import 'format.dart';
import 'home_screen.dart';
import 'paywall_screen.dart';

/// Every stored night the user can see, grouped by month. Free users see the
/// latest three; older nights are not pretended to exist behind a lock.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.store});
  final AutoSnoreStore store;

  @override
  Widget build(BuildContext context) {
    final c = DsColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: DsTopBar(title: tr(zh: '全部夜晚', en: 'Your nights')),
      body: SafeArea(
        top: false,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final nights = store.visibleSessions;
            final children = <Widget>[
              Row(children: [
                Expanded(child: Text(tr(zh: '一晚一晚。', en: 'Night by night.'), style: display(30, FontWeight.w600, height: 36, color: c.ink))),
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: store.pro ? null : () => showPaywall(context, store),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(color: c.soft, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      store.pro
                          ? tr(zh: 'Pro · 完整历史', en: 'Pro · full history')
                          : tr(zh: '免费 · 最近 ${AutoSnoreStore.freeSessionLimit} 晚', en: 'Free · last ${AutoSnoreStore.freeSessionLimit} nights'),
                      style: sys(12, FontWeight.w600, color: c.accent),
                    ),
                  ),
                ),
              ]),
            ];
            String? month;
            for (final s in nights) {
              final m = monthLine(s.startMs);
              if (m != month) {
                month = m;
                children.add(Padding(
                  padding: const EdgeInsets.only(top: 20, bottom: 2),
                  child: Text(m, style: sys(13, FontWeight.w400, color: c.muted)),
                ));
              }
              children.add(NightRow(session: s, onTap: () => openReport(context, store, s)));
            }
            if (nights.isEmpty) {
              children.add(Padding(
                padding: const EdgeInsets.only(top: 28),
                child: Text(tr(zh: '还没有记录。今晚开始第一夜。', en: 'No nights yet. Start your first one tonight.'), style: DsText.body(c).copyWith(color: c.muted)),
              ));
            }
            children
              ..add(const SizedBox(height: 24))
              ..add(DsNote(
                text: store.pro
                    ? tr(zh: '打开某一晚可以看完整时间线和事件列表。报告底部可以删除这一晚。', en: 'Open a night for its complete timeline and event list. Delete is at the end of each report.')
                    : store.hiddenSessionCount > 0
                        ? tr(
                            zh: '免费版显示最近 ${AutoSnoreStore.freeSessionLimit} 晚。另外 ${store.hiddenSessionCount} 晚仍在本机,Pro 可以全部查看。',
                            en: 'Free shows the latest ${AutoSnoreStore.freeSessionLimit} nights. ${store.hiddenSessionCount} older ${store.hiddenSessionCount == 1 ? 'night is' : 'nights are'} still on this device; Pro shows them all.',
                          )
                        : tr(
                            zh: '免费版显示最近 ${AutoSnoreStore.freeSessionLimit} 晚。Pro 显示本机保存的全部历史。',
                            en: 'Free shows the latest ${AutoSnoreStore.freeSessionLimit} nights. Pro shows every night kept on this device.',
                          ),
              ));
            return ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 32), children: children);
          },
        ),
      ),
    );
  }
}
