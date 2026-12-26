# 维护者说明

这份文件写给以后接手这个仓库的人，也写给我自己。
README 是给读者看的，这份是给要改这个仓库的人看的。

## 一、哪些文件可以在 GitHub 上直接改

这几个是仓库自己维护的，同步工作流不会动它们：

- `README.md`
- `RESTORE.md`
- `.github/workflows/` 下的工作流文件
- 根目录的 `sync.trigger`、`backfill.trigger`、`notes.trigger`

## 二、哪些文件不要手动改

下面这几个文件由 `sync-from-primary.yml` 从主源（`xinghai0.top`）抓回来：

- `server-ti-jian.sh`
- `server-ti-jian.md`
- `SHA256SUMS`
- `LICENSE`

在 GitHub 上手动改这几个，下一次同步就会被覆盖掉，等于白改。
要改就去改主源，然后触发同步。

## 三、`sha256sum` 报 `FAILED` 是什么意思

大多数时候不是文件坏了，是两边版本不一致。
脚本从本站拿、`SHA256SUMS` 从镜像拿（或者反过来），一边已经更新、另一边还没跟上，校验自然对不上。

处理办法只有一个：两个文件从同一个来源拿。
要么都从 `xinghai0.top`，要么都从 `raw.githubusercontent.com`，别混着用。

## 四、版本号要对齐的地方

一次发版会动到三处，这三处必须是同一个版本号：

- `server-ti-jian.sh` 里的版本号
- `server-ti-jian.md` 里的版本号
- `SHA256SUMS` 里对应的那一行

哪一处漏了，README 里「当前版本」那一段就会和实际对不上。

## 五、`lint.yml`

`.github/workflows/lint.yml` 已经加上了，只做两件事：

- `bash -n server-ti-jian.sh`：语法检查，这一条是硬门槛，语法写错构建就红。
- `shellcheck -S warning -f gcc server-ti-jian.sh`：设了 `continue-on-error: true`，先只告警、不拦构建。

先把告警看一遍、记下条数，再决定要不要升级成硬门槛。

工作流里不写任何密钥——仓库是公开的，日志也是公开的。

## 六、README 待补：退出码说明

README 里要补一段退出码说明，让调用方知道脚本跑完是什么状态。

真值如下（1.3.13 发布之后才成立，README 到那时再一并改）：

- `0`：全部通过
- `1`：有警告
- `2`：有高危
- `3`：参数写错

## 七、同步是怎么跑起来的

仓库的写权限一直没打通（挂的是只读 deploy key），所以镜像不是靠 `git push` 推的。
由 GitHub Actions 工作流自己从本站抓取，抓完生成 `.sync/report.txt`。

本站更新之后，往根目录的 `sync.trigger` 里写点新内容提交一次，工作流就会跑。

---

写这份的时候，仓库里实际存在的文件是：`README.md`、`RESTORE.md`、`LICENSE`、`SHA256SUMS`、`server-ti-jian.md`、`server-ti-jian-1.3.9.sh`、`server-ti-jian-1.3.10.sh`、`server-ti-jian-1.3.11.sh`、`server-ti-jian-1.3.12.sh`、`server-ti-jian.sh`、`sync.trigger`、`backfill.trigger`、`notes.trigger`。
