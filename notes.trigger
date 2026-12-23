# 触发文件：提交本文件会跑一次 backfill-release-notes，把所有 Release 正文刷成当前模板。
# 同理，提交 sync.trigger 会跑一次 sync-from-primary。
#
# 本次触发：验证「自动抽本版改动」+「补建缺 Release 的旧版本（不抢 Latest）」。
run: 2026-12-24T02:27
