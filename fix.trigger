# 一次性触发文件：拉起 fix-checkout-v5 临时工作流。
# 该工作流会把 sync-from-primary.yml 里的 checkout@v4 改成 v5，然后自行删除本文件。

trigger: 2027-01-02T16:40:00+08:00 (临时: 升 sync-from-primary 的 checkout 到 v5)
