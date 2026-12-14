# camera-board

幽燕 Hi3516CV610（SC4336P）板上用到的程序。板子把 H.265 推到局域网里的 MediaMTX（闲置机 `192.168.0.109:8554/cam`），外面走 Tailscale `100.113.33.118`。

关键词：Hi3516CV610、SC4336P、sample_venc、RTSP、H.265、554、rtsp_push、MediaMTX、8554、dropbear、i2c、0x3221、正装、M12、2.8mm

```text
镜头 -> sample_venc 编码 H.265 -> 板内 rtsp://127.0.0.1:554/live.h265
     -> rtsp_push 原样转发（TCP）-> 电脑 MediaMTX :8554/cam -> 手机 VLC / 浏览器
```

## 当前状态（2026-12-13）

- 板子 IP **写死** `192.168.0.106`（WiFi `mirror` 2.4G）。闲置机 **写死** `192.168.0.109`。开发笔记本 DHCP `192.168.0.104`。
- 推流：`/youyan/push.conf` 里 `PUSH_URL=rtsp://publish:<推流密码>@192.168.0.109:8554/cam`。不要写成 Tailscale 的 `100.x`。
- 观看（VLC 选 RTP over RTSP / TCP）：局域网 `rtsp://view:<观看密码>@192.168.0.109:8554/cam`；外面 `rtsp://view:<观看密码>@100.113.33.118:8554/cam`。浏览器 HLS `:8888/cam`，WebRTC `:8889/cam`。
- 密码在电脑 `D:\HomeCamera\tools\mediamtx\credentials.txt`，不要写进 git。闲置机 MediaMTX：`D:\mediamtx\start.ps1`。
- 画面 2560×1440 H.265 30fps。相机已正装，开机不再翻转。
- 这台路由器 DHCP / 管理面会挂、还不回 ping。板子不再因为网关 ping 失败去要 DHCP。`rtsp_push` 先连 109，带 2MB 发送队列，队列满了整段丢到下一个关键帧，不推半截坏帧；目标卡死 3 秒就重连，避免把 `sample_venc` 挤掉。细节见 [开发记录-路由器重启推流中断.md](开发记录-路由器重启推流中断.md)。

## 访问板子

有网优先 SSH，串口留着应急。

- SSH：`ssh root@192.168.0.106`，只认密钥（本机 `~\.ssh\id_ed25519`），传文件 `scp -O`。地址变了扫 `192.168.0.0/24` 的 22 端口。
- 串口：`USB-SERIAL CH340 (COM3)`，115200 8N1，无流控，板子左侧 20 号 UART0，`root` 无密码。也可用 `python host/sercmd.py "命令"`。

不要再对板子的 `:554` 开额外拉流（ffprobe / VLC 直连板子），会把 `sample_venc` 挤掉。只从 MediaMTX `:8554/cam` 看。

## 目录

| 路径 | 作用 |
| --- | --- |
| `src/rtsp_push.c` | 板上推流。先连目标再碰本机 554；目标写不动就丢包，3 秒仍卡住才重连。 |
| `src/i2c_flip.c` | 手动翻转。写 SC4336P 寄存器 `0x3221`，倒装用 `0x60`。相机已正装，开机不再调用，出厂值 `0x00`。 |
| `board/start.sh` | 依次拉起 WiFi、编码、推流。板上路径 `/youyan/start.sh`。 |
| `board/S95camera` | 开机自启。板上路径 `/etc/init.d/S95camera`，在厂家 `S90autorun` 加载驱动之后后台执行 `start.sh`。 |
| `board/hclog.sh` | 状态记录，板上路径 `/youyan/hclog.sh`。网关不回 ping 不算故障；没地址会重配 WiFi；编码器连续不在则重启板子。 |
| `board/S50dropbear` | SSH 服务，板上路径 `/etc/init.d/S50dropbear`。只认密钥，不收密码。 |
| `board/push.conf.example` | 推流地址模板。复制成板上的 `/youyan/push.conf`，填好密码。 |
| `board/wifi_start.sh` | 板上 `/system/wifi/wifi_start.sh`。固定 `192.168.0.106`，网关不回 ping 也留着地址。 |
| `board/insmod.sh` | 板上 `/youyan/insmod.sh`，MMZ 改为 `0x44000000` 起 64M。 |
| `host/tftp_once.py` | 电脑上的一次性 TFTP 服务，给板子传文件。 |
| `host/sercmd.py` | 通过串口在板上执行一条命令。 |
| `build.sh` | WSL 里交叉编译，产物在 `out/`。 |

`sample_venc` 不在这里。它来自幽燕 SDK 的 `mpp/sample/venc`，带 RTSP 输出（`./sample_venc 0 1`）。

## 编译

WSL 里执行：

```text
./build.sh
```

工具链是 `arm-v01c02-linux-musleabi-gcc`，参数 `-mcpu=cortex-a7 -mfloat-abi=softfp -mfpu=neon-vfpv4`。路径不同时用 `CC=... ./build.sh`。

## 上板

板子和电脑在同一个局域网。电脑每传一个文件，先跑一次 `python host/tftp_once.py`，再在板上取：

