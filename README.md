# server-ti-jian

给新手用的一键服务器体检脚本。**默认只读**，不加 `--fix` 不会改动服务器任何东西；加了 `--fix` 也只做三件事：配防火墙、配 fail2ban、打系统补丁。

## 在哪拿

| 用途 | 地址 |
| --- | --- |
| 下载（主，永远最新） | https://xinghai0.top/app/server-ti-jian.sh |
| 完整文档（主） | https://xinghai0.top/app/server-ti-jian.md |
| 哈希清单（主） | https://xinghai0.top/app/SHA256SUMS |
| 完整文档（本仓库镜像） | [server-ti-jian.md](server-ti-jian.md) |
| 哈希清单（本仓库镜像） | [SHA256SUMS](SHA256SUMS) |
| 只剩这个仓库时怎么恢复 `/app/` | [RESTORE.md](RESTORE.md) |
| 许可 | [MIT](LICENSE) |

**主源是 `xinghai0.top`，本仓库是镜像。** 两边内容一致，但镜像可能比主源晚一步；拿文件优先主源，核对哈希用 `SHA256SUMS`。

## 当前版本

- 版本：`1.3.9`（2026-12-23）
- 大小：`95382` 字节、`2109` 行
- SHA256：`18093b4eac44c81315112a9bb7c9fa5d8002594c5ce8cceaafbe65aac0e954d4`

下载完先核一次，别只看大小：

```bash
curl -fsSLO https://xinghai0.top/app/server-ti-jian.sh
curl -fsSLO https://xinghai0.top/app/SHA256SUMS
sha256sum -c <(grep '  server-ti-jian\.sh$' SHA256SUMS)
```

看到 `server-ti-jian.sh: OK` 再往下用。

## 用法

```bash
bash server-ti-jian.sh --help      # 看它到底查什么、改什么
bash server-ti-jian.sh             # 只读体检
bash server-ti-jian.sh --fix       # 修复，每一项都要手动输 y 才动
```

修复模式**不允许管道执行**，必须先把文件落盘再跑；每一项改动前会单独问一次，输 `y` 才动手，直接回车就是取消。

## 它不做什么

不处理 SSH 连不上、网站打不开、内存爆、Docker 起不来，也不检测和修改 SSH 配置。判断逻辑、适用范围、每版的改动记录，全在 [server-ti-jian.md](server-ti-jian.md) 里，先读再跑。

## 许可

MIT，见 [LICENSE](LICENSE)。版权归 `xinghai0 (xinghai0.top · 不止代码)`。
