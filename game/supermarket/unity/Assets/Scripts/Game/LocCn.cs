// Simplified Chinese for the TapTap build (mainland China). Used instead of the Traditional column when TapHost.Enabled.
// One line per key: key|text. A key missing here falls back to the Traditional/English text.
// Every character here must be in the bundled font: tools/souq-taptap/font_subset.py reads this file.
using System.Collections.Generic;

namespace Souq
{
    public static class LocCn
    {
        public static readonly Dictionary<string, string> X = Parse();
        static Dictionary<string, string> Parse()
        {
            var d = new Dictionary<string, string>();
            foreach (var raw in Data.Split('\n'))
            {
                var line = raw.Trim(); int bar = line.IndexOf('|'); if (bar <= 0) continue;
                d[line.Substring(0, bar)] = line.Substring(bar + 1);
            }
            return d;
        }
        const string Data = @"
produce|生鲜果蔬
bakery|面包房
butcher|肉类熟食
seafood|海鲜水产
spices|乳制品
fashion|冷冻食品
fragrance|饮料
electronics|零食
phones|粮油干货
jewellery|日化清洁
cars|美妆个护
build|建造
upgrade|升级
level|等级
max|已满级
price|售价
staff|店员
hire|招聘
speed|服务速度
train|培训
permin|/分钟
next|下一个奖励：等级
xmax|最大
checkouts|收银台
checkout|收银台
open|开设
parking|停车场
spaces|车位
marketing|宣传推广
carsmin|每分钟来车
expand|扩建
promote|推广
boosts|店长与研究
boostsNav|强化
gradeNav|店铺等级
tasks|任务
claim|领取
shop|商店
store|商店
stats|统计
settings|设置
grade|店铺等级
newstore|搬到更大的店面
profit|利润
move|搬迁
income|收入
welcome|欢迎回来！
away|你不在的时候，店铺也在赚钱
collect|领取
collect3|看视频 双倍领取
free3|领取 x2
capped|离线收益上限：
hours|小时
mins|分
secs|秒
truck|送货到了！
vip|VIP 顾客
vipd|大客户上门了
bus|旅游大巴
busd|叫来一整车顾客
qbuy|极速服务
qbuyd|店员速度加倍，持续 3 分钟
qcheck|极速结账
qcheckd|2 分钟内每笔账单收入加倍
adboost|促销活动
adboostd|30 分钟双倍利润
watch|看视频
go|开始
nothanks|不用了
close|关闭
gems|宝石
buy|获取
owned|已拥有
best|最超值
popular|热门
starter|新手礼包
starterd|300 宝石 + 4 小时收入，只能领一次
noads|免视频
noadsd|所有视频奖励直接领取
x2|双倍利润
x2d|所有销售永久翻倍
offpro|夜班经理
offprod|离线时最多可赚 12 小时
warp|时间跳跃
warpd|立刻获得这么多收入
stuck|不想等了？
needgems|宝石不够
storename|店名
rename|改名
save|保存
namenote|会显示在你的店铺招牌上
stage0|街角小店
stage1|社区超市
stage2|连锁超市
stage3|大卖场
stage4|集团旗舰店
sound|音效
music|音乐
lang|语言
on|开
off|关
served|已服务顾客
total|累计收益
shoppers|店内顾客
manager|店长
research|研究
e_profit|品质保证
e_profitd|所有利润 x2
e_walk|积极的顾客
e_walkd|顾客走路速度 +5%
e_mgrd|店员速度 +50%
e_truck|快速送货
e_truckd|货车报酬 +50%
e_cash|机器人帮手
e_cashd|收银速度 +5%
e_staff|招聘补贴
e_staffd|招聘费用 -2%
e_ccost|供应商合约
e_ccostd|收银台费用 -2%
e_ad|黄金时段
e_add|促销活动可多持续 20 分钟
e_resd|升级费用 -1.9%
t_lvl|把{0}升到 {1} 级
t_srv|在{0}服务 {1} 位顾客
t_truck|领取 {1} 辆送货车
t_park|把停车场扩建到 {1} 级
t_build|建造{0}
t_star|店铺等级达到 {1}
t_assets|累计赚到 {1}
full|收银台排满了！开一个新的或升级一下。
tut1|点一下生鲜果蔬区
tut2|点「升级」，按住不放升得更快！
tut3|货到了！点一下货车
tut4|打开停车场并扩建，吸引更多顾客
tut5|攒钱建造面包房
tutdone|开局不错！送你一份礼物
opening|盛大开业
newstoret|全新店面
title|超市模拟器
bonus|奖励
gift|礼物！
daily|每日礼物
tap|点一下区域就能升级
adleft|今天还剩 {0} 次
adstep|已看 {0}/{1} 个视频
adnone|暂时没有可看的视频
adlimit|今天的视频看完了，明天再来吧
adfail|视频没有看完，这次没有奖励
shopad|看短视频，免费拿宝石和礼包
gemsadd|看一个视频
defname|幸福超市
";
    }
}
