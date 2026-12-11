# 本机 frugalRGB 配置

技嘉 B850M AORUS ELITE WIFI6E ICE（RGB Fusion 2.0，IT5711）加两条 ENE AUDA0 DDR5 内存，用 frugalRGB 替代 OpenRGB。2026-12-12 起使用 v0.6.0 官方发布包。

frugalRGB 不常驻：每次锁屏、解锁、登录时由计划任务跑一次命令行，大约 1 秒后退出。没有后台服务，也就没有 OpenRGB 那种双实例抢端口、服务卡死的问题。

## 文件

| 文件 | 作用 |
| --- | --- |
| `install.ps1` | 一键安装，可重复运行，需要管理员 |
| `frugal-run.ps1` | 计划任务调用的包装脚本：用互斥锁让命令一条接一条执行，30 秒没结束就强制结束，写日志 |
| `frugalrgb_presets.json` | 预设。`on`：主板和风扇 `#FAC59B`，两条内存 `#C8FFFF` |

## 安装

前提：装好 [PawnIO](https://pawnio.eu/)，读写内存灯要用到它。

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

在管理员 PowerShell 里运行。它会：

1. 把 `frugalRGB.exe` 放到 `%USERPROFILE%\apps\frugalRGB`。如果还没有，就下载固定版本的发布包，并校验 SHA256。
2. 把预设复制到 `%USERPROFILE%\.frugalrgb_presets.json`。
3. 停用 OpenRGB：服务设为禁用，原来的锁屏任务停用，启动项移走。不卸载。
4. 注册三个以最高权限运行的计划任务：

   | 任务 | 触发 | 动作 |
   | --- | --- | --- |
   | `frugalRGB Lock Off` | 锁屏 | `frugalRGB off` |
   | `frugalRGB Unlock On` | 解锁 | `frugalRGB apply on` |
   | `frugalRGB Logon On` | 登录 | `frugalRGB apply on` |

5. 套用 `on`。

日志在 `%USERPROFILE%\apps\frugalRGB\frugal-run.log`。

## 改颜色

1. 先退出 frugalRGB 界面，再以管理员身份打开 `frugalRGB.exe`。不用管理员权限的话看不到内存。
2. 调好颜色后，存成名为 `on` 的预设，然后关掉界面。界面开着时会和计划任务抢设备。
3. 把 `%USERPROFILE%\.frugalrgb_presets.json` 复制到这里，提交。

预设键名的格式是“设备名|分区名”，颜色写成 `[R, G, B]`。

不要用 Save to Hardware。在部分 ENE 固件上它会把内存灯控卡死，只能重新插拔内存条恢复。

## 同步上游

```powershell
git fetch upstream
git merge upstream/main
```

`my-setup/` 是这个 fork 单独加的目录，和上游的文件不冲突。

## 不支持的设备

frugalRGB 不支持罗技 G915。键盘颜色用 G HUB 调好，存进键盘的板载内存。
