# 貓躲狗找房间服

在仓库根目录使用 Node.js 24 启动。服务端没有 npm 依赖，无需安装项目根目录的采集工具。保留仓库根目录的 ESM 配置和 web/package.json 的 CommonJS 配置。

```sh
node game/cats/server/server.js --host 0.0.0.0 --port 18769
```

默认监听 0.0.0.0，端口优先级为 --port、PORT、18769。--web 指向客户端静态目录，默认使用同级 web。规则始终来自随服务发布的 web/src/core/rules.js 和 web/data/rules.json。大厅仅存在于内存，重启会清空所有房间。

## 256btc.com

将域名解析至服务器，在 /opt/laura 放置本仓库的根 package.json、game/cats/server 和 game/cats/web。保证服务账号可读，Node 24 可执行文件在 /usr/bin/node。配置下方 Nginx 和证书后，手动启动可用以下命令。

```sh
cd /opt/laura && node game/cats/server/server.js --host 127.0.0.1
```

生产环境可改用 /etc/systemd/system/cats-room.service，避免同时启动两份。先创建非特权系统用户 cats 并按实际安装位置修改 ExecStart。

```ini
[Unit]
Description=Cats Hide Dogs Seek
After=network.target

[Service]
Type=simple
User=cats
WorkingDirectory=/opt/laura
Environment=PORT=18769
ExecStart=/usr/bin/node /opt/laura/game/cats/server/server.js --host 127.0.0.1
Restart=on-failure
RestartSec=3
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=strict
ProtectHome=yes

[Install]
WantedBy=multi-user.target
```

以下完整站点配置放在 Nginx 的 http 上下文中，例如 /etc/nginx/conf.d/cats.conf。先准备 256btc.com 的有效 TLS 证书和私钥，替换实际路径。公网只需开放 TCP 80 和 443。

```nginx
map $http_upgrade $cats_connection {
    default upgrade;
    '' close;
}
upstream cats_room {
    server 127.0.0.1:18769;
}
server {
    listen 80;
    server_name 256btc.com;
    return 301 https://256btc.com$request_uri;
}
server {
    listen 443 ssl;
    server_name 256btc.com;
    ssl_certificate /etc/letsencrypt/live/256btc.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/256btc.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;

    location = /ws {
        proxy_pass http://cats_room;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $cats_connection;
        proxy_set_header X-Forwarded-Proto https;
        proxy_buffering off;
        proxy_read_timeout 75s;
        proxy_send_timeout 75s;
    }
    location / {
        proxy_pass http://cats_room;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-Proto https;
    }
}
```

在部署机上启用并检查服务。

```sh
sudo systemctl daemon-reload
sudo systemctl enable --now cats-room
sudo nginx -t && sudo systemctl reload nginx
curl -fsS http://127.0.0.1:18769/healthz
curl -fsS https://256btc.com/healthz
curl -fsS https://256btc.com/api/rooms
```

健康响应示例为 {"ok":true,"rooms":0,"players":0}。公开房间接口返回数组。网页默认连接同源 /ws，HTTPS 页面使用 WSS。桌面与 file 页面默认连接 wss://256btc.com/ws。可在「尋找房間」修改并保存，HTTPS 页面请使用安全连接。仅在打开联机功能时联网。

## 同一局域网

1. 桌面房主选「建立房間」和「局域網開房」。房主进程监听全部 IPv4 接口，TCP 18769 已被占用则递增端口。只在可信局域网开放游戏端口。关闭桌面房主会结束内嵌服务。
2. 其他桌面玩家进入「尋找房間 → 局域網房間」。公开房间每 700 毫秒发出 UDP 18770 广播，扫描记录约 3.2 秒过期。私密房间不广播。访客网络或热点可能隔离设备，发现受阻时直接分享大厅中的完整网址和五位房号。
3. 浏览器在同一网络打开 http://房主IPv4:端口/ 后输入房号。网页端「局域網開房」复用正在访问的 HTTP 服务。仅打开本地文件不能启动房主。浏览器需支持 WebGL2，完整操作需要键鼠，手机可直接加载和加入。无桌面端时也可以在局域网内用本页第一条命令启动。
4. 大厅站上地垫报名，房主开始或全员准备后抽选。H 换体型，F 绘画，绘画时 V 切换阴影，其他时候 V 切换麦克风，B 静音耳机，T 聊天，1 口哨，Q/X 放置与收回分身，Y 投票，G 点赞。对答案也可点结果表中的赞。单机保留 B 换体型。
5. 近距离语音通过房间连接交换 SDP / ICE，音频由浏览器点对点传输。默认不依赖外部 STUN / TURN，部分跨网或严格 NAT 环境可能无法建立语音。普通 LAN HTTP 页面通常不能采集麦克风，使用桌面端、HTTPS 或文字聊天。

## 同步与边界

服务端每 60 ms 同步一帧，负责分队、计时、角色状态、冷却、弹药、判定和计分。使用米制房间隔墙、门洞与简化角色包围体，客户端三角网格射线可额外缩短遮挡距离。移动、姿势与家具遮挡仍有客户端输入，适用于好友房。房号用于邀请，私密房间不会列出，未提供账户鉴权或公网抗滥用服务。生产部署需按实际并发和带宽设置入口限制。

/ws 使用 UTF-8 JSON，接受文本或二进制帧，单条上限 12 MiB。常规消息不超过 128 KiB。躲藏时按接收人过滤实体、分身、笔触和快照，双重模式备战仅发送本人。笔触按批发送，PNG 快照覆盖两层 1024² 图集。对局中短暂断线保留 10 秒重连席位，返回大厅或重启进程会清除旧局数据。

## 本地验收

测试需要 Node 24、Playwright、Chrome 和 Electron 33.2.0。可用 NODE_PATH 指向已有的 Playwright 安装，CHROME_PATH 与 ELECTRON_PATH 可指定二进制。先同步桌面副本。验收时 TCP 18769 需空闲，脚本会占用该端口验证内嵌房主顺延。测试目录参数可省略以使用任务单证据目录。

```sh
node game/cats/desktop/copy-web.js
node game/cats/web/tests/core.test.js
node game/cats/web/tools/multiplayer.js /tmp/cats-evidence
```
