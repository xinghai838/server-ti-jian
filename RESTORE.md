# 只剩这个仓库时，怎么把 `/app/` 恢复回来

先说清楚 `/app/` 是什么：`https://xinghai0.top/app/` 是 nginx 上一个 `alias` 静态目录，指向 `/www/wwwroot/works/`，不跑 PHP、不连数据库、没有后台。所以“恢复”就三件事：把文件放回那个目录、让 nginx 指向它、把发布脚本挡住不许对外。

适用范围：服务器重装、`/www/wwwroot/works/` 被误删、迁到新机器。

---

## 1. 取文件

站还活着时，从本站取（与清单同源）：

```bash
mkdir -p /www/wwwroot/works/backups && cd /www/wwwroot/works
BASE=https://xinghai0.top/app
for f in server-ti-jian.sh server-ti-jian.md SHA256SUMS LICENSE; do
  curl -fsSL -O "$BASE/$f" || echo "取不到 $f"
done
sha256sum -c <(grep '  server-ti-jian\.sh$' SHA256SUMS)
```

站已经没了，就从仓库取：

```bash
git clone https://github.com/xinghai838/server-ti-jian.git /tmp/stj
mkdir -p /www/wwwroot/works/backups
cp -a /tmp/stj/server-ti-jian.sh /tmp/stj/server-ti-jian.md /tmp/stj/SHA256SUMS /tmp/stj/LICENSE /www/wwwroot/works/
cd /www/wwwroot/works && sha256sum -c <(grep '  server-ti-jian\.sh$' SHA256SUMS)
```

仓库里没有历史存档（`server-ti-jian-1.x.x.sh`）。旧版本只有本站 `backups/` 里那份才是权威，仓库只保证“当前版本”能从零恢复。要留旧版本，自己按现行文件另存。

## 2. 放对权限

```bash
cd /www/wwwroot/works
chown -R www:www .
chmod 755 server-ti-jian.sh
chmod 644 SHA256SUMS LICENSE server-ti-jian.md
```

宝塔站点默认跑在 `www` 用户下；不是宝塔的活，换成 nginx 实际运行用户（`ps -o user= -C nginx`）。

## 3. 加 nginx 规则（这一步最容易漏）

文件放进去了不等于能访问：主站默认会把非特判请求代理给 Halo（`127.0.0.1:8090`），`/app/` 必须单独给一个 `location`，否则下载地址会拿到 Halo 的 404。

宝塔：新建 `/www/server/panel/vhost/nginx/extension/<你的域名>/app.conf`，内容如下；不用宝塔就整段塞进对应 `server { }` 里。

```nginx
# 发布脚本属于服务器内部工具，禁止公网下载。
# 文件仍留在 /www/wwwroot/works/ 里，SSH 上去照样能看能改，
# 只是外部访问 /app/publish-stj.sh 一律 404，不暴露目录结构与发布流程。
location = /app/publish-stj.sh {
    return 404;
}

location ^~ /app/ {
    alias /www/wwwroot/works/;
    autoindex off;
    charset utf-8;
    default_type text/plain;
    add_header X-Content-Type-Options "nosniff" always;
    add_header Cache-Control "no-store" always;
}
```

几处用意：`autoindex off` 让 `/app/` 目录本身回 403 而不是列文件；`default_type text/plain` 保证用浏览器打开脚本是纯文本；`no-store` 避免刚发的新版被缓存成旧的；`nosniff` 防止浏览器把 `.sh` 当别的东西解析。

## 4. 重载并验证

```bash
nginx -t && nginx -s reload

for f in server-ti-jian.sh server-ti-jian.md SHA256SUMS LICENSE; do
  printf '%-22s %s\n' "$f" "$(curl -sS -o /dev/null -w '%{http_code}' https://xinghai0.top/app/$f)"
done
printf '%-22s %s\n' "publish-stj.sh" "$(curl -sS -o /dev/null -w '%{http_code}' https://xinghai0.top/app/publish-stj.sh)"
```

期望：四个文件 `200`，`publish-stj.sh` 是 `404`，`/app/` 目录地址是 `403`。

再核一次哈希，别只看状态码：

```bash
curl -fsSL https://xinghai0.top/app/server-ti-jian.sh | sha256sum
grep '  server-ti-jian\.sh$' SHA256SUMS
```

两行哈希必须一样。

## 5. 发布脚本不在仓库里

`publish-stj.sh` 是这台机器的内部工具（路径、用户、nginx 路径都写死了），**故意不放进仓库**。恢复后要发新版，按 `server-ti-jian.md` 第七节的流程手工走一遍，或者自己重写一份。它不出现在公网，`/app/publish-stj.sh` 恒 404 是设计，不是坏了。

## 6. 恢复完记得做

```bash
# 站点的 TLS / 反代 / Cloudflare 那层不在这份文档范围里，恢复后单独验一遍：
curl -sSI https://xinghai0.top/app/server-ti-jian.sh | head -5
```

证书、Cloudflare 规则、fail2ban、防火墙都不在 `/app/` 里，重装机器后要单独恢复。