```text
tftp -g -r rtsp_push -l /youyan/rtsp_push <电脑IP> 6969
tftp -g -r i2c_flip  -l /youyan/i2c_flip  <电脑IP> 6969
chmod +x /youyan/rtsp_push /youyan/i2c_flip
```

`sample_venc` 也放到 `/youyan/sample_venc`。再把 `board/start.sh` 放到 `/youyan/start.sh`，`board/S95camera` 放到 `/etc/init.d/S95camera`（都要 `chmod 755`），按模板写好 `/youyan/push.conf`。

之后插电就会自己推流，开机后大约 30 秒 MediaMTX 上就有画面。日志：

- `/tmp/start.log`：自启脚本，WiFi 拿到的地址、推流是否拉起。
- `/tmp/push.log`：出现 `pushing /live.h265 -> ...` 且后面 `fwd N` 持续增长，就是在推。
- `/tmp/vlog/venc.log`：编码程序。
- `/youyan/log/hc.log`（超过 64KB 转存为 `hc.log.1`）：每次开机一行 `=== BOOT n === last alive: <上次最后存活时间>`。
  之后每 30 秒采一次，状态有变化才写一行，没变化每 5 分钟一行心跳：
  `ip`、`wifi`（wpa 状态）、`sig`（链路质量/信号）、`gw`/`srv`（能否 ping 通网关和服务器）、`mem`、`load`、`venc`/`push`（进程是否在）、`conn`（本次开机推流连接次数）、`fwd`。
  推流日志的新行以 `push:` 开头带进来；出问题时记一行 `!! FAULT`，附上推流日志和 `dmesg` 的末尾，好转后记 `recovered`。
  联网后用 NTP 对时，对上之前时间是 1970 年，看 `up`（开机秒数）。
  BOOT 前一行状态还正常、中间没有 FAULT，说明是突然断电或复位，不是软件退出。

注意 `/tmp` 在 flash 上，不是内存盘。板上 flash 和内存都小：`hclog.sh` 把 `push.log`、`venc.log` 超过 32KB 的截到末尾 8KB，所以 `start.sh` 用追加方式打开这两个文件。调试时别把大文件留在 `/tmp`。

关掉自启：`rm /etc/init.d/S95camera`。

## SSH

板上原来没有 SSH，用的是 dropbear 2024.86，静态编译成 `/youyan/dropbearmulti`（`dropbear`、`dropbearkey`、`scp` 合一），`/usr/bin/scp` 链到它。编译参数：

```text
./configure --host=arm-v01c02-linux-musleabi --disable-zlib --disable-lastlog --disable-utmp \
  --disable-utmpx --disable-wtmp --disable-wtmpx --disable-pututline --disable-pututxline --enable-static
make PROGRAMS='dropbear dropbearkey scp' MULTI=1 STATIC=1
```

电脑公钥放进板上 `/root/.ssh/authorized_keys`（`/root` 和 `.ssh` 要 700，文件 600），之后 `ssh root@<板子IP>`。传文件用 `scp -O`，板上没有 sftp。

## 内存划分

板子总共 128MB。U-Boot 里 `mem=64m`，`/youyan/insmod.sh` 的 MMZ 从 `0x44000000` 起 64M，两处要一起改。原来是 `mem=32m`，MMZ `0x42000000` 起 96M，Linux 只剩 2MB 左右可用，推流程序跑不起来。

## 镜头 / 夜视 / 不要做的事

- 座子是 M12×0.5。换广角只换镜头（已买 8MP 2.8mm），不要买整套 GC8613 8MP 模组，`sample_venc` 对不上。
- 这块 CV610 没有 GDC，鱼眼画面没法硬件去畸变。
- 没有云台。针脚 7 是 IR-CUT（`/youyan/ircut.sh`，gpio10/11），不是红外灯。针脚 15 的 5V 带不动补光灯。要夜视另买 12V 850nm 光敏灯，不要接到板子 GPIO。
- 板上装不了 Tailscale：没有 TUN，flash/内存也不够。
- MediaMTX 以后可以拷到闲置电脑；改闲置机 IP 后再改 `/youyan/push.conf`。

## 踩过的坑

- MediaMTX 的鉴权是 Basic，401 的头是 `WWW-Authenticate: Basic realm="ipcam"`。
- 往 MediaMTX 推流，SETUP 的 `Transport` 必须带 `mode=record`，否则回 `400 Bad Request`。
- 板上 stderr 重定向到文件时，日志要走 `write()`，只用 `fprintf` 可能一直缓冲不落盘。
- `sample_venc` 异常退出后 ISP 不会释放，再启动报 `OT_MPI_ISP_MemInit failed with 0xa01c800c`，只能重启板子。不要在内存紧张时跑 `pidof` 这类扫 `/proc` 的命令，曾经把编码进程挤掉。
- 不要再对板子的 554 开额外的拉流客户端，电脑上的 ffprobe 短连接曾经把 `sample_venc` 弄退出。
- VPSS 的 `flip_en` 在在线卷绕模式下返回 `0xa007800d`，翻转只能写传感器寄存器。当前相机正装，`start.sh` 不再跑 `i2c_flip`。倒装时编码起来后再执行 `./i2c_flip 0 1`（`0x3221=0x60`），因为 `sample_venc` 启动会把该寄存器写回 `0x00`。
