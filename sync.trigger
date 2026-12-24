# 触发文件：提交本文件会跑一次 sync-from-primary（从主站拉文件并校验 Release 正文逻辑）。
# 同理，提交 notes.trigger 会跑一次 backfill-release-notes。

trigger: 2026-12-24T02:50:00+08:00 (v1.3.11, md 说明去括号嵌套, 第三次)

trigger: 2026-12-24T06:55:00+08:00 (v1.3.11, workflow 换四道校验后首次验证)

trigger: 2026-12-24T11:09:51+08:00 (v1.3.11, md 补四步走说明与自动校验, 触发镜像同步)
