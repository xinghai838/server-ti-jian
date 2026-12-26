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

## 五、`lint.yml`（还没加）

计划新建 `.github/workflows/lint.yml`，用 shellcheck 检查脚本语法。
第一次跑的时候，shellcheck 那一步设成 `continue-on-error`，不会拦住构建，先看它报几条告警，再决定要不要升级成硬门槛。

这件事排在 1.3.13 发完之后再做，**现在仓库里还没有这个文件**。

## 六、README 待补：退出码说明

README 里要补一段退出码说明，让调用方知道脚本跑完是什么状态。
退出码的准确含义以脚本实际实现为准，下次发版前对照脚本补上，不要凭印象写。

## 七、同步是怎么跑起来的

仓库的写权限一直没打通（挂的是只读 deploy key），所以镜像不是靠 `git push` 推的。
由 GitHub Actions 工作流自己从本站抓取，抓完生成 `.sync/report.txt`。

本站更新之后，往根目录的 `sync.trigger` 里写点新内容提交一次，工作流就会跑。

---

写这份的时候，仓库里实际存在的文件是：`README.md`、`RESTORE.md`、`LICENSE`、`SHA256SUMS`、`server-ti-jian.md`、`server-ti-jian-1.3.9.sh`、`server-ti-jian-1.3.10.sh`、`server-ti-jian-1.3.11.sh`、`server-ti-jian-1.3.12.sh`、`server-ti-jian.sh`、`sync.trigger`、`backfill.trigger`、`notes.trigger`。
