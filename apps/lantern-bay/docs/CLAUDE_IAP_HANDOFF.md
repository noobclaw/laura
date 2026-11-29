# Claude 内购接入边界

用户当前分工：Codex 提供游戏入口与接口、先交付 iOS 内测包；Claude 负责实际支付。当前版本 0.4.3，payments_enabled=false，不接入 StoreKit，不注册正式商品、不发放付费权益。

## 已留入口

- 港湾首页右下「商店」；外观页面也可进商店。
- 商店三张展示卡、三档打赏按钮、恢复购买、返回和设置。打赏奖励图案为预览，不代表已拥有。
- `code/harbor_screen.gd` 的 `purchase_requested(product_id)`、`restore_requested`，由 `bay_view.gd` 接到 `commerce_gateway.gd`。
- 在 SDK 返回有效商品和本地化价格以前，购买按钮一直禁用。禁止用美区建议价当作玩家实际价格。

## 商品与内容

| 游戏内 ID | Apple 商品 ID | 类型 | 奖励 |
|---|---|---|---|
| tip_small | com.laura.lanternbay.tip.small | consumable | tip_lantern |
| tip_medium | com.laura.lanternbay.tip.medium | consumable | tip_seagull |
| tip_large | com.laura.lanternbay.tip.large | consumable | tip_sailboat |
| garden_theme | com.laura.lanternbay.theme.garden | non_consumable | 完整花园主题；content_ready=false |
| isles_chapter | com.laura.lanternbay.chapter.isles | non_consumable | 后续章节；content_ready=false |

素材路径：`assets/expansion/<reward>.png`。免费日常奖励是 deco_flag/deco_planter/deco_bench/deco_chime，不能与打赏奖励混用。现有 shell/compass 牌背继续免费。

## 稳定接口

`CommerceGateway` 保留 `catalog()`、`purchase(id)`、`restore_purchases()`，新增 `load_products()`，并定义以下异步信号：

- products_loaded(products:Array)
- purchase_succeeded(product_id:String, transaction:Dictionary)
- purchase_failed(product_id:String, reason:String)
- purchase_cancelled(product_id:String)
- purchase_pending(product_id:String)
- restored(result:Dictionary)

当前本地适配器只返回 not_configured/unknown_product，不发 success，不发权益。它不会因为修改配置开关就自动变为能收费。

每个商品记录包含 available、localized_price、type、role、content_ready、platform_ids。原生商品拉取完成后触发 products_loaded；需要 Claude 将商店刷新接入此信号，保持中途刷新不丢失当前牌局。

## Claude 需要实现

1. 先证明选用的 StoreKit 2 插件可在固定 Godot 4.4.1 的签名 IPA 中归档、链接和运行，再接业务。保持 iOS/Web/Mac 不支持时安全降级。
2. 商品按 App Store Connect 的实际响应显示本地化价格；只开放内容和发放均已就绪的商品。付费协议、银行、税务由账号持有人完成。
3. 仅消费已验证交易。独立、带版本的交易/权益账本，交易 ID 去重；先原子持久化再 finishTransaction，重启处理 unfinished。免费牌背偏好不当成付费权益。
4. 实现成功、取消、待批准、失败、离线、恢复、重复回调、退款撤销的 UI 与测试。消耗型打赏不承诺跨设备恢复；非消耗型必须恢复。
5. 购买小物的实际数量、拥有状态与港湾展示由付费账本驱动；当前预览不自动给物品。
6. 真机 TestFlight 沙盒验证后再打开 payments_enabled。填写 qa/IOS-DELIVERY 的 iap_plugin/iap_sandbox_test 实际状态，禁止用桩测试代替真实购买。

不要修改 40 关牌序、计分、首胜星数和每章 2/3/5 建造花费。新文案保持十语，重新裁切随包字体并运行完整验收。
