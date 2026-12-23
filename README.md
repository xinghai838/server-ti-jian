# 给新手用的一键服务器体检脚本

给新手用的一键服务器体检脚本。**默认只读**，不加 `--fix` 不会改动服务器任何东西；加了 `--fix` 也只做三件事：配防火墙、配 fail2ban、打系统补丁。

## 在哪拿

**只想看文档、不想碰终端？在浏览器里直接点这个就能读：** https://github.com/xinghai838/server-ti-jian/blob/main/server-ti-jian.md —— 打开就是排版好的网页，表格和代码块都在，不用下载也不用敲命令。

主源是 `xinghai0.top`，本仓库是镜像。下面每条都给了两边，**本站打不开时用右边那列，效果一样**。

| 用途 | 本站（主，唯一真源） | 本仓库（镜像，本站打不开时用） |
| --- | --- | --- |
| 文档（在浏览器里直接看） | https://xinghai0.top/app/server-ti-jian.md | https://github.com/xinghai838/server-ti-jian/blob/main/server-ti-jian.md |
| 脚本下载 | https://xinghai0.top/app/server-ti-jian.sh | https://raw.githubusercontent.com/xinghai838/server-ti-jian/main/server-ti-jian.sh |
| 文档原文（给 curl / wget 用） | https://xinghai0.top/app/server-ti-jian.md | https://raw.githubusercontent.com/xinghai838/server-ti-jian/main/server-ti-jian.md |
| 哈希清单 | https://xinghai0.top/app/SHA256SUMS | https://raw.githubusercontent.com/xinghai838/server-ti-jian/main/SHA256SUMS |
| 许可原文 | https://xinghai0.top/app/LICENSE | https://raw.githubusercontent.com/xinghai838/server-ti-jian/main/LICENSE |
| 最近一次同步报告 | — | https://github.com/xinghai838/server-ti-jian/blob/main/.sync/report.txt |
| 只剩这个仓库时怎么恢复 `/app/` | — | https://github.com/xinghai838/server-ti-jian/blob/main/RESTORE.md |

两边内容一致，但镜像可能比本站晚一步。想确认有没有落后，看上面那行 `.sync/report.txt`，里面记了最近一次同步的时间和版本号。

**别把两边混着用**：脚本从哪边拿，`SHA256SUMS` 就从哪边拿；文档从哪边拿也一样。混着用的时候，一旦镜像比本站晚一步，校验会报 `FAILED`，看着像文件坏了，其实只是版本不同。

## 复制就能用

### 只想看文档，不要下载文件

本站能打开时，在终端输这一条，文档会直接在屏幕上滚动显示：

```bash
curl -fsSL https://xinghai0.top/app/server-ti-jian.md | less
```

本站打不开或连不上时，换成镜像，命令一模一样，只换地址：

```bash
curl -fsSL https://raw.githubusercontent.com/xinghai838/server-ti-jian/main/server-ti-jian.md | less
```

### 要把脚本下载到本地再用

下面的命令是给要下载脚本的人用的。先下载脚本和哈希清单，再核对一遍再跑：

本站能打开时，走主源：

```bash
curl -fsSLO https://xinghai0.top/app/server-ti-jian.sh
curl -fsSLO https://xinghai0.top/app/SHA256SUMS
sha256sum -c <(grep '  server-ti-jian\.sh$' SHA256SUMS)
```

本站打不开、或者 `curl` 报连不上时，换成镜像，命令一模一样，只换地址：

```bash
curl -fsSLO https://raw.githubusercontent.com/xinghai838/server-ti-jian/main/server-ti-jian.sh
curl -fsSLO https://raw.githubusercontent.com/xinghai838/server-ti-jian/main/SHA256SUMS
sha256sum -c <(grep '  server-ti-jian\.sh$' SHA256SUMS)
```

看到 `server-ti-jian.sh: OK` 再往下用。

一个必须记住的坑：**给 `curl` / `wget` 的 GitHub 地址必须是 `raw.githubusercontent.com`**，不能写成 `github.com/xinghai838/server-ti-jian/blob/main/...`。后者是给人看的网页，下回来是 HTML，不是脚本。

另一个：`https://xinghai0.top/app/` 这个目录地址在浏览器里打开是 **403，不是坏了**。它是发布目录，故意关掉了目录列表，只能按带具体文件名的地址下载。

## 当前版本

- 版本：`1.3.11`（2026-12-24）
- 大小：`100796` 字节、`2214` 行
- SHA256：`8521188f340c826d5a6b9085de276a73cbb59a9ee20f0927f7f73597895bf17e`

## 用法

```bash
bash server-ti-jian.sh --help      # 看它到底查什么、改什么
bash server-ti-jian.sh             # 只读体检
bash server-ti-jian.sh --fix       # 修复，每一项都要手动输 y 才动
```

修复模式**不允许管道执行**，必须先把文件落盘再跑；每一项改动前会单独问一次，输 `y` 才动手，直接回车就是取消。

## 它不做什么

不处理 SSH 连不上、网站打不开、内存爆、Docker 起不来，也不检测和修改 SSH 配置。判断逻辑、适用范围、每版的改动记录，全在文档里，先读再跑。

## 镜像怎么来的

仓库的写权限一直没打通（挂的是只读 deploy key），所以镜像不是靠 `git push` 推的：仓库里有一个 GitHub Actions 工作流，由 GitHub 自己从本站把脚本、文档、`SHA256SUMS`、`LICENSE` 抓回仓库。本站更新之后，往根目录的 `sync.trigger` 里写点新内容提交一次，工作流就会跑。

镜像的价值是多一个独立来源用来交叉核对，**不是替代本站**；两边不一致就以本站为准，并照样核对哈希。

## 许可

MIT，见 [LICENSE](LICENSE)。版权归 `xinghai0 (xinghai0.top · 不止代码)`。
