# 一次性触发文件：拉起 fix-checkout-v5 临时工作流。
# 该工作流会把 sync-from-primary.yml 里的 checkout@v4 改成 v5，然后自行删除本文件。

trigger: 2027-01-02T17:10:00+08:00 第二次触发（工作流定义已落 main，本次 push 应生效）
