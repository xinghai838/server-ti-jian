#!/usr/bin/env bash
# =============================================================================
#  server-ti-jian · 服务器体检脚本
#  作者：17岁职高非科班自学建站的学生
#  版本：1.3.12（只读体检 + 可修复）
#
#  【许可 · MIT 开源】
#      这是个个人项目。最初只是自己修服务器时嫌一条条查太麻烦才写的，
#      写完顺手放出来，不是产品，背后没有团队。
#
#      · 可以：下载、使用、修改、再分发、商用、集成进自己的产品
#      · 条件：保留版权声明与许可声明，也就是 LICENSE 文件里那段话不要删
#      · 不承诺长期维护：作者是学生，时间不完全由自己安排，什么时候更新、
#        更新到什么程度，没法事先答应。急用就自己改，MIT 允许这么干。
#      · 可能有 bug：代码是 AI 辅助写出来的，作者逐条核对、在能测的环境里
#        实测过，但没测过的环境下照样可能出错。别把它当生产级工具用，上机
#        前先做快照，跑完自己看一眼输出，别只看最后那句「全部通过」。
#
#      Copyright (c) 2026 xinghai0
#      完整条款见同目录 LICENSE 文件。
#
#  给 Linux 新手用的体检工具：一条命令跑完 9 项检查，
#  用 ✅ / ⚠️ / ❌ / ❓ 告诉你这台机器哪里有问题。
#  默认纯只读，不改动系统任何东西。
#
#  【已测试的系统】
#      Ubuntu >= 22.04 / Debian >= 12 / RHEL、Rocky、AlmaLinux >= 9 /
#      CentOS Stream >= 9
#      其他系统（openEuler、麒麟、UOS、Anolis、阿里云 Linux、OpenCloudOS 等）
#      也能跑，但会在结果里标注「不在测试列表里，仅供参考」。
#      Alpine 单独识别：能跑基础体检，但 OpenRC 环境下部分判断不可信。
#
#  【需要 bash】
#      脚本用到了 bash 语法。系统没有 bash 时（比如 Alpine 默认只有 busybox sh），
#      脚本会先给出安装命令再退出：Debian 系 apt-get install -y bash，
#      Alpine apk add curl bash（Alpine 镜像默认连 curl 都没有，
#      而只读体检的管道写法需要 curl，所以 curl 和 bash 一起装）。
#
#  【只读体检 · 可管道执行】
#      bash <(curl -sSL <下载地址>)
#      curl -sSL <下载地址> | bash
#
#  【修复模式 · 禁止管道，必须先落盘并核对哈希】
#      curl -sSL <下载地址> -o server-ti-jian.sh
#      sha256sum server-ti-jian.sh      # 与 server-ti-jian.md 公布的哈希值比对
#      bash server-ti-jian.sh --fix
#      · 修复模式只在已测试的系统上开放；其他系统一律只体检、不许修
#      · 管道执行时 stdin 被脚本本身占用，交互读不到键盘输入，会静默失败
#
#  【关于下载地址】
#      本文件内不写死任何域名。下载地址只出现在 server-ti-jian.md 里，
#      换发布渠道（自有域名 / Gitea / GitHub）时只需改 server-ti-jian.md，本文件一个字节都不用动，
#      SHA256 也就不变，已经公布出去的哈希继续有效。
#
#  【安全边界 · 脚本不做的事】
#      · 不检测、不修改任何 SSH 配置（sshd_config / SSH 端口 / 密码登录 / root 登录）
#      · 不做内核大版本跃迁，不做系统大版本升级（不换源、不改 /etc/apt/sources.list）
#      · 不处理云厂商控制台的安全组
#      · 不加 --fix 时纯只读，不改动系统任何东西
#      · 加 --fix 后，每一条命令都会先打印出来并说明干什么，
#        必须输入 y 才执行；执行前备份配置，执行后验证，验证不过自动回滚
# =============================================================================

# ---------------------------------------------------------------------------
#  bash 检测（这一段必须是 POSIX 语法，保证被 sh 执行时也能给出正确提示）
# ---------------------------------------------------------------------------
if [ -z "${BASH_VERSION:-}" ]; then
  printf '本脚本需要 bash，当前不是由 bash 执行。\n' >&2
  printf '装好 bash 后再运行：bash server-ti-jian.sh\n' >&2
  printf '  Debian / Ubuntu：apt-get install -y bash\n' >&2
  printf '  Alpine：        apk add curl bash\n' >&2
  exit 1
fi

set -uo pipefail

SCRIPT_VERSION="1.3.12"
FIX_MODE=0
VERBOSE=0

# ---------------------------------------------------------------------------
# 参数解析
# ---------------------------------------------------------------------------
for arg in "$@"; do
  case "$arg" in
    --fix)     FIX_MODE=1 ;;
    --verbose) VERBOSE=1 ;;
    -h|--help)
      printf '服务器体检脚本 v%s\n' "$SCRIPT_VERSION"
      cat <<'HELP'

用法：
  bash server-ti-jian.sh              只读体检（默认，安全）
  bash server-ti-jian.sh --verbose    只读体检，并打印每条命令的原始输出
  bash server-ti-jian.sh --fix        修复模式（必须先落盘执行，不可用管道）

说明：
  · 不加 --fix 时脚本只读，不会改动系统任何东西
  · 修复模式只在已测试的系统上开放（Ubuntu >= 22.04 / Debian >= 12 /
    RHEL、Rocky、AlmaLinux >= 9 / CentOS Stream >= 9），其他系统一律只体检
  · 修复模式禁止 curl | bash 管道执行：管道会占用 stdin，交互选择读不到键盘输入
  · 修复模式可做三件事：启用防火墙、安装防爆破（fail2ban）、装补丁
    每条命令先打印并说明用途，输入 y 才执行；执行前备份配置，执行后验证，
    验证不过自动回滚；验证通过会让你重开一个窗口再连一次 SSH 确认
  · 本脚本不检测也不修改任何 SSH 配置（只读取实际端口用于放行）
  · 本脚本管不到云厂商控制台的安全组，请自行去控制台核对开放端口
HELP
      exit 0
      ;;
    *)
      printf '未知参数：%s（用 --help 查看用法）\n' "$arg"
      # 参数写错不算正常跑完，退出码给 2，别让外部脚本以为是 0=健康
      exit 2
      ;;
  esac
done

# ---------------------------------------------------------------------------
# 颜色（仅在终端下启用）
# ---------------------------------------------------------------------------
if [ -t 1 ]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'
  C_GREEN=$'\033[32m'; C_YELLOW=$'\033[33m'; C_RED=$'\033[31m'; C_CYAN=$'\033[36m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_GREEN=""; C_YELLOW=""; C_RED=""; C_CYAN=""
fi

ICON_OK="✅"; ICON_WARN="⚠️"; ICON_BAD="❌"; ICON_UNK="❓"; ICON_NOTE="·"

N_OK=0; N_WARN=0; N_BAD=0; N_UNK=0
ISSUES=()
BAD_LIST=()

# ---------------------------------------------------------------------------
# 基础工具
# ---------------------------------------------------------------------------
have() { command -v "$1" >/dev/null 2>&1; }

# apt 安静跑：平时不刷屏，出错时把 apt 的原话最后几行捞出来。
# 以前这些命令的输出全丢进 /dev/null，撞上 apt 锁被占、软件源连不上，只能看到一句「安装失败」，
# 看不出到底为什么装不上，这里把真正的原因打出来。
apt_quiet() {
  _aq_desc="$1"; shift
  _aq_log="$(mktemp 2>/dev/null)" || _aq_log="/tmp/server-ti-jian-apt-$$.log"
  DEBIAN_FRONTEND=noninteractive "$@" >"$_aq_log" 2>&1
  _aq_rc=$?
  if [ "$_aq_rc" != "0" ]; then
    printf '  %s%s 没跑成功（错误码 %s），apt 的原话：%s\n' "$C_RED" "$_aq_desc" "$_aq_rc" "$C_RESET"
    # 撞锁时 apt 会把同一句 Waiting for cache lock 连打十几遍，原来直接 tail -5 全是重复行，
    # 真正有用的那半句被挤没了。这里先把相邻重复行并成一行并标出重复次数，再取最后 5 行。
    sed 's/^[[:space:]]*//' "$_aq_log" 2>/dev/null | grep -v '^$' \
      | awk '{ if ($0 == prev) { cnt++; next }
               if (NR > 1) printf "%s%s\n", prev, (cnt > 1 ? "（重复 " cnt " 次）" : "")
               prev = $0; cnt = 1 }
             END { if (NR > 0) printf "%s%s\n", prev, (cnt > 1 ? "（重复 " cnt " 次）" : "") }' \
      | tail -n 5 | sed 's/^/    /'
    printf '  %s最常见两种情况：另一个 apt / dpkg 还在跑（锁被占），等它跑完再重跑本脚本；软件源连不上，换时间或先把源修好。%s\n' "$C_DIM" "$C_RESET"
  fi
  rm -f "$_aq_log" 2>/dev/null
  return "$_aq_rc"
}

IS_ROOT=0
[ "$(id -u 2>/dev/null || echo 1)" = "0" ] && IS_ROOT=1

IN_CONTAINER=0
[ -f /.dockerenv ] && IN_CONTAINER=1

vraw() {
  [ "$VERBOSE" = "1" ] || return 0
  [ -n "${1:-}" ] || return 0
  printf '%s\n' "$1" | sed 's/^/      │ /'
}
vcmd() { [ "$VERBOSE" = "1" ] && printf '      $ %s\n' "$*"; return 0; }

p_ok()   { N_OK=$((N_OK+1));     printf '  %s %s\n' "$ICON_OK"   "$1"; }
p_warn() { N_WARN=$((N_WARN+1)); printf '  %s %s\n' "$ICON_WARN" "$1"; ISSUES+=("$1"); }
p_bad()  { N_BAD=$((N_BAD+1));   printf '  %s %s\n' "$ICON_BAD"  "$1"; ISSUES+=("$1"); BAD_LIST+=("$1"); }
p_unk()  { N_UNK=$((N_UNK+1));   printf '  %s %s\n' "$ICON_UNK"  "$1"; }
# p_note：只打印，不进任何计数。用于「这条只是指路、结论在别的项」的提示，
# 免得同一个问题被数两遍（比如防火墙：第 1 项指路、第 7 项下结论）。
p_note() { printf '  %s %s\n' "$ICON_NOTE" "$1"; }

# 不计入统计的提示行（用于「未测过版本」「不在测试列表」「Alpine 半支持」这类说明）
warn_line() { printf '  %s %s\n' "$ICON_WARN" "$1"; }
note()      { printf '      %s%s%s\n' "$C_DIM" "$1" "$C_RESET"; }
section()   { printf '\n%s【%s】%s%s\n' "$C_BOLD" "$1" "$2" "$C_RESET"; }

# 版本比较：$1 >= $2 返回 0
ver_ge() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  [ "$1" = "$2" ] && return 0
  [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V 2>/dev/null | head -1)" = "$2" ]
}

# 版本比较：$1 > $2 返回 0
ver_gt() {
  [ -n "${1:-}" ] && [ -n "${2:-}" ] || return 1
  ver_ge "$1" "$2" || return 1
  ver_ge "$2" "$1" && return 1
  return 0
}

# 只比主版本：24.04.5 -> 24.04，12.5 -> 12，9.3 -> 9.3
short_ver() {
  [ -n "${1:-}" ] || { printf ''; return 0; }
  printf '%s' "$1" | cut -d. -f1-2
}

# ===========================================================================
#  发行版识别与支持范围判定
# ===========================================================================
DISTRO_ID=""; DISTRO_VER=""; DISTRO_VER_SHORT=""; DISTRO_PRETTY=""; DISTRO_LABEL=""
if [ -r /etc/os-release ]; then
  # shellcheck disable=SC1091
  . /etc/os-release 2>/dev/null || true
  DISTRO_ID="${ID:-}"
  DISTRO_VER="${VERSION_ID:-}"
  DISTRO_PRETTY="${PRETTY_NAME:-${NAME:-}}"
fi
DISTRO_VER_SHORT="$(short_ver "$DISTRO_VER")"
DISTRO_LABEL="${NAME:-$DISTRO_ID}"
[ -n "$DISTRO_VER" ] && DISTRO_LABEL="$DISTRO_LABEL $DISTRO_VER"
[ -n "$DISTRO_LABEL" ] || DISTRO_LABEL="未知系统"

# 白名单：最低支持版本 / 已测试过的最高版本
# RHEL 系（rhel / rocky / almalinux / centos）只比大版本：
# 9.6 测过，9.9 同属 9 系，不该再当成「未测过版本」反复问；10 及以后才算超出已测范围。
MIN_VER=""; MAX_TESTED=""; KNOWN_NAME=""
case "$DISTRO_ID" in
  ubuntu)    MIN_VER="22.04"; MAX_TESTED="24.04"; KNOWN_NAME="Ubuntu" ;;
  debian)    MIN_VER="12";    MAX_TESTED="12";    KNOWN_NAME="Debian" ;;
  rhel)      MIN_VER="9";     MAX_TESTED="9.9";   KNOWN_NAME="RHEL" ;;
  rocky)     MIN_VER="9";     MAX_TESTED="9.9";   KNOWN_NAME="Rocky Linux" ;;
  almalinux) MIN_VER="9";     MAX_TESTED="9.9";   KNOWN_NAME="AlmaLinux" ;;
  centos)    MIN_VER="9";     MAX_TESTED="9.9";   KNOWN_NAME="CentOS Stream" ;;
esac

# 参与比较的版本号：RHEL 系只取大版本（9.9 -> 9），Debian 系仍取主次版本（24.04.5 -> 24.04）
CMP_VER="$DISTRO_VER_SHORT"
case "$DISTRO_ID" in
  rhel|rocky|almalinux|centos) CMP_VER="$(printf '%s' "$DISTRO_VER" | cut -d. -f1)" ;;
esac

# SUPPORT_LEVEL: whitelisted / untested-version / old / alpine / unknown
if [ "$DISTRO_ID" = "alpine" ]; then
  SUPPORT_LEVEL="alpine"
elif [ -n "$MIN_VER" ] && [ -n "$CMP_VER" ]; then
  if ! ver_ge "$CMP_VER" "$MIN_VER"; then
    SUPPORT_LEVEL="old"
  elif ver_gt "$CMP_VER" "$MAX_TESTED"; then
    SUPPORT_LEVEL="untested-version"
  else
    SUPPORT_LEVEL="whitelisted"
  fi
else
  SUPPORT_LEVEL="unknown"
fi

SUPPORT_TEXT=""
case "$SUPPORT_LEVEL" in
  whitelisted)      SUPPORT_TEXT="已测试（${KNOWN_NAME} ${DISTRO_VER}）" ;;
  untested-version) SUPPORT_TEXT="版本超出已测试范围（${KNOWN_NAME} ${DISTRO_VER}）" ;;
  old)              SUPPORT_TEXT="版本低于最低支持版本（${KNOWN_NAME} ${MIN_VER}+）" ;;
  alpine)           SUPPORT_TEXT="Alpine 暂未正式支持（OpenRC 环境）" ;;
  *)                SUPPORT_TEXT="不在测试列表里（仅参考）" ;;
esac

# 包管理器与防火墙工具识别
PKG=""
have apt-get && PKG="apt"
[ -z "$PKG" ] && have dnf && PKG="dnf"
[ -z "$PKG" ] && have yum && PKG="yum"
[ -z "$PKG" ] && have apk && PKG="apk"

FW_TOOL=""
have ufw && FW_TOOL="ufw"
[ -z "$FW_TOOL" ] && have firewall-cmd && FW_TOOL="firewalld"
[ -z "$FW_TOOL" ] && have nft && FW_TOOL="nft"
[ -z "$FW_TOOL" ] && have iptables && FW_TOOL="iptables"

HAS_SYSTEMD=0
[ -d /run/systemd/system ] && HAS_SYSTEMD=1

# ===========================================================================
#  开始
# ===========================================================================
printf '%s\n' "================================================================"
printf '%s\n' "              服 务 器 体 检 报 告"
printf '%s\n' "              server-ti-jian v${SCRIPT_VERSION}"
printf '%s\n' "              作者：17岁职高非科班自学建站的学生"
printf '%s\n' "================================================================"
printf '  检查时间：%s\n' "$(date '+%Y-%m-%d %H:%M:%S %Z' 2>/dev/null || echo '查不到')"
printf '  主  机  名：%s\n' "$(hostname 2>/dev/null || echo '查不到')"
printf '  系统版本：%s\n' "${DISTRO_PRETTY:-$DISTRO_LABEL}"
printf '  支持状态：%s\n' "$SUPPORT_TEXT"
if [ "$IS_ROOT" = "1" ]; then
  printf '  运 行 权 限：root（可完成全部体检项）\n'
else
  printf '  运行 权限：普通用户%s\n' "${C_YELLOW}（部分项需要 root，建议用 sudo 运行）${C_RESET}"
fi
if [ "$IN_CONTAINER" = "1" ]; then
  printf '  运行 环境：检测到容器内运行，部分系统级体检项可能查不到\n'
fi
printf '%s\n' "================================================================"

# ---------------------------------------------------------------------------
# 修复模式准入判定（只读放宽，修复严格）
# ---------------------------------------------------------------------------
FIX_ALLOWED=0
FIX_REJECT_TEXT=""
if [ "$FIX_MODE" = "1" ]; then
  case "$SUPPORT_LEVEL" in
    whitelisted)
      FIX_ALLOWED=1
      ;;
    untested-version)
      if [ -t 0 ]; then
        printf '\n'
        warn_line "系统 ${KNOWN_NAME} ${DISTRO_VER} 我没测过，修复可能出问题"
        printf '      直接回车 = 只做体检（不改任何东西）\n'
        printf '      输入 y    = 继续，体检后可以选修复\n'
        printf '      请选择：'
        ANS=""
        read -r ANS || ANS=""
        case "${ANS:-}" in
          y|Y|yes|YES) FIX_ALLOWED=1 ;;
          *)           FIX_ALLOWED=0 ;;
        esac
        if [ "$FIX_ALLOWED" = "0" ]; then
          FIX_REJECT_TEXT="你选择了只做体检"
          printf '      已按只做体检处理，本次不会改动任何东西。\n'
        fi
      else
        printf '\n'
        FIX_REJECT_TEXT="非交互环境，无法确认（${KNOWN_NAME} ${DISTRO_VER} 我没测过，需要在终端里手动答 y）"
        warn_line "检测到非交互环境，没法问你要不要继续，本次只做体检"
      fi
      ;;
    alpine)
      printf '\n'
      FIX_REJECT_TEXT="Alpine 暂不支持修复（OpenRC 环境未适配）"
      warn_line "Alpine 暂不支持修复模式（OpenRC 环境未适配），本次只做体检"
      ;;
    old)
      printf '\n'
      FIX_REJECT_TEXT="系统低于最低支持版本（需要 ${KNOWN_NAME} ${MIN_VER}+）"
      warn_line "当前系统低于最低支持版本（${KNOWN_NAME} ${MIN_VER}+），不允许修复，本次只做体检"
      ;;
    *)
      printf '\n'
      FIX_REJECT_TEXT="当前系统（${DISTRO_LABEL}）不在测试列表里"
      warn_line "当前系统（${DISTRO_LABEL}）不在测试列表里，不允许修复，本次只做体检"
      ;;
  esac
fi

# ---------------------------------------------------------------------------
# 1. 系统信息
# ---------------------------------------------------------------------------
section "1/9" "系统信息"

if [ -n "$DISTRO_PRETTY" ]; then
  p_ok "系统版本：${DISTRO_PRETTY}"
else
  p_unk "系统版本：查不到（/etc/os-release 不可读）"
fi

KERNEL="$(uname -r 2>/dev/null || echo '')"
if [ -n "$KERNEL" ]; then
  p_ok "内核版本：${KERNEL}"
else
  p_unk "内核版本：查不到"
fi

ARCH="$(uname -m 2>/dev/null || echo '')"
[ -n "$ARCH" ] && p_ok "系统架构：${ARCH}"

case "$SUPPORT_LEVEL" in
  whitelisted) : ;;
  untested-version)
    warn_line "系统 ${KNOWN_NAME} ${DISTRO_VER} 我没测过，结果仅供参考"
    ;;
  old)
    p_warn "系统版本 ${DISTRO_VER} 低于最低支持版本（${KNOWN_NAME} ${MIN_VER}+），建议升级"
    case "$DISTRO_ID" in
      centos) note "CentOS Linux 7 / 8 已停止维护，建议迁移到 Rocky、AlmaLinux 或 CentOS Stream 9" ;;
    esac
    ;;
  alpine)
    warn_line "Alpine 暂未正式支持：OpenRC 环境无 systemd，部分判断不可信，结果仅供参考"
    ;;
  *)
    warn_line "当前系统（${DISTRO_LABEL}）不在测试列表里，下面的结论仅供参考"
    ;;
esac

if [ -n "$PKG" ]; then
  case "$PKG" in
    apt) p_ok "包管理器：apt（Debian 系）" ;;
    dnf) p_ok "包管理器：dnf（RHEL 系）" ;;
    yum) p_ok "包管理器：yum（RHEL 系）" ;;
    apk) p_ok "包管理器：apk（Alpine）" ;;
  esac
else
  p_unk "包管理器：查不到（apt / dnf / yum / apk 都不存在）"
fi

if [ -n "$FW_TOOL" ]; then
  p_ok "防火墙软件：${FW_TOOL}（是否真的启用见第 7 项）"
else
  # 只指路、不下结论，也不进「查不到」计数：到底有没有在用的防火墙由第 7 项判定。
  # 以前这里也报一条，同一个问题说两遍，「查不到」还平白多 1 项。
  if [ "$SUPPORT_LEVEL" = "whitelisted" ]; then
    p_note "防火墙软件：无（是否启用见第 7 项）"
  else
    p_note "防火墙软件：无（也可能是不在识别列表里的方案，是否启用见第 7 项）"
  fi
fi

# 时区只影响「日志时间跟你脑子里的时间对不对得上」，不影响机器好坏：
# 海外机、默认 UTC 的机器本来就该是非北京时区，判成「注意」会让新手以为机器坏了。
# 这里统一用 p_note：只打印提示，不进四色计数；只有真查到 Asia/Shanghai 才给绿勾。
# 判据不认 CST：这个缩写本身有歧义（美国中部时间也叫 CST），只认 IANA 名。
# 取值顺序：TZ 环境变量 → timedatectl 的 Timezone → /etc/timezone → date 的 %Z（最后一条只是兜底参考）。
# TZ 环境变量排第一是必须的：容器里对齐北京时间靠的就是它，而 timedatectl 和 /etc/timezone 读到的
# 还是镜像/宿主机的 UTC，按后两者判断就会出现「照脚本说的加了 TZ=Asia/Shanghai，重跑又被提示去加」的矛盾。
# 不像时区名的值一律丢掉继续往下取值，不能拿到什么就用：
#   空值；以 : 开头的（TZ=:/etc/localtime 这种文件写法）；UTC+8、GMT-5 这类带数字的偏移写法；
#   带空格、带中文的废值。冒号不在允许字符里，所以 :/etc/localtime 会直接被判废。
tz_looks_valid() {
  case "$1" in
    '') return 1 ;;
    :*) return 1 ;;
    *[!A-Za-z0-9_/+-]*) return 1 ;;
    *[0-9]*) return 1 ;;
    [A-Za-z]*) return 0 ;;
    *) return 1 ;;
  esac
}
TZ_NOW=""
TZ_SRC=""
_t=""
if tz_looks_valid "${TZ:-}"; then
  TZ_NOW="$TZ"
  TZ_SRC="TZ 环境变量"
fi
if [ -z "$TZ_NOW" ] && have timedatectl; then
  _t="$(timedatectl show -p Timezone --value 2>/dev/null || echo '')"
  if tz_looks_valid "$_t"; then
    TZ_NOW="$_t"
    TZ_SRC="timedatectl"
  fi
fi
if [ -z "$TZ_NOW" ] && [ -r /etc/timezone ]; then
  _t="$(head -n1 /etc/timezone 2>/dev/null || echo '')"
  if tz_looks_valid "$_t"; then
    TZ_NOW="$_t"
    TZ_SRC="/etc/timezone"
  fi
fi
if [ -z "$TZ_NOW" ]; then
  _t="$(date '+%Z' 2>/dev/null || echo '')"
  if tz_looks_valid "$_t"; then
    TZ_NOW="$_t"
    TZ_SRC="date 缩写"
  fi
fi
# 「差 8 小时」只对 UTC 成立：America/New_York 差 13 小时、Europe/Berlin 差 7 或 8 小时（夏令时），
# 对所有非北京时区一律写死 8 小时，本身就是一条新的错误信息。所以按值分两档，只对 UTC 系说差值。
TZ_UTC=0
case "$TZ_NOW" in
  UTC|Etc/UTC|Etc/GMT|Etc/GMT0|GMT|GMT0|UCT|Universal|Zulu) TZ_UTC=1 ;;
esac
# 把「这个时区值从哪读来的」一起打出来：容器里 TZ=Asia/Shanghai 生效后，
# timedatectl 和 /etc/timezone 仍然报 UTC，不标来源用户会以为脚本读错了。
TZ_TAG=""
if [ -n "$TZ_SRC" ]; then
  TZ_TAG="（来自 ${TZ_SRC}）"
fi
TZ_IS_IANA=0
case "$TZ_NOW" in
  */*) TZ_IS_IANA=1 ;;
esac
TZ_FROM_ENV=0
if [ "$TZ_SRC" = "TZ 环境变量" ]; then
  TZ_FROM_ENV=1
fi
if [ "$TZ_NOW" = "Asia/Shanghai" ]; then
  p_ok "时区：${TZ_NOW}${TZ_TAG}"
  if [ "$TZ_FROM_ENV" = "1" ]; then
    p_note 'TZ 只影响这个容器里的进程，机器层面（宿主机）那边不受影响，还是原来的时区（多数是 UTC）；日志时间已经对齐，不用再改别处'
  fi
elif [ -n "$TZ_NOW" ]; then
  if [ "$TZ_UTC" = "1" ]; then
    p_note "时区：${TZ_NOW}${TZ_TAG}（UTC，日志上的时间比北京时间慢 8 小时；海外机和默认 UTC 的机器这样属正常，不影响体检结论）"
  elif [ "$TZ_SRC" = "date 缩写" ] && [ "$TZ_IS_IANA" = "0" ]; then
    p_note "时区：${TZ_NOW}${TZ_TAG}（只是个缩写，看不出具体是哪个时区，只说明日志按这个时区记，不影响体检结论）"
  else
    p_note "时区：${TZ_NOW}${TZ_TAG}（不是北京时区；海外机和自选时区的机器这样属正常，日志按该时区记，不影响体检结论）"
  fi
  # 容器里的时区是容器自己的一份，和宿主机各算各的：容器内对齐要给 TZ 环境变量，
  # 在容器里跑 timedatectl set-timezone 多数根本用不了（没有 systemd），改了也留不住。
  if [ "$IN_CONTAINER" = "1" ]; then
    if [ "$TZ_FROM_ENV" = "1" ]; then
      p_note 'TZ 只影响这个容器里的进程，机器层面（宿主机）那边不受影响，还是原来的时区（多数是 UTC）；想把容器日志改成北京时间，把 TZ 换成 Asia/Shanghai 再重启容器即可'
    else
      p_note '这一条说的是容器自己的时区，跟宿主机是什么时区无关；要让容器日志对齐北京时间，在启动时给它环境变量 TZ=Asia/Shanghai（docker run -e TZ=Asia/Shanghai ...，docker compose 写在 environment 里），改完重启容器生效'
      p_note '容器里别用 timedatectl set-timezone：多数容器没有 systemd，命令跑不起来；就算改了容器这一层，容器重建后也跟着没了'
    fi
  else
    if [ "$TZ_FROM_ENV" = "1" ]; then
      p_note 'TZ 只影响这个进程和它拉起的子进程，机器层面还是原来那个时区；想让整机也改成北京时间，再执行 timedatectl set-timezone Asia/Shanghai（不是必做）'
    else
      p_note '想改成北京时间可以执行（不是必做，不改不影响任何检查结论）：timedatectl set-timezone Asia/Shanghai'
    fi
  fi
else
  p_unk "时区：查不到"
fi

# ---------------------------------------------------------------------------
# 2. 运行时长与负载
# ---------------------------------------------------------------------------
section "2/9" "运行时长与负载"

UP_SEC="$(awk '{print int($1)}' /proc/uptime 2>/dev/null || echo '')"
if [ -n "$UP_SEC" ] && [ "$UP_SEC" -gt 0 ] 2>/dev/null; then
  D=$((UP_SEC/86400)); H=$(((UP_SEC%86400)/3600)); M=$(((UP_SEC%3600)/60))
  if [ "$D" -gt 0 ]; then
    UP_TXT="${D} 天 ${H} 小时 ${M} 分"
  else
    UP_TXT="${H} 小时 ${M} 分"
  fi
  if [ "$D" -ge 180 ]; then
    p_warn "开机时长：${UP_TXT}（超过 180 天没重启，建议择机重启装内核补丁）"
  else
    p_ok "开机时长：${UP_TXT}"
  fi
elif have uptime; then
  UP_OUT="$(uptime 2>/dev/null || echo '')"
  vraw "$UP_OUT"
  p_ok "开机时长：${UP_OUT}"
else
  p_unk "开机时长：查不到"
fi

CPU_CORES="$(nproc 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo '')"
[ -z "$CPU_CORES" ] && CPU_CORES="$(grep -c '^processor' /proc/cpuinfo 2>/dev/null || echo '')"

if [ -r /proc/loadavg ]; then
  LA="$(awk '{print $1", "$2", "$3}' /proc/loadavg 2>/dev/null)"
  LA1="$(awk '{print $1}' /proc/loadavg 2>/dev/null)"
  if [ -n "$CPU_CORES" ] && [ "$CPU_CORES" -gt 0 ] 2>/dev/null && [ -n "$LA1" ]; then
    OVER="$(awk -v a="$LA1" -v b="$CPU_CORES" 'BEGIN{ if (b>0 && a>b*1.5) print 1; else print 0 }')"
    if [ "$OVER" = "1" ]; then
      p_warn "系统负载：${LA}（${CPU_CORES} 核，1 分钟负载偏高）"
    else
      p_ok "系统负载：${LA}（${CPU_CORES} 核）"
    fi
  else
    p_ok "系统负载：${LA}"
  fi
else
  p_unk "系统负载：查不到"
fi

# ---------------------------------------------------------------------------
# 3. CPU 与内存
# ---------------------------------------------------------------------------
section "3/9" "CPU 与内存"

if [ -n "$CPU_CORES" ]; then
  CPU_MODEL="$(awk -F': ' '/model name/{print $2; exit}' /proc/cpuinfo 2>/dev/null || echo '')"
  if [ -n "$CPU_MODEL" ]; then
    p_ok "CPU：${CPU_MODEL} × ${CPU_CORES} 核"
  else
    p_ok "CPU 核心数：${CPU_CORES}"
  fi
else
  p_unk "CPU：查不到"
fi

MEM_TOTAL_KB="$(awk '/^MemTotal:/{print $2}' /proc/meminfo 2>/dev/null || echo '')"
MEM_AVAIL_KB="$(awk '/^MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null || echo '')"
SWAP_TOTAL_KB="$(awk '/^SwapTotal:/{print $2}' /proc/meminfo 2>/dev/null || echo '')"
SWAP_FREE_KB="$(awk '/^SwapFree:/{print $2}' /proc/meminfo 2>/dev/null || echo '')"

if [ -n "$MEM_TOTAL_KB" ] && [ -n "$MEM_AVAIL_KB" ]; then
  MEM_TOTAL_MB=$((MEM_TOTAL_KB/1024))
  MEM_AVAIL_MB=$((MEM_AVAIL_KB/1024))
  MEM_USED_MB=$((MEM_TOTAL_MB-MEM_AVAIL_MB))
  if [ "$MEM_TOTAL_MB" -gt 0 ]; then
    MEM_PCT=$((MEM_USED_MB*100/MEM_TOTAL_MB))
  else
    MEM_PCT=0
  fi
  if [ "$MEM_PCT" -ge 90 ]; then
    p_bad "内存：已用 ${MEM_USED_MB}MB / 共 ${MEM_TOTAL_MB}MB（${MEM_PCT}%，内存吃紧）"
  elif [ "$MEM_PCT" -ge 75 ]; then
    p_warn "内存：已用 ${MEM_USED_MB}MB / 共 ${MEM_TOTAL_MB}MB（${MEM_PCT}%）"
  else
    p_ok "内存：已用 ${MEM_USED_MB}MB / 共 ${MEM_TOTAL_MB}MB（${MEM_PCT}%）"
  fi
else
  p_unk "内存：查不到"
fi

if [ -n "$SWAP_TOTAL_KB" ]; then
  SWAP_TOTAL_MB=$((SWAP_TOTAL_KB/1024))
  if [ "$SWAP_TOTAL_MB" -eq 0 ]; then
    p_warn "交换分区：没有启用 swap（小内存机器容易 OOM，建议加 1~2GB）"
  else
    SWAP_FREE_MB=$((SWAP_FREE_KB/1024))
    SWAP_USED_MB=$((SWAP_TOTAL_MB-SWAP_FREE_MB))
    if [ "$SWAP_TOTAL_MB" -gt 0 ] && [ $((SWAP_USED_MB*100/SWAP_TOTAL_MB)) -ge 60 ]; then
      p_warn "交换分区：已用 ${SWAP_USED_MB}MB / 共 ${SWAP_TOTAL_MB}MB（swap 用得较多，说明物理内存不够）"
    else
      p_ok "交换分区：已用 ${SWAP_USED_MB}MB / 共 ${SWAP_TOTAL_MB}MB"
    fi
  fi
else
  p_unk "交换分区：查不到"
fi

# ---------------------------------------------------------------------------
# 4. 磁盘空间
# ---------------------------------------------------------------------------
section "4/9" "磁盘空间"

DF_OUT="$(df -P -h -x tmpfs -x devtmpfs 2>/dev/null || echo '')"
DF_NEEDS_FILTER=0
if [ -z "$DF_OUT" ]; then
  # 部分系统的 df（如 busybox）不支持 -x，退回不过滤，再按挂载点类型二次筛
  DF_OUT="$(df -P -h 2>/dev/null || echo '')"
  DF_NEEDS_FILTER=1
fi

if [ -n "$DF_OUT" ]; then
  vraw "$DF_OUT"
  DISK_LINE=0
  SEEN_DEV=""
  while IFS='|' read -r dev mp size used avail pct; do
    [ -n "$mp" ] || continue
    case "$mp" in
      /dev*|/sys*|/proc*|/run*|/snap*) continue ;;
      /var/lib/docker/*|/var/lib/containerd/*|*/merged) continue ;;
    esac
    # 单个文件的 bind mount（容器里的 /etc/hosts、/etc/resolv.conf 等）不是分区
    [ -d "$mp" ] || continue
    # 同一块设备挂到多个挂载点时只报一次
    case " $SEEN_DEV " in *" $dev "*) continue ;; esac
    SEEN_DEV="$SEEN_DEV $dev"
    if [ "$DF_NEEDS_FILTER" = "1" ]; then
      FSTYPE="$(awk -v m="$mp" '$2==m {print $3; exit}' /proc/mounts 2>/dev/null || echo '')"
      case "$FSTYPE" in
        tmpfs|devtmpfs|squashfs|proc|sysfs|cgroup|cgroup2|ramfs) continue ;;
      esac
    fi
    num="${pct%\%}"
    case "$num" in ''|*[!0-9]*) continue ;; esac
    DISK_LINE=$((DISK_LINE+1))
    if [ "$num" -ge 90 ]; then
      p_bad "磁盘 ${mp}：已用 ${used} / 共 ${size}（${pct}，空间告急）"
    elif [ "$num" -ge 80 ]; then
      p_warn "磁盘 ${mp}：已用 ${used} / 共 ${size}（${pct}）"
    else
      p_ok "磁盘 ${mp}：已用 ${used} / 共 ${size}（${pct}）"
    fi
  done <<EOF
$(printf '%s\n' "$DF_OUT" | awk 'NR>1 && NF>=6 {print $1"|"$6"|"$2"|"$3"|"$4"|"$5}')
EOF
  [ "$DISK_LINE" -eq 0 ] && p_unk "磁盘空间：查不到可用分区"
else
  p_unk "磁盘空间：查不到（df 命令不可用）"
fi

# ---------------------------------------------------------------------------
# 5. 监听端口
# ---------------------------------------------------------------------------
section "5/9" "监听端口"

# 端口风险判定：输出 "等级|说明"，等级取值 bald / warn / info / ok
check_port_risk() {
  case "$1" in
    23)         printf 'bald|telnet 明文登录端口，绝对不该对外' ;;
    21)         printf 'bald|FTP 明文传输，建议改用 SFTP' ;;
    25)         printf 'warn|SMTP，若不是邮件服务器请关掉，容易被用来发垃圾邮件' ;;
    3306)       printf 'bald|MySQL 数据库，公网能直连等于把库交出去' ;;
    5432)       printf 'bald|PostgreSQL 数据库，同上' ;;
    6379)       printf 'bald|Redis，未授权访问可直接写文件拿 shell' ;;
    27017)      printf 'bald|MongoDB，弱口令和未授权访问重灾区' ;;
    9200|9300)  printf 'bald|Elasticsearch，未授权可读全量数据' ;;
    11211)      printf 'bald|Memcached，可被用来做反射放大攻击' ;;
    2375)       printf 'bald|Docker API（无 TLS），等于把 root 权限交出去' ;;
    2376)       printf 'warn|Docker API（TLS），确认证书配好再对外' ;;
    1433)       printf 'bald|SQL Server，不该对公网开放' ;;
    888|8888)   printf 'bald|宝塔面板 / phpMyAdmin 的默认端口，直接暴露在公网等于留后门' ;;
    5900)       printf 'bald|VNC，弱口令重灾区' ;;
    2049)       printf 'bald|NFS，未授权可挂载全盘' ;;
    22)         printf 'info|SSH，正常，但建议只用密钥登录、必要时改端口' ;;
    80|443)     printf 'ok|网站标准端口' ;;
    *)          printf 'info|业务端口，确认是你要对外提供的服务' ;;
  esac
}

LISTEN_TXT=""
if have ss; then
  vcmd "ss -lntp"
  LISTEN_TXT="$(ss -lntp 2>/dev/null || echo '')"
  [ -z "$LISTEN_TXT" ] && LISTEN_TXT="$(ss -lnt 2>/dev/null || echo '')"
fi
if [ -z "$LISTEN_TXT" ] && have netstat; then
  vcmd "netstat -lntp"
  LISTEN_TXT="$(netstat -lntp 2>/dev/null || echo '')"
  [ -z "$LISTEN_TXT" ] && LISTEN_TXT="$(netstat -lnt 2>/dev/null || echo '')"
fi

EXT_PORTS=""
if [ -n "$LISTEN_TXT" ]; then
  vraw "$LISTEN_TXT"
  EXT_PORTS="$(printf '%s\n' "$LISTEN_TXT" | awk '
    {
      addr=""; proc=""
      if ($1 == "LISTEN") {
        addr = $4
        if (match($0, /"[^"]+"/)) proc = substr($0, RSTART+1, RLENGTH-2)
      } else if ($6 == "LISTEN") {
        addr = $4
        if (NF >= 7) proc = $7
      }
      if (addr == "") next
      if (addr ~ /^127\./) next
      if (addr ~ /^\[::1\]/) next
      if (addr ~ /^\[::ffff:127\./) next
      n = split(addr, a, ":")
      port = a[n]
      if (port !~ /^[0-9]+$/) next
      if (proc == "") proc = "-"
      print port "|" proc
    }' | sort -t'|' -k1,1n 2>/dev/null | awk -F'|' '!seen[$1]++')"
fi

# 没有 ss / netstat 时，直接读 /proc/net/tcp，只取绑在 0.0.0.0 与 :: 上的端口
if [ -z "$EXT_PORTS" ] && [ -r /proc/net/tcp ]; then
  PROC_RAW=""
  if [ -r /proc/net/tcp ]; then
    PROC_RAW="$(awk 'NR>1 && $4=="0A" {
      split($2,a,":");
      la=a[1]; hex=a[2];
      if (la=="00000000" || la=="00000000000000000000000000000000") {
        n=0; h=toupper(hex);
        for (i=1; i<=length(h); i++) { c=index("0123456789ABCDEF", substr(h,i,1)); n=n*16+(c-1) }
        print n
      }
    }' /proc/net/tcp 2>/dev/null)"
  fi
  if [ -r /proc/net/tcp6 ]; then
    PROC_RAW="${PROC_RAW}
$(awk 'NR>1 && $4=="0A" {
      split($2,a,":");
      la=a[1]; hex=a[2];
      if (la=="00000000" || la=="00000000000000000000000000000000") {
        n=0; h=toupper(hex);
        for (i=1; i<=length(h); i++) { c=index("0123456789ABCDEF", substr(h,i,1)); n=n*16+(c-1) }
        print n
      }
    }' /proc/net/tcp6 2>/dev/null)"
  fi
  EXT_PORTS="$(printf '%s\n' "$PROC_RAW" | grep -E '^[0-9]+$' | sort -n -u | sed 's/$/|-/')"
  [ -n "$EXT_PORTS" ] && note "（本机没有 ss / netstat，端口列表读自 /proc/net/tcp，看不到进程名）"
fi

if [ -z "$EXT_PORTS" ]; then
  if have ss || have netstat || [ -r /proc/net/tcp ]; then
    p_ok "对外监听端口：没有检测到对外监听的 TCP 端口"
  else
    p_unk "对外监听端口：查不到（ss / netstat / /proc/net/tcp 都不可用）"
  fi
else
  PORT_N="$(printf '%s\n' "$EXT_PORTS" | grep -c .)"
  PORT_LIST=""
  PORT_BAD_MSG=""
  PORT_WARN_MSG=""
  while IFS='|' read -r p proc; do
    [ -n "$p" ] || continue
    if [ "$proc" = "-" ] || [ -z "$proc" ]; then
      PORT_LIST="${PORT_LIST}${PORT_LIST:+、}${p}"
    else
      PORT_LIST="${PORT_LIST}${PORT_LIST:+、}${p}(${proc})"
    fi
    RISK="$(check_port_risk "$p")"
    LV="${RISK%%|*}"; MSG="${RISK#*|}"
    case "$LV" in
      bald) PORT_BAD_MSG="${PORT_BAD_MSG}${PORT_BAD_MSG:+；}${p} 端口：${MSG}" ;;
      warn) PORT_WARN_MSG="${PORT_WARN_MSG}${PORT_WARN_MSG:+；}${p} 端口：${MSG}" ;;
    esac
  done <<EOF
$EXT_PORTS
EOF

  if [ -n "$PORT_BAD_MSG" ]; then
    p_bad "有不该对外的端口：${PORT_BAD_MSG}"
  elif [ -n "$PORT_WARN_MSG" ]; then
    p_warn "对外端口需要留意：${PORT_WARN_MSG}"
  else
    p_ok "对外监听端口共 ${PORT_N} 个，没有明显的危险端口"
  fi
  note "对外监听清单：${PORT_LIST}"
  note "只列出对外（0.0.0.0 / ::）的 TCP 监听；只听 127.0.0.1 的本机服务不在其中"
fi

# ---------------------------------------------------------------------------
# 6. 时间同步
# ---------------------------------------------------------------------------
section "6/9" "时间同步"

TIME_SYNC_RESULT=""
if have timedatectl; then
  vcmd "timedatectl show"
  TD_OUT="$(timedatectl show 2>/dev/null || echo '')"
  vraw "$TD_OUT"
  if [ -n "$TD_OUT" ]; then
    SYNCED="$(printf '%s\n' "$TD_OUT" | sed -n 's/^NTPSynchronized=//p')"
    NTPON="$(printf '%s\n' "$TD_OUT" | sed -n 's/^NTP=//p')"
    if [ "$SYNCED" = "yes" ]; then
      p_ok "系统时间：已与时间服务器同步"
      TIME_SYNC_RESULT="ok"
    elif [ "$NTPON" = "yes" ]; then
      p_warn "系统时间：时间同步服务开着，但当前尚未同步成功"
      TIME_SYNC_RESULT="warn"
    else
      p_bad "系统时间：没有开启自动对时（证书校验、日志时间都可能出错）"
      TIME_SYNC_RESULT="bad"
    fi
  fi
fi

if [ -z "$TIME_SYNC_RESULT" ]; then
  if have chronyc; then
    CH_OUT="$(chronyc tracking 2>/dev/null || echo '')"
    vraw "$CH_OUT"
    if printf '%s' "$CH_OUT" | grep -qi 'Leap status.*Normal'; then
      p_ok "系统时间：chrony 已同步"
    else
      p_warn "系统时间：chrony 存在但未确认同步"
    fi
    TIME_SYNC_RESULT="checked"
  elif have ntpq; then
    NQ_OUT="$(ntpq -p 2>/dev/null || echo '')"
    vraw "$NQ_OUT"
    if printf '%s' "$NQ_OUT" | grep -q '^\*'; then
      p_ok "系统时间：ntpd 已同步"
    else
      p_warn "系统时间：ntpd 存在但未确认同步"
    fi
    TIME_SYNC_RESULT="checked"
  elif pgrep -x ntpd >/dev/null 2>&1 || pgrep -x chronyd >/dev/null 2>&1; then
    p_ok "系统时间：ntpd / chronyd 进程在运行（具体同步状态需要用 chronyc 或 ntpq 看）"
    TIME_SYNC_RESULT="checked"
  else
    p_unk "系统时间：查不到（timedatectl / chronyc / ntpq 都不可用）"
  fi
fi

# ---------------------------------------------------------------------------
# 7. 防火墙
# ---------------------------------------------------------------------------
section "7/9" "防火墙"

FW_ACTIVE=0
FW_REPORTED=0
# FW_MGR：真正「在管」的那套（ufw / firewalld / nftables / iptables）。
# 跟 FW_TOOL 是两码事——FW_TOOL 记的是「装了哪个」（ufw 优先），
# 生产机上常见「ufw 装着但 inactive、实际由 nftables 在管」，
# 这时若拿 FW_TOOL 去说「已在用 ufw」，等于告诉用户两套规则体系的错答案。
# 规矩：凡把 FW_ACTIVE 置 1 的分支，都必须同时给 FW_MGR 赋值。
FW_MGR=""
# 装了但没启用的，先只记状态，不急着下结论：
# 一台机器完全可以 ufw 装着没开、却用 nft / iptables 在管，
# 老版本在 ufw 那条分支就把 FW_REPORTED 置 1，后面的 nft、iptables 全被跳过，
# 会把「明明有防火墙」判成裸奔。
UFW_OFF=0
FD_OFF=0

# IPv6 到底在这台机器上跑没跑：内核没禁用、且有 v6 地址才算开着。
# 判这一项是为了区分两种完全不同的情形：
#   没开 IPv6 —— v6 侧没有过滤规则是正常的，不该报警；
#   开着 IPv6 却只有 v4 规则 —— v6 方向对外敞开，必须点出来。
IPV6_ON=0
# 注意别用 [ -s /proc/net/if_inet6 ]：/proc 下文件的 stat 大小恒为 0，
# -s 永远判假，会把开了 IPv6 的机器认成没开，IPv6 敞口被漏掉。只能读内容判空。
if [ "$(cat /proc/sys/net/ipv6/conf/all/disable_ipv6 2>/dev/null)" = "0" ] \
   && [ -n "$(cat /proc/net/if_inet6 2>/dev/null)" ]; then
  IPV6_ON=1
fi

if have ufw; then
  UFW_OUT="$(ufw status 2>/dev/null || echo '')"
  vraw "$UFW_OUT"
  if printf '%s' "$UFW_OUT" | grep -qi 'Status: active'; then
    FW_ACTIVE=1
    FW_MGR="ufw"
    RULE_N="$(printf '%s\n' "$UFW_OUT" | grep -c '^\[\|ALLOW\|DENY')"
    p_ok "防火墙：ufw 已启用（约 ${RULE_N} 条规则）"
  elif printf '%s' "$UFW_OUT" | grep -qi 'Status: inactive'; then
    UFW_OFF=1
  fi
fi

if [ "$FW_ACTIVE" = "0" ] && have firewall-cmd; then
  FD_STATE="$(firewall-cmd --state 2>/dev/null || echo '')"
  vraw "$FD_STATE"
  if [ "$FD_STATE" = "running" ]; then
    FW_ACTIVE=1
    FW_MGR="firewalld"
    FD_PORTS="$(firewall-cmd --list-ports 2>/dev/null || echo '')"
    p_ok "防火墙：firewalld 已启用（放行端口：${FD_PORTS:-无}）"
  else
    FD_OFF=1
  fi
fi

if [ "$FW_ACTIVE" = "0" ] && [ "$FW_REPORTED" = "0" ] && have nft; then
  # 老版本按「行里有 accept/drop/reject」计数、再 grep -v f2b- 剔除，实际剔不掉：
  # fail2ban 的链名只出现在 "chain f2b-sshd {" 这一行，链里的规则行长这样
  #   ip saddr 182.43.221.112 counter packets 39 bytes 12664 reject
  # 行里根本没有 f2b- 字样，一百多条封禁规则全被算成防火墙规则，数字虚高、结论跟着错。
  # Docker 同理：规则行只写 iifname "docker0"，不写 DOCKER。
  # 改成先确认「这一行属于哪个链」，按链块整块剔除，只剔两类：
  #   容器转发链、fail2ban 封禁链
  # 其余一律算真实防火墙规则 —— 这里不写死任何面板：宝塔的 BT 链、1Panel 自建链、
  # aaPanel、cPanel / csf 的链都正常计入；机器上压根没有面板，同样正常。
  NFT_RAW="$(nft list ruleset 2>/dev/null || echo '')"
  vraw "$NFT_RAW"
  NFT_STAT=""
  if [ -n "$NFT_RAW" ]; then
    NFT_STAT="$(printf '%s\n' "$NFT_RAW" | awk '
      /^[ \t]*table[ \t]/ { ch=""; fam=""; if (match($0, /table[ \t]+[a-zA-Z0-9]+/)) { fam=substr($0, RSTART, RLENGTH); sub(/table[ \t]+/,"",fam) } next }
      /^[ \t]*chain[ \t]/ { c=$0; sub(/.*chain[ \t]+/,"",c); sub(/[ \t{].*/,"",c); ch=c; next }
      /^[ \t]*(set|map|element|elements)[ \t]/ { next }
      {
        ln=$0; sub(/^[ \t]+/,"",ln); sub(/[ \t]+$/,"",ln)
        if (ln=="") next
        if (ln ~ /^type[ \t]/) {
          if (ln ~ /hook[ \t]+input/) {
            if (match(ln, /policy[ \t]+[a-zA-Z]+/)) {
              p=substr(ln, RSTART, RLENGTH); sub(/policy[ \t]+/,"",p)
            } else { p="none" }
            if (fam=="ip6") { pols6=pols6","p }
            else if (fam=="inet") { pols4=pols4","p; pols6=pols6","p }
            else { pols4=pols4","p }
          }
          next
        }
        if (ln !~ /(accept|drop|reject|jump|goto)/) next
        if (ch ~ /^f2b-/) { ban++; next }
        if (ch ~ /^(DOCKER|docker|CNI|cni|cali|KUBE-|FLANNEL|flannel|BR-[0-9a-f])/) { ctr++; next }
        if (ln ~ /("docker0"|"veth|"br-[0-9a-f]|"cni0"|"cali|"flannel)/) { ctr++; next }
        real++
        if (ln ~ /(drop|reject)/) { rdrop++ }
      }
      END {
        if (pols4=="") { pols4="none" } else { sub(/^,/,"",pols4) }
        if (pols6=="") { pols6="none" } else { sub(/^,/,"",pols6) }
        printf "%s %s %d %d %d %d\n", pols4, pols6, real, ban, ctr, rdrop
      }
    ')"
  fi

  NFT_POLS4="none"; NFT_POLS6="none"
  NFT_REAL=0; NFT_BAN=0; NFT_CTR=0; NFT_RDROP=0
  if [ -n "$NFT_STAT" ]; then
    read -r NFT_POLS4 NFT_POLS6 NFT_REAL NFT_BAN NFT_CTR NFT_RDROP <<EOF
$NFT_STAT
EOF
  fi
  NFT_POLS4="${NFT_POLS4:-none}"; NFT_POLS6="${NFT_POLS6:-none}"
  NFT_REAL="${NFT_REAL:-0}"; NFT_BAN="${NFT_BAN:-0}"
  NFT_CTR="${NFT_CTR:-0}"; NFT_RDROP="${NFT_RDROP:-0}"
  NFT_TAIL=""
  if [ "$NFT_BAN" -gt 0 ] 2>/dev/null || [ "$NFT_CTR" -gt 0 ] 2>/dev/null; then
    NFT_TAIL="（已剔 fail2ban 封禁 ${NFT_BAN} 条、容器转发 ${NFT_CTR} 条）"
  fi

  # 判据不再靠「规则条数 > 0」：条数说明不了到底拦不拦。
  # 真正决定生死的是 input 这条钩子链的默认策略。
  #
  # 1.3.5 修正：原来把所有表的 policy 拼成一个串，只要命中 drop 就算在管，
  # 「IPv4 表 DROP、IPv6 表 ACCEPT」这种半开门会被判成绿勾。现在按族分开判：
  #   NFT4_ON / NFT6_ON  = 该族 input 钩子链默认策略是 DROP 或 REJECT
  #   NFT4_SEEN / NFT6_SEEN = 是否存在该族的过滤表（区分「没开 v6」和「v6 没设防」）
  NFT4_ON=0; NFT6_ON=0; NFT4_SEEN=0; NFT6_SEEN=0
  case "$NFT_POLS4" in none|"") NFT4_SEEN=0 ;; *) NFT4_SEEN=1 ;; esac
  case "$NFT_POLS6" in none|"") NFT6_SEEN=0 ;; *) NFT6_SEEN=1 ;; esac
  case "$NFT_POLS4" in *drop*|*reject*) NFT4_ON=1 ;; esac
  case "$NFT_POLS6" in *drop*|*reject*) NFT6_ON=1 ;; esac

  if [ "$NFT4_ON" = "1" ] && [ "$NFT6_ON" = "1" ]; then
    FW_ACTIVE=1
    FW_MGR="nftables"
    p_ok "防火墙：nftables 在管，IPv4 与 IPv6 的 input 默认策略都是 DROP，另有 ${NFT_REAL} 条放行规则${NFT_TAIL}"
  elif [ "$NFT4_ON" = "1" ] && [ "$NFT6_SEEN" = "1" ]; then
    FW_ACTIVE=1
    FW_MGR="nftables"
    p_warn "防火墙：nftables 只关住了 IPv4（input 默认 DROP，另有 ${NFT_REAL} 条放行规则），IPv6 那张表的 input 默认策略是 accept，v6 方向对外是开着的${NFT_TAIL}"
  elif [ "$NFT4_ON" = "1" ] && [ "$IPV6_ON" = "1" ]; then
    FW_ACTIVE=1
    FW_MGR="nftables"
    p_warn "防火墙：nftables 只覆盖 IPv4（input 默认 DROP，另有 ${NFT_REAL} 条放行规则），这台机器 IPv6 是启用状态但整套 ruleset 里没有任何 v6 表，v6 方向对外是开着的${NFT_TAIL}"
  elif [ "$NFT4_ON" = "1" ]; then
    FW_ACTIVE=1
    FW_MGR="nftables"
    p_ok "防火墙：nftables 在管，input 默认策略是 DROP，另有 ${NFT_REAL} 条放行规则（本机未启用 IPv6，无需 v6 规则）${NFT_TAIL}"
  elif [ "$NFT6_ON" = "1" ]; then
    FW_ACTIVE=1
    FW_MGR="nftables"
    p_warn "防火墙：只有 IPv6 被 nftables 关住了，IPv4 的 input 默认策略是 accept，v4 方向对外是开着的${NFT_TAIL}"
  elif [ "$NFT_RDROP" -gt 0 ] 2>/dev/null; then
    FW_ACTIVE=1
    FW_MGR="nftables"
    p_warn "防火墙：nftables 有 ${NFT_REAL} 条规则，但 input 默认策略是 accept，只靠其中 ${NFT_RDROP} 条 drop 规则兜底（漏一条就是对外开门）${NFT_TAIL}"
  elif [ "$NFT_REAL" -gt 0 ] 2>/dev/null; then
    FW_REPORTED=1
    p_bad "防火墙：nftables 有 ${NFT_REAL} 条规则，但 input 默认策略是 accept、里面也没有 drop 兜底，实际等于没拦${NFT_TAIL}"
  else
    note "nftables 里没有正在生效的过滤规则${NFT_TAIL}"
  fi
fi

if [ "$FW_ACTIVE" = "0" ] && [ "$FW_REPORTED" = "0" ] && have iptables; then
  IPT_ALL="$(iptables -S 2>/dev/null || echo '')"
  vraw "$IPT_ALL"
  # 统计前先把两类「其实不是防火墙」的规则剔掉：
  #   f2b-*：fail2ban 自己写的封禁规则
  #   DOCKER / DOCKER-USER / docker0 / br-* / veth：Docker 守护进程自动加的转发和 NAT 规则
  # 判据跟 nft 统一：看 INPUT 链的默认策略，不再靠「条数 > 3」这种拍脑袋的阈值
  # （手动敲一条规则就能过线，机器上只跑 Docker 也可能过线，跟装没装防火墙没关系）。
  IPT_F2B="$(printf '%s\n' "$IPT_ALL" | grep '^-A' | grep -c 'f2b-')"
  IPT_CTR="$(printf '%s\n' "$IPT_ALL" | grep '^-A' | grep -v 'f2b-' | grep -c -e 'DOCKER' -e 'docker0' -e 'br-' -e 'veth')"
  IPT_REAL="$(printf '%s\n' "$IPT_ALL" | grep '^-A' | grep -v 'f2b-' | grep -v -e 'DOCKER' -e 'docker0' -e 'br-' -e 'veth' | wc -l | tr -d ' ')"
  IPT_POL="$(printf '%s\n' "$IPT_ALL" | grep '^-P INPUT' | awk '{print $3}')"
  IPT_DROP="$(printf '%s\n' "$IPT_ALL" | grep '^-A INPUT' | grep -c -e '-j DROP' -e '-j REJECT')"
  IPT_F2B="${IPT_F2B:-0}"; IPT_CTR="${IPT_CTR:-0}"; IPT_REAL="${IPT_REAL:-0}"
  IPT_POL="${IPT_POL:-UNKNOWN}"; IPT_DROP="${IPT_DROP:-0}"
  IPT_TAIL=""
  if [ "$IPT_F2B" -gt 0 ] 2>/dev/null || [ "$IPT_CTR" -gt 0 ] 2>/dev/null; then
    IPT_TAIL="（已剔 fail2ban 封禁 ${IPT_F2B} 条、容器转发 ${IPT_CTR} 条）"
  fi
  case "$IPT_POL" in
    DROP|REJECT)
      FW_ACTIVE=1
      FW_MGR="iptables"
      # 1.3.5 修正：这一段原来只读 iptables -S，那是纯 IPv4，
      # 「v4 关了门、v6 全开」照样给绿勾。这里把 ip6tables 的 INPUT 策略一并读进来判。
      IPT6_POL=""; IPT6_ON=0
      if have ip6tables; then
        IPT6_ALL="$(ip6tables -S 2>/dev/null || echo '')"
        vraw "$IPT6_ALL"
        IPT6_POL="$(printf '%s\n' "$IPT6_ALL" | grep '^-P INPUT' | awk '{print $3}')"
      fi
      case "${IPT6_POL:-}" in DROP|REJECT) IPT6_ON=1 ;; esac
      if [ "$IPT6_ON" = "1" ]; then
        p_ok "防火墙：iptables 在管，IPv4 与 IPv6 的 INPUT 默认策略都是 DROP，另有 ${IPT_REAL} 条自建规则${IPT_TAIL}"
      elif [ "$IPV6_ON" = "0" ]; then
        p_ok "防火墙：iptables 在管，INPUT 默认策略是 ${IPT_POL}，另有 ${IPT_REAL} 条自建规则（本机未启用 IPv6，无需 v6 规则）${IPT_TAIL}"
      elif [ -n "${IPT6_POL:-}" ]; then
        p_warn "防火墙：iptables 只关住了 IPv4（INPUT 默认 ${IPT_POL}，另有 ${IPT_REAL} 条自建规则），IPv6 的 INPUT 默认策略是 ${IPT6_POL}，v6 方向对外是开着的${IPT_TAIL}"
      else
        p_warn "防火墙：iptables 只关住了 IPv4（INPUT 默认 ${IPT_POL}，另有 ${IPT_REAL} 条自建规则），这台机器 IPv6 是启用状态但查不到 v6 侧策略（可能没装 ip6tables 或权限不够），v6 方向请自己确认${IPT_TAIL}"
      fi
      ;;
    *)
      if [ "$IPT_DROP" -gt 0 ] 2>/dev/null; then
        FW_ACTIVE=1
        FW_MGR="iptables"
        p_warn "防火墙：iptables 有 ${IPT_REAL} 条自建规则，但 INPUT 默认策略是 ACCEPT，只靠其中 ${IPT_DROP} 条 DROP 规则兜底（漏一条就是对外开门）${IPT_TAIL}"
      elif [ "$IPT_F2B" -gt 0 ] 2>/dev/null; then
        FW_REPORTED=1
        p_bad "防火墙：只找到 fail2ban 自动写的 ${IPT_F2B} 条封禁规则，没有真正在用的防火墙（端口对外基本是开放的）"
      elif [ "$IPT_REAL" -gt 0 ] 2>/dev/null; then
        FW_REPORTED=1
        p_bad "防火墙：iptables 有 ${IPT_REAL} 条规则，但 INPUT 默认策略是 ACCEPT、里面也没有 DROP 兜底，实际等于没拦${IPT_TAIL}"
      fi
      ;;
  esac
fi

if [ "$FW_ACTIVE" = "0" ] && [ "$FW_REPORTED" = "0" ]; then
  if [ "$UFW_OFF" = "1" ]; then
    p_bad "防火墙：ufw 已安装但没启用，nftables / iptables 那边也没有在管的策略（端口对外裸奔）"
  elif [ "$FD_OFF" = "1" ]; then
    p_bad "防火墙：firewalld 已安装但没运行，nftables / iptables 那边也没有在管的策略（端口对外裸奔）"
  elif [ -z "${FW_TOOL:-}" ]; then
    # 一条防火墙命令都没装，这跟有没有 root 无关，结论是确定的，统一标「有问题」
    p_bad "防火墙：没有任何防火墙（ufw / firewalld / nftables / iptables 一个都没装，端口对外基本敞开）"
  elif [ "$IS_ROOT" = "0" ]; then
    p_unk "防火墙：这次确认不了，因为不是 root，nft / iptables / ip6tables 的策略一条都读不到（加 sudo 重跑才能给结论）"
  elif [ "$SUPPORT_LEVEL" = "whitelisted" ]; then
    p_bad "防火墙：没有检测到已启用的防火墙"
  else
    # 非白名单系统（Alpine / 陌生发行版）可能用 awall、firehol 等方案，不乱下结论
    p_unk "防火墙：没有识别到 ufw / firewalld / nftables / iptables 在用，若你用了其他方案（awall 等）请自行确认"
  fi
fi

if [ "$IS_ROOT" = "0" ] && [ "$FW_ACTIVE" = "1" ]; then
  note "防火墙这项只看到了半张脸：非 root 下 nft、ip6tables 的规则和默认策略可能读不全，IPv6 方向最容易漏判，要准的结论就加 sudo 重跑"
fi

# ---------------------------------------------------------------------------
# 8. 防爆破 fail2ban
# ---------------------------------------------------------------------------
section "8/9" "防爆破 fail2ban"

F2B_STATE="none"
if ! have fail2ban-client; then
  p_warn "fail2ban：没有安装（SSH 密码爆破没有任何拦截）"
  F2B_STATE="missing"
else
  F2B_RUN=0
  if have systemctl && systemctl is-active --quiet fail2ban 2>/dev/null; then
    F2B_RUN=1
  elif pgrep -x fail2ban-server >/dev/null 2>&1; then
    F2B_RUN=1
  fi

  if [ "$F2B_RUN" = "0" ]; then
    p_bad "fail2ban：已安装但没有运行（等于没装）"
    F2B_STATE="stopped"
  else
    F2B_STATE="running"
    F2B_ALL="$(fail2ban-client status 2>/dev/null || echo '')"
    vraw "$F2B_ALL"
    JAILS="$(printf '%s\n' "$F2B_ALL" | sed -n 's/.*Jail list:[[:space:]]*//p' | tr -d '\r' | tr ',' ' ' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    if [ -z "$JAILS" ]; then
      p_warn "fail2ban：正在运行，但一个监控规则（jail）都没有配置"
    else
      p_ok "fail2ban：正在运行，监控规则：${JAILS}"
      for j in $JAILS; do
        JS="$(fail2ban-client status "$j" 2>/dev/null || echo '')"
        vraw "$JS"
        CB="$(printf '%s\n' "$JS" | sed -n 's/.*Currently banned:[[:space:]]*//p' | tr -dc '0-9')"
        TB="$(printf '%s\n' "$JS" | sed -n 's/.*Total banned:[[:space:]]*//p' | tr -dc '0-9')"
        CB="${CB:-0}"; TB="${TB:-0}"
        if [ "$CB" -gt 0 ] 2>/dev/null; then
          p_ok "${j}：正在拦截爆破，当前封禁 ${CB} 个 IP，累计封禁 ${TB} 次"
        else
          p_ok "${j}：当前没有封禁 IP，累计封禁 ${TB} 次"
        fi
      done
      if ! printf '%s\n' "$F2B_ALL" | grep -q sshd; then
        note "提示：没有看到 sshd 规则，SSH 的爆破可能仍未被拦截"
      fi
    fi
  fi
fi

# ---------------------------------------------------------------------------
# 9. 系统更新
# ---------------------------------------------------------------------------
section "9/9" "系统更新"

UPD_LIST=""
UPD_COUNT=""
SEC_COUNT=""

if [ "$PKG" = "apt" ]; then
  vcmd "apt-get -s upgrade"
  UPD_RAW="$(timeout 40 apt-get -s -o Debug::NoLocking=1 upgrade 2>/dev/null || echo '')"
  if [ -n "$UPD_RAW" ]; then
    UPD_LIST="$(printf '%s\n' "$UPD_RAW" | grep '^Inst ' | awk '{print $2}')"
    UPD_COUNT="$(printf '%s\n' "$UPD_LIST" | grep -c . )"
    SEC_COUNT="$(printf '%s\n' "$UPD_RAW" | grep '^Inst ' | grep -ci 'security')"
    vraw "$(printf '%s\n' "$UPD_RAW" | grep '^Inst ' | head -20)"
  fi
elif [ "$PKG" = "dnf" ] || [ "$PKG" = "yum" ]; then
  vcmd "$PKG check-update"
  UPD_RAW="$(timeout 60 "$PKG" -q check-update 2>/dev/null || echo '')"
  if [ -n "$UPD_RAW" ]; then
    UPD_LIST="$(printf '%s\n' "$UPD_RAW" | grep -E '^[a-zA-Z0-9]' | awk '{print $1}' | sed 's/\.[^.]*$//' | sort -u)"
    UPD_COUNT="$(printf '%s\n' "$UPD_LIST" | grep -c . )"
    SEC_COUNT="$(timeout 90 "$PKG" --security -q check-update 2>/dev/null | grep -E '^[a-zA-Z0-9]' | awk '{print $1}' | sed 's/\.[^.]*$//' | sort -u | grep -c . )"
    vraw "$(printf '%s\n' "$UPD_RAW" | grep -E '^[a-zA-Z0-9]' | head -20)"
  fi
elif [ "$PKG" = "apk" ]; then
  vcmd "apk version -l '<'"
  UPD_RAW="$(timeout 40 apk version -l '<' 2>/dev/null || echo '')"
  if [ -n "$UPD_RAW" ]; then
    UPD_LIST="$(printf '%s\n' "$UPD_RAW" | grep '<' | awk '{print $1}')"
    UPD_COUNT="$(printf '%s\n' "$UPD_LIST" | grep -c . )"
    vraw "$(printf '%s\n' "$UPD_RAW" | head -20)"
  fi
fi

if [ -z "$UPD_COUNT" ]; then
  p_unk "可更新软件包：查不到（包管理器列表未就绪或缺权限）"
elif [ "$UPD_COUNT" -eq 0 ] 2>/dev/null; then
  p_ok "可更新软件包：没有待更新的包"
else
  # 口径统一：安全数不会超过总数，普通数 = 总数 - 安全数，三个数字必须自己算得平
  SEC_N="${SEC_COUNT:-0}"
  case "$SEC_N" in ''|*[!0-9]*) SEC_N=0 ;; esac
  if [ "$SEC_N" -gt "$UPD_COUNT" ] 2>/dev/null; then SEC_N="$UPD_COUNT"; fi
  PLAIN_N=$((UPD_COUNT - SEC_N))
  if [ "$SEC_N" -gt 0 ] 2>/dev/null; then
    p_warn "可更新软件包：共 ${UPD_COUNT} 个 = 安全更新 ${SEC_N} 个（建议升级）+ 普通更新 ${PLAIN_N} 个"
  else
    p_ok "可更新软件包：共 ${UPD_COUNT} 个，全是普通更新（没有安全更新）"
  fi

  KEY_UPD="$(printf '%s\n' "$UPD_LIST" | grep -iE '^(linux-image|linux-headers|linux-generic|linux-modules|kernel|nginx|mariadb|mysql|redis|docker|docker-ce|containerd|php|openssl|libssl|openssh|glibc|libc6|bash)' | head -8 | tr '\n' ' ')"
  if [ -n "$KEY_UPD" ]; then
    note "需要留意的关键更新：${KEY_UPD}（都算在上面 ${UPD_COUNT} 个里面，不是另外的）"
  fi

  if [ "$UPD_COUNT" -gt 80 ] 2>/dev/null; then
    p_warn "待更新包数量偏多（${UPD_COUNT} 个），说明这台机器很久没打补丁了"
  fi
fi

note "以上只是体检。要真升级，得加 --fix 进去选「装补丁」，而且升级前会先问你一遍"

# ---------------------------------------------------------------------------
# 附加项：Docker 与容器（不计入 9 项编号）
# ---------------------------------------------------------------------------
section "附加" "Docker 与容器"

if ! have docker; then
  p_ok "Docker：没有安装（不需要关注）"
else
  DOCKER_VER="$(docker --version 2>/dev/null | sed 's/^Docker version //;s/,.*//' || echo '')"
  D_RUN=0
  if docker info >/dev/null 2>&1; then
    D_RUN=1
  fi

  if [ "$D_RUN" = "0" ]; then
    p_bad "Docker：已安装（${DOCKER_VER:-版本查不到}）但守护进程没在运行，或当前用户无权访问"
  else
    p_ok "Docker：运行中（版本 ${DOCKER_VER:-查不到}）"

    C_ALL="$(docker ps -aq 2>/dev/null | wc -l | tr -d ' ')"
    C_UP="$(docker ps -q 2>/dev/null | wc -l | tr -d ' ')"
    C_BAD="$(docker ps -a --format '{{.Status}}' 2>/dev/null | grep -cE '^(Exited|Restarting|Dead)' || echo 0)"
    vraw "$(docker ps -a --format '{{.Names}} | {{.Status}}' 2>/dev/null | head -20)"

    if [ "${C_ALL:-0}" -eq 0 ] 2>/dev/null; then
      p_ok "容器：没有任何容器"
    else
      if [ "${C_UP:-0}" -gt 0 ] 2>/dev/null; then
        p_ok "容器：共 ${C_ALL} 个，运行中 ${C_UP} 个"
      else
        p_bad "容器：共 ${C_ALL} 个，但一个都没在运行"
      fi
      if [ "${C_BAD:-0}" -gt 0 ] 2>/dev/null; then
        p_warn "容器：有 ${C_BAD} 个处于退出或异常重启状态"
      fi
      NO_POLICY="$(docker ps -aq --format '{{.Names}}' 2>/dev/null | while read -r cn; do
        [ -n "$cn" ] || continue
        pol="$(docker inspect "$cn" --format '{{.HostConfig.RestartPolicy.Name}}' 2>/dev/null || echo '')"
        [ "$pol" = "no" ] && printf '%s ' "$cn"
      done)"
      if [ -n "${NO_POLICY:-}" ]; then
        p_warn "容器：以下容器没有设置自动重启，服务器重启后不会自己起来：${NO_POLICY}"
      else
        p_ok "容器：所有容器都设置了自动重启策略"
      fi
    fi

    IMG_N="$(docker images -q 2>/dev/null | sort -u | wc -l | tr -d ' ')"
    [ -n "$IMG_N" ] && note "本机镜像数量：${IMG_N} 个（长期不用的可以 docker image prune 清理）"
  fi
fi

# ===========================================================================
#  安全组提示（不属于体检项，不计入统计）
# ===========================================================================
printf '\n'
printf '%s\n' "----------------------------------------------------------------"
printf '%s%s%s\n' "$C_YELLOW" "  ⚠️  本脚本管不到云厂商控制台的安全组，请自己去控制台核对开放端口" "$C_RESET"
printf '%s\n' "----------------------------------------------------------------"

# ===========================================================================
#  体检小结
# ===========================================================================
printf '\n%s==============================================================%s\n' "$C_BOLD" "$C_RESET"
printf '%s  体 检 小 结%s\n' "$C_BOLD" "$C_RESET"
printf '%s==============================================================%s\n' "$C_BOLD" "$C_RESET"

printf '  %s 通过 %d 项      %s 注意 %d 项      %s 有问题 %d 项      %s 查不到 %d 项\n' \
  "$ICON_OK" "$N_OK" "$ICON_WARN" "$N_WARN" "$ICON_BAD" "$N_BAD" "$ICON_UNK" "$N_UNK"

if [ "${#BAD_LIST[@]}" -gt 0 ]; then
  printf '\n  %s最需要先处理的一件事：%s\n' "$C_RED" "$C_RESET"
  printf '    1. %s\n' "${BAD_LIST[0]}"
  if [ "$N_BAD" -gt 1 ]; then
    printf '       （另外还有 %d 项有问题，见上面各项检查）\n' "$((N_BAD-1))"
  fi
elif [ "$N_WARN" -gt 0 ]; then
  printf '\n  %s有几项需要注意，最值得先看的一条：%s\n' "$C_YELLOW" "$C_RESET"
  printf '    1. %s\n' "${ISSUES[0]}"
  if [ "$N_WARN" -gt 1 ]; then
    printf '       （另外还有 %d 项注意，见上面各项检查）\n' "$((N_WARN-1))"
  fi
else
  printf '\n  %s各项检查都正常，这台机器状态不错。%s\n' "$C_GREEN" "$C_RESET"
fi

if [ "$N_UNK" -gt 0 ]; then
  printf '\n  %s有 %d 项查不到，多数是权限不足或系统缺少对应命令，用 sudo 重跑通常能看到。%s\n' \
    "$C_DIM" "$N_UNK" "$C_RESET"
fi

# 计数口径：9 项是「检查大项」，一个大项里可能给出好几条结论，
# 所以上面四个数字加起来会大于 9，不是漏算也不是重复算。
printf '\n  %s口径：9 项指检查大项（系统信息、端口、防火墙……），一个大项里可能给出好几条结论；%s\n' \
  "$C_DIM" "$C_RESET"
printf '  %s上面那四个数字是按「每条结论」数的，加起来多于 9 属正常。%s\n' "$C_DIM" "$C_RESET"

# 边界声明：这一段固定不打折，别为了让输出好看删掉。
# 全部通过只说明本机这些项没查出问题，不等于「公网访问已安全」。
# 措辞按 1.3.5 修完后的真实能力写：IPv4 / IPv6 两侧都看了，
# 但云安全组、上游 ACL、Web 应用层这几层脚本根本碰不到。
printf '\n  %s提示：以上结论只覆盖本机防火墙策略（IPv4 与 IPv6 两侧）和本机配置，%s\n' \
  "$C_YELLOW" "$C_RESET"
printf '  %s不含云厂商安全组、上游 ACL 和 Web 应用层。全部通过只代表本机基础防护到位，%s\n' \
  "$C_YELLOW" "$C_RESET"
printf '  %s不代表公网访问已经收口。%s\n' "$C_YELLOW" "$C_RESET"

# ===========================================================================
#  修复模式实现（v1.2.1）
#  规矩：每条命令先打印并说明用途 → 备份配置 → 问「确认执行？[y/N]」
#        → 执行 → 验证服务活着且 SSH 端口还在听 → 不过就自动回滚并说明原因
# ===========================================================================
FIX_BACKUP_ROOT="${HOME:-/root}/server-ti-jian-backup"
BACKUP_DIR=""
SSH_PORT=""
ALLOW_PORTS=""
OTHER_PORTS=""
SKIP_PORTS=""

fx_step() {
  # $1 = 命令原文   $2 = 括号里的人话
  printf '    %s$ %s%s\n      （%s）\n' "$C_CYAN" "$1" "$C_RESET" "$2"
}

fx_confirm() {
  printf '\n  确认执行？[y/N] '
  FX_ANS=""
  read -r FX_ANS || FX_ANS=""
  case "${FX_ANS:-}" in
    y|Y|yes|YES) return 0 ;;
    *) printf '  已取消，什么都没做。\n'; return 1 ;;
  esac
}

fx_need_root() {
  if [ "$IS_ROOT" = "1" ]; then return 0; fi
  printf '  %s修复必须用 root 跑：sudo bash server-ti-jian.sh --fix%s\n' "$C_YELLOW" "$C_RESET"
  return 1
}

fx_backup_dir() {
  BACKUP_DIR="$FIX_BACKUP_ROOT/$(date '+%Y%m%d-%H%M%S')"
  if mkdir -p "$BACKUP_DIR" 2>/dev/null; then
    printf '  备份目录：%s（想手动还原，东西都在这儿）\n' "$BACKUP_DIR"
    return 0
  fi
  BACKUP_DIR=""
  printf '  %s备份目录建不起来（%s），为安全起见不做任何修改。%s\n' "$C_RED" "$FIX_BACKUP_ROOT" "$C_RESET"
  return 1
}

fx_backup_cleanup() {
  # 在「确认执行？」那一步按了 N：这次什么都不会改，刚建出来的备份目录若是空的就删掉，
  # 免得 ~/server-ti-jian-backup 下面攒一堆空目录。里面已经有记录的（比如 UFW 状态、
  # dpkg 已装包清单）不动，留着能对账。
  [ -n "${BACKUP_DIR:-}" ] || return 0
  [ -d "$BACKUP_DIR" ] || return 0
  if [ -z "$(ls -A "$BACKUP_DIR" 2>/dev/null)" ]; then
    rmdir "$BACKUP_DIR" 2>/dev/null && printf '  已取消，顺手删掉刚才建的空备份目录 %s\n' "$BACKUP_DIR"
  else
    printf '  已取消，本次不会改动系统；备份目录里已记下的内容留在 %s\n' "$BACKUP_DIR"
  fi
  BACKUP_DIR=""
  return 0
}

# 装包前先看内存：小内存机器（1G 左右）+ 没 swap，包管理器和 rpm 脚本很容易被 OOM killer
# 半路杀掉，装成半截比不装更难收拾。这种情况不动手，先把话说清楚。
fx_check_install_memory() {
  _what="${1:-这个包}"
  _avail_kb="$(awk '/^MemAvailable:/{print $2}' /proc/meminfo 2>/dev/null || echo '')"
  _sfree_kb="$(awk '/^SwapFree:/{print $2}' /proc/meminfo 2>/dev/null || echo '')"
  [ -n "${_avail_kb:-}" ] || _avail_kb="${MEM_AVAIL_KB:-}"
  [ -n "${_sfree_kb:-}" ] || _sfree_kb="${SWAP_FREE_KB:-0}"
  # 拿到的东西必须是纯数字，否则下面做算术会直接崩，宁可当成「查不到」
  case "${_avail_kb:-}" in ''|*[!0-9]*) _avail_kb="" ;; esac
  case "${_sfree_kb:-}" in ''|*[!0-9]*) _sfree_kb=0 ;; esac
  if [ -z "${_avail_kb:-}" ]; then
    printf '  可用内存查不到（/proc/meminfo 读不到），跳过装前内存检查。\n'
    return 0
  fi
  _avail_mb=$((_avail_kb/1024))
  _sfree_mb=$(( ${_sfree_kb:-0} /1024 ))
  # 口径：能借的内存 = 物理可用 + swap 剩余。
  # 只看物理可用，会把「加了 2G swap 的机器」误判成吃紧；
  # 只看 swap 总量，又会被「swap 早被吃光」骗过去。两头相加才算得准。
  _free_mb=$((_avail_mb + _sfree_mb))
  if [ "$_free_mb" -lt 300 ]; then
    printf '  %s装之前先看一眼内存：物理可用 %sMB + swap 剩余 %sMB = %sMB，实在太紧。%s\n' \
      "$C_RED" "$_avail_mb" "$_sfree_mb" "$_free_mb" "$C_RESET"
    printf '  这种配置下装 %s，包管理器很可能被 OOM killer 半路杀掉，装成半截更难收拾。\n' "$_what"
    printf '  建议先加 swap（1~2GB），加完再跑一次 --fix：\n'
    printf '    fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile\n'
    printf '    echo "/swapfile none swap sw 0 0" >> /etc/fstab     # 写进 fstab，重启后还在\n'
    printf '  本次什么都没装，也没做任何改动。\n'
    return 1
  fi
  # dnf / yum 解 rpm 事务比 apt 吃内存得多：剩下同样的内存，apt 过得去，dnf 会 OOM。
  # 所以这一档只对 RHEL 系发问；apt 系不打扰，免得正常机器被无谓拦下。
  if { [ "${PKG:-}" = "dnf" ] || [ "${PKG:-}" = "yum" ]; } && [ "$_free_mb" -lt 700 ]; then
    printf '  %s提示：物理可用 %sMB + swap 剩余 %sMB = %sMB，装 %s 时 dnf/rpm 有可能被 OOM 打断。%s\n' \
      "$C_YELLOW" "$_avail_mb" "$_sfree_mb" "$_free_mb" "$_what" "$C_RESET"
    printf '  想稳一点就先加 swap 再回来跑 --fix；现在硬装也能装，但可能装到一半挂掉。\n'
    if [ ! -t 0 ]; then
      printf '  %s当前不是终端环境，没法问你要不要继续，这一项先跳过，什么都没做。%s\n' "$C_RED" "$C_RESET"
      return 1
    fi
    printf '  内存偏紧，仍要继续吗？[y/N] '
    _mem_ans=""
    read -r _mem_ans || _mem_ans=""
    case "${_mem_ans:-}" in
      y|Y|yes|YES) printf '  好，继续。装完要是发现没装成，先加 swap 再来一次。\n' ;;
      *) printf '  已取消，什么都没装。\n'; return 1 ;;
    esac
    return 0
  fi
  if [ "$_sfree_mb" -eq 0 ]; then
    printf '  %s提示：这机器没开 swap（物理可用 %sMB），装包时内存会短时间顶到高位。%s\n' \
      "$C_YELLOW" "$_avail_mb" "$C_RESET"
  fi
  return 0
}

# 把用户写的封禁时长归一化成 fail2ban 认的写法：
#   7 天 / 7天 / 7d / 1 周 / 12 小时 / 12h / 30 分钟 / 30m / 纯数字（按天算）
# 认不出来就返回 1，由调用处回退默认值并提示。
f2b_bantime_norm() {
  _in="$(printf '%s' "${1:-}" | tr -d '[:space:]' | tr 'A-Z' 'a-z')"
  [ -n "$_in" ] || return 1
  if printf '%s' "$_in" | grep -qE '^[0-9]+$'; then
    [ "$_in" -gt 0 ] 2>/dev/null || return 1
    printf '%sd' "$_in"
    return 0
  fi
  _num="$(printf '%s' "$_in" | sed 's/[^0-9].*$//')"
  _unit="$(printf '%s' "$_in" | sed 's/^[0-9]*//')"
  [ -n "$_num" ] || return 1
  [ "$_num" -gt 0 ] 2>/dev/null || return 1
  case "$_unit" in
    d|day|days|天|日)                      _u="d" ;;
    h|hr|hour|hours|小时|时)               _u="h" ;;
    m|min|mins|minute|minutes|分钟|分)     _u="m" ;;
    s|sec|secs|second|seconds|秒)          _u="s" ;;
    w|week|weeks|周|星期)                  _u="w" ;;
    *) return 1 ;;
  esac
  printf '%s%s' "$_num" "$_u"
  return 0
}

fx_detect_ssh_port() {
  [ -n "${SSH_PORT:-}" ] && return 0
  if have sshd; then
    SSH_PORT="$(sshd -T 2>/dev/null | awk 'tolower($1)=="port"{print $2; exit}')"
  fi
  if [ -z "${SSH_PORT:-}" ]; then
    SSH_PORT="$(grep -iE '^[[:space:]]*Port[[:space:]]+' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2; exit}')"
  fi
  [ -n "${SSH_PORT:-}" ] || SSH_PORT=22
}

# 0=在监听 1=没在监听 2=没法判断
fx_port_listening() {
  _fp="$1"
  if have ss; then
    ss -lnt 2>/dev/null | awk '{print $4}' | grep -qE "[:.]${_fp}\$"
    return $?
  fi
  if have netstat; then
    netstat -lnt 2>/dev/null | awk '{print $4}' | grep -qE "[:.]${_fp}\$"
    return $?
  fi
  if [ -r /proc/net/tcp ]; then
    _fhex="$(printf '%04X' "$_fp" 2>/dev/null)"
    [ -n "${_fhex:-}" ] || return 2
    awk -v h="$_fhex" 'NR>1 {split($2,a,":"); if (a[2]==h) {f=1}} END{exit(f?0:1)}' /proc/net/tcp
    return $?
  fi
  return 2
}

# 0=服务在跑且端口在听 1=服务没了 2=端口没在听 3=判断不了
fx_ssh_state() {
  fx_detect_ssh_port
  _fsvc=1
  if have systemctl; then
    if systemctl is-active --quiet ssh 2>/dev/null || systemctl is-active --quiet sshd 2>/dev/null; then
      _fsvc=0
    fi
  fi
  if [ "$_fsvc" != "0" ] && pgrep -x sshd >/dev/null 2>&1; then
    _fsvc=0
  fi
  [ "$_fsvc" = "0" ] || return 1
  fx_port_listening "$SSH_PORT"
  _fpr=$?
  [ "$_fpr" = "0" ] && return 0
  [ "$_fpr" = "2" ] && return 3
  return 2
}

fx_verify_ssh() {
  fx_detect_ssh_port
  fx_ssh_state
  _fv=$?
  case "$_fv" in
    0)
      printf '  %s验证通过：SSH 服务在跑，%s 端口还在监听。%s\n' "$C_GREEN" "$SSH_PORT" "$C_RESET"
      printf '  现在从外面重新连一次 SSH 确认（别关掉当前这个窗口）。\n'
      return 0
      ;;
    1)
      printf '  %s验证失败：SSH 服务没在运行。%s\n' "$C_RED" "$C_RESET"
      return 1
      ;;
    2)
      printf '  %s验证失败：%s 端口没有在监听。%s\n' "$C_RED" "$SSH_PORT" "$C_RESET"
      return 1
      ;;
    *)
      printf '  %s没法验证：系统里没有 ss / netstat / /proc/net/tcp，请自己另开一个窗口试连。%s\n' "$C_YELLOW" "$C_RESET"
      return 0
      ;;
  esac
}

# 从体检阶段已经拿到的对外端口里挑：该放行的放行，该拒绝的单独拎出来说
fx_collect_allow_ports() {
  OTHER_PORTS=""; SKIP_PORTS=""; ALLOW_PORTS=""
  fx_detect_ssh_port
  for _fe in $(printf '%s\n' "${EXT_PORTS:-}" | sed '/^$/d'); do
    _fp="${_fe%%|*}"
    [ -n "${_fp:-}" ] || continue
    case "$_fp" in
      "$SSH_PORT") : ;;
      3306|5432|6379|27017|9200|11211|2375|2376|888|8888|10000|25|53|111|135|139|445|2049)
        SKIP_PORTS="${SKIP_PORTS}${SKIP_PORTS:+、}${_fp}" ;;
      *)
        case " $OTHER_PORTS " in
          *" $_fp "*) : ;;
          *) OTHER_PORTS="${OTHER_PORTS}${OTHER_PORTS:+ }${_fp}" ;;
        esac
        ;;
    esac
  done
  ALLOW_PORTS="$SSH_PORT${OTHER_PORTS:+ $OTHER_PORTS}"
}

# ---------------------------------------------------------------------------
#  修复 1：启用防火墙
# ---------------------------------------------------------------------------
fix_firewall() {
  printf '\n%s【修复 1/3】启用防火墙%s\n' "$C_BOLD" "$C_RESET"
  fx_need_root || return 1
  fx_detect_ssh_port

  if [ "$FW_ACTIVE" = "1" ]; then
    printf '  现状：已经有在用的防火墙（%s），这一项本来就合格，不用动。\n' "${FW_MGR:-未识别}"
    printf '  %s再往上叠一套别的（比如 ufw）会跟现有规则打架，比不装还危险，所以这里不做任何改动。%s\n' "$C_DIM" "$C_RESET"
    printf '  确实想换一套的话手工来：先停旧的、再装新的，而且第一步永远是先放行 SSH。\n'
    return 0
  fi
  fx_collect_allow_ports

  printf '  现状：没有在用的防火墙，机器上的端口基本等于对外敞开，谁都能来敲门。\n'
  printf '  SSH 实际端口：%s\n' "$SSH_PORT"

  printf '\n  打算这么做（顺序不能乱，先放行再开闸，否则会把自己锁在外面）：\n'
  printf '    1. 先放行 SSH %s\n' "$SSH_PORT"
  printf '    2. 再放行本机回环（lo），本机自己访问自己不受影响\n'
  if [ -n "$OTHER_PORTS" ]; then
    printf '    3. 放行正在对外服务的端口：%s\n' "$OTHER_PORTS"
  else
    printf '    3. 没有其他要放行的对外端口\n'
  fi
  printf '    4. 默认拒绝所有外部主动进来的连接\n'
  printf '    5. 最后才真正启用防火墙\n'
  if [ -n "$SKIP_PORTS" ]; then
    printf '  故意不放行的端口：%s\n' "$SKIP_PORTS"
    printf '  %s（这些是数据库、缓存、面板之类的端口，直接对外等于留后门；要开请自己判断）%s\n' "$C_DIM" "$C_RESET"
  fi

  USE_TOOL=""
  have ufw && USE_TOOL="ufw"
  [ -z "$USE_TOOL" ] && have firewall-cmd && USE_TOOL="firewalld"
  if [ -z "$USE_TOOL" ]; then
    case "$PKG" in
      apt) USE_TOOL="ufw" ;;
      dnf|yum) USE_TOOL="firewalld" ;;
      *)
        printf '  %s这系统上没有 ufw / firewalld，自动装也没适配，停在这儿。%s\n' "$C_RED" "$C_RESET"
        return 1
        ;;
    esac
    printf '  这台机器还没装防火墙软件，会用包管理器装 %s。\n' "$USE_TOOL"
  fi

  # 先记下 firewalld 原本是不是开机自启，回滚时按原样还原，不能一律 disable 掉
  _FW_ORIG_ENABLED="$(systemctl is-enabled firewalld 2>/dev/null)"
  [ -n "${_FW_ORIG_ENABLED:-}" ] || _FW_ORIG_ENABLED="not-found"
  # 只有真要装包时才查内存；已经装了、只是没启用的不涉及装包，不该拦。
  if { [ "$USE_TOOL" = "ufw" ] && ! have ufw; } || { [ "$USE_TOOL" = "firewalld" ] && ! have firewall-cmd; }; then
    fx_check_install_memory "防火墙（${USE_TOOL}）" || return 1
  fi

  printf '\n  具体命令：\n'
  if [ "$USE_TOOL" = "ufw" ]; then
    have ufw || fx_step "apt-get install -y ufw" "装 ufw 本体，Ubuntu 一般自带，Debian 要装一下；要是别的 apt 正在跑，会排队等它，最多等 2 分钟"
    fx_step "ufw allow ${SSH_PORT}/tcp" "先放行 SSH ${SSH_PORT}，保证防火墙开了之后你还能连进来"
    fx_step "ufw allow in on lo" "放行本机回环，服务器自己连自己（数据库、面板后端）不受影响"
    for _p in $OTHER_PORTS; do
      fx_step "ufw allow ${_p}/tcp" "放行 ${_p}，这台机器正靠它对外提供服务，不放行网站就打不开"
    done
    fx_step "ufw default deny incoming" "默认拒绝外面主动进来的连接，只留上面放行的那几个口"
    fx_step "ufw default allow outgoing" "本机往外连（装包、调接口）照旧，不受影响"
    fx_step "ufw --force enable" "真正打开防火墙，并设成开机自启"
  else
    have firewall-cmd || fx_step "$PKG install -y firewalld" "装 firewalld 本体"
    fx_step "systemctl enable --now firewalld" "开机自启并立刻启动防火墙服务"
    fx_step "firewall-cmd --permanent --add-service=ssh" "先放行 SSH，保证你还能连进来"
    fx_step "firewall-cmd --permanent --zone=trusted --add-interface=lo" "放行本机回环，本机自己访问自己不受影响"
    for _p in $OTHER_PORTS; do
      fx_step "firewall-cmd --permanent --add-port=${_p}/tcp" "放行 ${_p}，这台机器正靠它对外提供服务"
    done
    fx_step "firewall-cmd --reload" "让上面的规则立刻生效，不重启服务"
    printf '      （public 区默认就是拒绝没放行的端口，所以不用再单独设一次默认拒绝）\n'
  fi

  fx_backup_dir || return 1
  if [ "$USE_TOOL" = "ufw" ] && [ -d /etc/ufw ]; then
    cp -a /etc/ufw "$BACKUP_DIR/ufw" 2>/dev/null && printf '  已备份 /etc/ufw → %s/ufw\n' "$BACKUP_DIR"
  fi
  if [ -f /etc/default/ufw ]; then
    cp -a /etc/default/ufw "$BACKUP_DIR/default-ufw" 2>/dev/null
  fi
  if [ "$USE_TOOL" = "firewalld" ] && [ -d /etc/firewalld ]; then
    cp -a /etc/firewalld "$BACKUP_DIR/firewalld" 2>/dev/null && printf '  已备份 /etc/firewalld → %s/firewalld\n' "$BACKUP_DIR"
  fi
  if have ufw; then
    ufw status numbered > "$BACKUP_DIR/ufw-status-before.txt" 2>/dev/null || true
  fi

  fx_confirm || { fx_backup_cleanup; return 1; }

  if [ "$USE_TOOL" = "ufw" ]; then
    if ! have ufw; then
      apt_quiet "apt-get update" apt-get update
      apt_quiet "apt-get install -y ufw" apt-get -y -o DPkg::Lock::Timeout=120 install ufw
    fi
    if ! have ufw; then
      printf '  %sufw 没装上，停在这儿，未做任何改动。%s\n' "$C_RED" "$C_RESET"
      return 1
    fi
    ufw allow "${SSH_PORT}/tcp" >/dev/null 2>&1
    ufw allow in on lo >/dev/null 2>&1
    for _p in $OTHER_PORTS; do ufw allow "${_p}/tcp" >/dev/null 2>&1; done
    ufw default deny incoming >/dev/null 2>&1
    ufw default allow outgoing >/dev/null 2>&1
    ufw --force enable >/dev/null 2>&1
  else
    if ! have firewall-cmd; then
      "$PKG" install -y firewalld >/dev/null 2>&1
    fi
    if ! have firewall-cmd; then
      printf '  %sfirewalld 没装上，停在这儿，未做任何改动。%s\n' "$C_RED" "$C_RESET"
      return 1
    fi
    systemctl enable --now firewalld >/dev/null 2>&1
    firewall-cmd --permanent --add-service=ssh >/dev/null 2>&1
    firewall-cmd --permanent --zone=trusted --add-interface=lo >/dev/null 2>&1
    for _p in $OTHER_PORTS; do firewall-cmd --permanent --add-port="${_p}/tcp" >/dev/null 2>&1; done
    firewall-cmd --reload >/dev/null 2>&1
  fi

  _fwok=1
  if [ "$USE_TOOL" = "ufw" ]; then
    ufw status 2>/dev/null | grep -qi 'Status: active' || _fwok=0
  else
    [ "$(firewall-cmd --state 2>/dev/null)" = "running" ] || _fwok=0
  fi
  fx_verify_ssh || _fwok=0

  if [ "$_fwok" = "1" ]; then
    printf '  %s防火墙已启用。%s\n' "$C_GREEN" "$C_RESET"
    if [ "$USE_TOOL" = "ufw" ]; then
      ufw status verbose 2>/dev/null | sed 's/^/      /'
    fi
    printf '  顺手提醒：云厂商控制台的安全组也得对得上，至少放行 %s' "$SSH_PORT"
    for _p in $OTHER_PORTS; do printf '、%s' "$_p"; done
    printf '。\n'
    return 0
  fi

  printf '  %s没通过验证，开始自动回滚……%s\n' "$C_YELLOW" "$C_RESET"
  if [ "$USE_TOOL" = "ufw" ]; then
    fx_step "ufw --force disable" "先把防火墙关掉，立刻回到你连得进来的状态"
    ufw --force disable >/dev/null 2>&1
    if [ -d "$BACKUP_DIR/ufw" ]; then
      fx_step "cp -a $BACKUP_DIR/ufw /etc/ufw" "把动手前的规则文件原样贴回去"
      rm -rf /etc/ufw
      cp -a "$BACKUP_DIR/ufw" /etc/ufw 2>/dev/null
    fi
    if [ -f "$BACKUP_DIR/default-ufw" ]; then
      cp -a "$BACKUP_DIR/default-ufw" /etc/default/ufw 2>/dev/null
    fi
  else
    # 回滚得把「开机自启」也还回去：动手前它没在自启，回滚后就不该自己起来
    systemctl stop firewalld >/dev/null 2>&1
    if [ "${_FW_ORIG_ENABLED:-not-found}" != "enabled" ]; then
      systemctl disable firewalld >/dev/null 2>&1
    fi
    if [ -d "$BACKUP_DIR/firewalld" ]; then
      rm -rf /etc/firewalld
      cp -a "$BACKUP_DIR/firewalld" /etc/firewalld 2>/dev/null
    fi
  fi
  printf '  已回滚，防火墙回到动手前的状态，你现在应该还能连得上。\n'
  printf '  可能的原因：SSH 真实端口不是 %s，或者 sshd 的服务名跟常规不一样。\n' "$SSH_PORT"
  printf '  先手动看一眼：ss -lntp | grep sshd\n'
  return 1
}

# ---------------------------------------------------------------------------
#  修复 2：安装防爆破 fail2ban
# ---------------------------------------------------------------------------
fix_fail2ban() {
  printf '\n%s【修复 2/3】装防爆破（fail2ban）%s\n' "$C_BOLD" "$C_RESET"
  fx_need_root || return 1
  fx_detect_ssh_port
  printf '  它干的事：盯着 SSH 登录记录，谁在短时间里反复猜密码，就把那个 IP 封掉。\n'
  case "$F2B_STATE" in
    running) printf '  现状：已经在跑，这次就把配置重写一遍，参数按你的来。\n' ;;
    missing) printf '  现状：没装，SSH 密码爆破现在一点拦截都没有。\n' ;;
    stopped) printf '  现状：装了但没运行，等于没装。\n' ;;
    *)       printf '  现状：查不到。\n' ;;
  esac

  if ! have fail2ban-client; then
    fx_check_install_memory "fail2ban" || return 1
  fi

  printf '\n  三个参数，直接回车就用默认值：\n'
  printf '    封多久？默认 7 天 —— 被封一次，7 天内连不上（也能写 1 天、12 小时、30 分钟）\n'
  printf '    [直接回车 = 7 天]：'
  F2B_BANTIME_RAW=""
  read -r F2B_BANTIME_RAW || F2B_BANTIME_RAW=""
  if [ -z "${F2B_BANTIME_RAW:-}" ]; then
    F2B_BANTIME="7d"
  elif F2B_BANTIME="$(f2b_bantime_norm "$F2B_BANTIME_RAW")"; then
    printf '    设成：封 %s（配置里写作 %s）\n' "$F2B_BANTIME_RAW" "$F2B_BANTIME"
  else
    F2B_BANTIME="7d"
    printf '    %s“%s”认不出是多久（可以写 7 天 / 1 天 / 12 小时 / 30 分钟），按默认 7 天处理。%s\n' \
      "$C_YELLOW" "$F2B_BANTIME_RAW" "$C_RESET"
    printf '    设成：封 7 天（配置里写作 7d）\n'
  fi
  printf '    多长时间内错几次就封？默认 1 小时内错 10 次 —— 正常手抖打错一两次不会被封\n'
  printf '    [直接回车 = 10]：'
  F2B_MAXRETRY=""
  read -r F2B_MAXRETRY || F2B_MAXRETRY=""
  [ -n "${F2B_MAXRETRY:-}" ] || F2B_MAXRETRY="10"
  case "$F2B_MAXRETRY" in
    ''|*[!0-9]*)
      printf '    %s“%s”不是次数（这里要写纯数字），按默认 1 小时内错 10 次处理。%s\n' \
        "$C_YELLOW" "$F2B_MAXRETRY" "$C_RESET"
      F2B_MAXRETRY=10
      ;;
    *)
      if [ "$F2B_MAXRETRY" -lt 1 ] 2>/dev/null || [ "$F2B_MAXRETRY" -gt 100 ] 2>/dev/null; then
        printf '    %s次数 %s 超出常理（1~100），按默认 10 处理。%s\n' "$C_YELLOW" "$F2B_MAXRETRY" "$C_RESET"
        F2B_MAXRETRY=10
      fi
      ;;
  esac
  printf '    放行哪些地址？固定放行本机（127.0.0.1/8、::1），不问你自己的 IP。\n'

  printf '\n  打算这么做：\n'
  if have fail2ban-client; then
    printf '    （fail2ban 已经装过了，跳过安装，只改配置再重启）\n'
  else
    case "$PKG" in
      apt)
        fx_step "apt-get update" "刷新软件源索引，不然可能装到旧包或者找不到包；被别的 apt 占着锁就排队等，最多 2 分钟"
        fx_step "apt-get install -y fail2ban" "从系统官方源装 fail2ban，不用第三方一键脚本；撞上别的 apt 会排队等，最多 2 分钟"
        ;;
      dnf|yum)
        fx_step "$PKG install -y epel-release" "RHEL 系 fail2ban 在 EPEL 源里，先把这个源装上"
        fx_step "$PKG install -y fail2ban" "从 EPEL 官方源装 fail2ban，不用第三方一键脚本"
        ;;
      *)
        printf '  %s这系统的安装方式没适配（只支持 apt / dnf），停在这儿。%s\n' "$C_RED" "$C_RESET"
        return 1
        ;;
    esac
  fi
  fx_step "写入 /etc/fail2ban/jail.d/sshd.local" "设定：封 ${F2B_BANTIME}、1 小时内错 ${F2B_MAXRETRY} 次就封、放行本机；backend 走 systemd（不依赖 /var/log/auth.log）"
  if [ "$HAS_SYSTEMD" = "1" ]; then
    fx_step "写入 /etc/systemd/system/fail2ban.service.d/override.conf" "让 fail2ban 被意外杀掉后 10 秒自动拉起，并降低它被 OOM 优先杀掉的概率"
  fi
  fx_step "systemctl enable --now fail2ban" "设成开机自启并立刻启动"
  fx_step "fail2ban-client status sshd" "确认 sshd 这条规则真的挂上了"

  fx_backup_dir || return 1
  if [ -d /etc/fail2ban ]; then
    cp -a /etc/fail2ban "$BACKUP_DIR/fail2ban" 2>/dev/null && printf '  已备份 /etc/fail2ban → %s/fail2ban\n' "$BACKUP_DIR"
  fi
  F2B_PRE=0
  have fail2ban-client && F2B_PRE=1

  fx_confirm || { fx_backup_cleanup; return 1; }

  if ! have fail2ban-client; then
    case "$PKG" in
      apt)
        apt_quiet "apt-get update" apt-get update
        apt_quiet "apt-get install -y fail2ban" apt-get -y -o DPkg::Lock::Timeout=120 install fail2ban
        ;;
      dnf|yum)
        if ! rpm -q epel-release >/dev/null 2>&1; then
          "$PKG" install -y epel-release >/dev/null 2>&1
        fi
        if ! rpm -q epel-release >/dev/null 2>&1; then
          printf '  %sEPEL 源没装上，fail2ban 装不了。%s\n' "$C_RED" "$C_RESET"
          printf '  下一步：你自己跑一遍看报错 %s install -y epel-release\n' "$PKG"
          printf '  要是 EPEL 一直装不上，说明这机器的源有问题，先把源修好再来。\n'
          return 1
        fi
        "$PKG" install -y fail2ban >/dev/null 2>&1
        ;;
    esac
  fi

  if ! have fail2ban-client; then
    printf '  %s装完了还是没有 fail2ban-client，安装失败。%s\n' "$C_RED" "$C_RESET"
    printf '  手动跑一下看报错：%s install -y fail2ban\n' "$PKG"
    return 1
  fi

  mkdir -p /etc/fail2ban/jail.d 2>/dev/null
  F2B_CONF="/etc/fail2ban/jail.d/sshd.local"
  F2B_CONF_SKIP=0
  if [ -f "$F2B_CONF" ]; then
    # 已经有一份自己的 sshd 策略，绝不能静默顶掉（整个 /etc/fail2ban 上面已备份过）
    F2B_CONF_SKIP=1
    printf '  已有 %s，保留你自己那份，不覆盖（原文已备份在 %s/fail2ban）\n' "$F2B_CONF" "${BACKUP_DIR:-备份目录}"
    printf '  %s提醒：要是它里面的端口或 backend 跟这台机器对不上，后面验证可能不过、然后自动回滚。%s\n' "$C_YELLOW" "$C_RESET"
    printf '  真想用脚本这套配置，先把这个文件挪走再跑。\n'
  fi
  if [ "$F2B_CONF_SKIP" = "0" ]; then
    {
      printf '[DEFAULT]\n'
      printf 'bantime  = %s\n' "$F2B_BANTIME"
      printf 'findtime = 1h\n'
      printf 'maxretry = %s\n' "$F2B_MAXRETRY"
      printf 'ignoreip = 127.0.0.1/8 ::1\n'
      # Debian 12、Ubuntu 23 以后的系统没有 /var/log/auth.log，
      # backend 写 auto 会去猜日志文件，猜不到 sshd 这条 jail 就起不来，最后一步验证直接失败回滚。
      # systemd backend 走 journald，只要有 systemd 就更稳。
      printf 'backend  = systemd\n'
      printf '\n'
      printf '[sshd]\n'
      printf 'enabled = true\n'
      printf 'port    = %s\n' "$SSH_PORT"
    } > "$F2B_CONF" 2>/dev/null
    printf '  已写入 %s\n' "$F2B_CONF"
  fi

  # systemd drop-in：进程被杀自动拉起 + 降低被 OOM 优先杀掉的概率
  F2B_DROPIN=""
  F2B_DROPIN_NEW=0
  if [ "$HAS_SYSTEMD" = "1" ]; then
    F2B_DROPIN="/etc/systemd/system/fail2ban.service.d/override.conf"
    if [ -f "$F2B_DROPIN" ]; then
      printf '  已有 %s，不覆盖你自己的改动\n' "$F2B_DROPIN"
    else
      F2B_DROPIN_NEW=1
      mkdir -p /etc/systemd/system/fail2ban.service.d 2>/dev/null
      {
        printf '[Service]\n'
        printf 'Restart=always\n'
        printf 'RestartSec=10\n'
        printf 'OOMScoreAdjust=-500\n'
      } > "$F2B_DROPIN" 2>/dev/null
      printf '  已写入 %s（被杀后 10 秒自动拉起）\n' "$F2B_DROPIN"
    fi
    systemctl daemon-reload >/dev/null 2>&1
  fi

  if have systemctl; then
    systemctl enable fail2ban >/dev/null 2>&1
    systemctl restart fail2ban >/dev/null 2>&1
  else
    fail2ban-client restart >/dev/null 2>&1 || fail2ban-client start >/dev/null 2>&1
  fi
  sleep 2

  _f2b_ok=1
  if have systemctl; then
    systemctl is-active --quiet fail2ban || _f2b_ok=0
  fi
  F2B_JS="$(fail2ban-client status sshd 2>/dev/null || echo '')"
  printf '%s' "$F2B_JS" | grep -qi 'Status for the jail' || _f2b_ok=0

  if [ "$_f2b_ok" = "1" ]; then
    printf '  %s验证通过：fail2ban 在跑，sshd 规则已生效。%s\n' "$C_GREEN" "$C_RESET"
    printf '  当前拦截情况：\n'
    printf '%s\n' "$F2B_JS" | sed 's/^/      /'
    printf '  %s万一把自己封了：用云服务商网页上的 VNC 控制台登进去，执行%s\n' "$C_YELLOW" "$C_RESET"
    printf '      fail2ban-client set sshd unbanip 你的IP\n'
    printf '  就能立刻解封。\n'
    return 0
  fi

  printf '  %s没通过验证，开始回滚……%s\n' "$C_YELLOW" "$C_RESET"
  if have systemctl; then systemctl disable --now fail2ban >/dev/null 2>&1; fi
  if [ -d "$BACKUP_DIR/fail2ban" ]; then
    rm -rf /etc/fail2ban
    cp -a "$BACKUP_DIR/fail2ban" /etc/fail2ban 2>/dev/null
  else
    rm -f "$F2B_CONF" 2>/dev/null
  fi
  if [ "${F2B_DROPIN_NEW:-0}" = "1" ] && [ -n "${F2B_DROPIN:-}" ]; then
    rm -f "$F2B_DROPIN" 2>/dev/null
    rmdir /etc/systemd/system/fail2ban.service.d 2>/dev/null || true
    have systemctl && systemctl daemon-reload >/dev/null 2>&1
  fi
  if [ "$F2B_PRE" = "0" ]; then
    printf '  这台机器原本没装 fail2ban，顺手卸掉，恢复原样。\n'
    case "$PKG" in
      apt) apt-get remove -y fail2ban >/dev/null 2>&1 ;;
      dnf|yum) "$PKG" remove -y fail2ban >/dev/null 2>&1 ;;
    esac
  fi
  printf '  已回滚。原因看日志：journalctl -u fail2ban -n 30 --no-pager\n'
  return 1
}

# ---------------------------------------------------------------------------
#  修复 3：装补丁
# ---------------------------------------------------------------------------
fix_patch() {
  printf '\n%s【修复 3/3】装补丁%s\n' "$C_BOLD" "$C_RESET"
  fx_need_root || return 1
  if [ -z "$PKG" ]; then
    printf '  %s找不到包管理器，没法打补丁。%s\n' "$C_RED" "$C_RESET"
    return 1
  fi
  if [ "$PKG" = "apk" ]; then
    printf '  %sAlpine 不在修复范围内，只做体检。%s\n' "$C_YELLOW" "$C_RESET"
    return 1
  fi

  printf '  正在看有哪些包能升级，稍等一下……\n'
  PATCH_ALL=""
  PATCH_SEC=""
  if [ "$PKG" = "apt" ]; then
    _pr="$(timeout 120 apt-get -s -o Debug::NoLocking=1 upgrade 2>/dev/null || echo '')"
    PATCH_ALL="$(printf '%s\n' "$_pr" | grep '^Inst ' | awk '{print $2}')"
    PATCH_SEC="$(printf '%s\n' "$_pr" | grep '^Inst ' | grep -i 'security' | awk '{print $2}')"
  else
    _pr="$(timeout 150 "$PKG" -q check-update 2>/dev/null || echo '')"
    PATCH_ALL="$(printf '%s\n' "$_pr" | grep -E '^[a-zA-Z0-9]' | awk '{print $1}' | sed 's/\.[^.]*$//' | sort -u)"
    PATCH_SEC="$(timeout 150 "$PKG" --security -q check-update 2>/dev/null | grep -E '^[a-zA-Z0-9]' | awk '{print $1}' | sed 's/\.[^.]*$//' | sort -u)"
  fi
  PATCH_TOTAL="$(printf '%s\n' "$PATCH_ALL" | grep -c . )"
  PATCH_SEC_N="$(printf '%s\n' "$PATCH_SEC" | grep -c . )"
  PATCH_KERN="$(printf '%s\n' "$PATCH_ALL" | grep -iE '^(linux-image|linux-headers|linux-generic|linux-modules|linux-kernel|kernel)' | tr '\n' ' ')"
  PATCH_SVC="$(printf '%s\n' "$PATCH_ALL" | grep -iE '^(nginx|mariadb|mysql|redis|docker|docker-ce|containerd|php|openssh|openssl|libssl|openresty)' | tr '\n' ' ')"

  if [ "${PATCH_TOTAL:-0}" -eq 0 ] 2>/dev/null; then
    printf '  %s没有可升级的包，这台机器补丁是齐的。%s\n' "$C_GREEN" "$C_RESET"
    return 0
  fi

  printf '\n  要升的东西（只挑有用的说）：\n'
  if [ "${PATCH_SEC_N:-0}" -gt 0 ] 2>/dev/null; then
    printf '    %s【安全补丁】%s\n' "$C_RED" "$C_RESET"
    printf '%s\n' "$PATCH_SEC" | head -10 | sed 's/^/      /'
    if [ "$PATCH_SEC_N" -gt 10 ]; then
      printf '      …… 还有 %d 个\n' "$((PATCH_SEC_N-10))"
    fi
  else
    printf '    【安全补丁】这轮没有安全补丁\n'
  fi
  if [ -n "$PATCH_KERN" ]; then
    printf '    【内核】%s（升完要重启才生效）\n' "$PATCH_KERN"
  fi
  if [ -n "$PATCH_SVC" ]; then
    printf '    【机器上真在跑的服务】%s\n' "$PATCH_SVC"
  fi
  _rest_n=$((PATCH_TOTAL - PATCH_SEC_N))
  if [ "${_rest_n:-0}" -gt 0 ] 2>/dev/null; then
    printf '    其余 %d 个不是安全补丁（python、文档、字体这类小更新，这次会一起升掉）\n' "$_rest_n"
  fi
  printf '  %s不想升就按 N 退出，什么都不会动。%s\n' "$C_DIM" "$C_RESET"

  printf '\n  打算这么做：\n'
  if [ "$PKG" = "apt" ]; then
    fx_step "apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold -o DPkg::Lock::Timeout=120 dist-upgrade" "升级这些包；你改过的配置文件一律保留，不覆盖；撞上别的 apt 排队等，最多 2 分钟"
    # dist-upgrade 为了让依赖关系成立，必要时会卸掉个别包，不能装作只升不删
    _apt_rmv="$(apt-get -s -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold dist-upgrade 2>/dev/null | awk '/^Remv/{print $2}' | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
    if [ -n "${_apt_rmv:-}" ]; then
      printf '  %s注意：这轮会卸掉这些包（依赖变了，留着会冲突）：%s%s\n' "$C_YELLOW" "$_apt_rmv" "$C_RESET"
      printf '  %s卸包不删配置文件（一般留成 .dpkg-old）；介意就先按 N 退出，自己手动处理。%s\n' "$C_DIM" "$C_RESET"
    else
      printf '  预先模拟没算出要卸的包；执行时要是冒出 Remv 行，说明有包被卸，记下来自己确认。\n'
    fi
    fx_step "只在当前系统版本内升，不换源、不跨大版本" "免得一台 Ubuntu 22.04 被硬拽到 24.04 直接崩掉"
  else
    fx_step "$PKG -y upgrade" "升级这些包；改过的配置文件留着不覆盖（冲突时存成 .rpmnew）"
    fx_step "只在当前系统版本内升，不换源、不跨大版本" "免得系统被硬拽到大版本直接崩掉"
  fi
  fx_step "升级后验一遍首页和容器" "网站打不开、容器掉了会当场告诉你"

  fx_backup_dir || return 1
  if [ "$PKG" = "apt" ]; then
    dpkg --get-selections > "$BACKUP_DIR/dpkg-selections.txt" 2>/dev/null
    cp -a /var/lib/dpkg/status "$BACKUP_DIR/dpkg-status" 2>/dev/null
  else
    rpm -qa > "$BACKUP_DIR/rpm-qa.txt" 2>/dev/null
  fi
  printf '  已记录当前已装包清单 → %s\n' "$BACKUP_DIR"
  # 口径统一：跟装防火墙、装 fail2ban 用的是同一把尺子
  # （物理可用 + swap 剩余 < 300MB 直接拦，< 700MB 且 dnf/yum 才问一句）
  fx_check_install_memory "系统补丁" || return 1

  DOCKER_N_BEFORE=""
  if have docker; then DOCKER_N_BEFORE="$(docker ps -q 2>/dev/null | grep -c .)"; fi

  fx_confirm || { fx_backup_cleanup; return 1; }

  if [ "$PKG" = "apt" ]; then
    DEBIAN_FRONTEND=noninteractive apt-get -y \
      -o Dpkg::Options::=--force-confdef \
      -o Dpkg::Options::=--force-confold \
      -o DPkg::Lock::Timeout=120 \
      dist-upgrade
  else
    "$PKG" -y upgrade
  fi
  _prc=$?
  if [ "$_prc" != "0" ]; then
    printf '  %s包管理器返回错误码 %s，升级没完整跑完。%s\n' "$C_RED" "$_prc" "$C_RESET"
  fi

  _pok=1
  WEB_CHECKED=0
  _web_port=""
  for _wp in 80 443; do
    if fx_port_listening "$_wp"; then _web_port="$_wp"; break; fi
  done
  if [ -n "$_web_port" ] && have curl; then
    WEB_CHECKED=1
    if [ "$_web_port" = "443" ]; then
      # 只开 443 的机器（全站强制 HTTPS）也得验；本机自签证书用 -k 跳过证书校验
      _code="$(curl -s -k -o /dev/null -w '%{http_code}' --max-time 8 https://127.0.0.1/ 2>/dev/null)"
    else
      _code="$(curl -s -o /dev/null -w '%{http_code}' --max-time 8 http://127.0.0.1/ 2>/dev/null)"
    fi
    printf '  首页检测：127.0.0.1:%s 返回 %s\n' "$_web_port" "${_code:-无响应}"
    case "${_code:-}" in
      # 4xx 说明 Web 服务本身活着，只是这个路径没内容，不能算升级失败
      2*|3*|4*) : ;;
      *) _pok=0 ;;
    esac
  fi
  if [ "$WEB_CHECKED" = "0" ]; then
    printf '  首页检测：80 / 443 都没在听、或者没 curl，跳过（不是网站机就算了）\n'
  fi

  if have docker; then
    _dn="$(docker ps -q 2>/dev/null | grep -c .)"
    printf '  容器检测：升级前 %s 个在跑，现在 %s 个\n' "${DOCKER_N_BEFORE:-0}" "${_dn:-0}"
    if [ -n "${DOCKER_N_BEFORE:-}" ] && [ "${_dn:-0}" -lt "${DOCKER_N_BEFORE:-0}" ] 2>/dev/null; then
      _pok=0
      printf '  %s有容器没起来。%s\n' "$C_RED" "$C_RESET"
      printf '  看是哪几个：docker ps -a --filter "status=exited"\n'
    fi
  fi

  if [ "$_pok" = "1" ] && [ "$_prc" = "0" ]; then
    printf '  %s验证通过。%s\n' "$C_GREEN" "$C_RESET"
    if [ -n "$PATCH_KERN" ]; then
      printf '  %s这次升了内核，要重启才生效。别张口就 reboot，先确认业务能停、能起来。%s\n' "$C_YELLOW" "$C_RESET"
    fi
    printf '  另外：升级没敢动你的配置文件，所以可能留了 .dpkg-old / .rpmnew，回头自己看一眼。\n'
    return 0
  fi

  printf '  %s验证没过。实话实说：包升级不像改配置那样能一键回滚。%s\n' "$C_RED" "$C_RESET"
  printf '  已经做到的：升级时用的是保留本地配置的参数，你的配置文件没被覆盖。\n'
  printf '  现在能做的是这些：\n'
  if [ "$PKG" = "apt" ]; then
    printf '    看刚才干了什么：tail -50 /var/log/apt/history.log\n'
    printf '    看具体报错：    tail -50 /var/log/apt/term.log\n'
    printf '    把没装完的补上：apt-get -f install\n'
  else
    printf '    看刚才干了什么：%s history | head -20\n' "$PKG"
    printf '    看具体报错：    tail -50 /var/log/dnf.log\n'
  fi
  printf '    已装包清单就在：%s\n' "$BACKUP_DIR"
  printf '  真要退回某个包：apt-get install --reinstall 包名=旧版本号（Debian 系）\n'
  return 1
}

# ===========================================================================
#  结尾：只读说明 / 修复模式菜单
# ===========================================================================
printf '\n'
if [ "$FIX_MODE" = "0" ]; then
  printf '%s  本脚本只读，没有改动任何东西。%s\n' "$C_GREEN" "$C_RESET"
  printf '  想让它动手修，加 --fix 参数（必须先保存成文件再运行，不能走管道）。\n'
else
  if [ "$FIX_ALLOWED" = "1" ]; then
    printf '%s  --fix 修复模式（v%s）%s\n' \
      "$C_BOLD" "$SCRIPT_VERSION" "$C_RESET"

    if [ ! -t 0 ]; then
      printf '\n  检测到 stdin 不是终端（可能是 curl | bash 管道执行）。\n'
      printf '  --fix 模式必须先把脚本保存到本地再执行，否则交互选择读不到输入：\n\n'
      printf '    curl -sSL <脚本地址> -o server-ti-jian.sh\n'
      printf '    sha256sum server-ti-jian.sh        # 与 server-ti-jian.md 公布的哈希比对\n'
      printf '    bash server-ti-jian.sh --fix\n\n'
      printf '  未做任何改动。\n'
    else
      case "$F2B_STATE" in
        running) F2B_NOW="已在运行" ;;
        missing) F2B_NOW="没装，SSH 爆破零拦截" ;;
        stopped) F2B_NOW="装了没运行，等于没装" ;;
        *)       F2B_NOW="查不到" ;;
      esac
      if [ "$FW_ACTIVE" = "1" ]; then
        FW_NOW="已在用 ${FW_MGR:-防火墙}"
      else
        FW_NOW="没有在用的防火墙"
      fi
      if [ -z "${UPD_COUNT:-}" ]; then
        PATCH_ITEM="3) 装补丁（可更新数量查不到，可能权限不够）"
      elif [ "${UPD_COUNT:-0}" -eq 0 ] 2>/dev/null; then
        PATCH_ITEM="3) 装补丁（没有可更新的包，补丁是齐的）"
      elif [ "${SEC_COUNT:-0}" -gt 0 ] 2>/dev/null; then
        PATCH_ITEM="3) 装补丁（${UPD_COUNT} 个可更新，其中 ${SEC_COUNT} 个是安全补丁）"
      else
        PATCH_ITEM="3) 装补丁（${UPD_COUNT} 个可更新，没有安全补丁）"
      fi

      printf '\n  %s修复模式提醒（选之前先看一眼）：%s\n' "$C_YELLOW" "$C_RESET"
      printf '    · 动手前先去云控制台 / 面板打一份快照。脚本只备份它自己要改的配置文件，救不了整机误操作\n'
      printf '    · 每一步都会先备份再改，验证不过自动回滚；但装补丁换的是包文件，这一步没法一键回滚\n'
      printf '    · 你自己加过的自定义防火墙规则，脚本不会替你撤销，也不会替你保留判断，要撤得自己动手\n'
      printf '    · 建议一项一项做，做完一项另开窗口重连 SSH 确认没把自己关在门外，再回来选下一项\n'
      printf '\n  可修复项：\n'
      printf '    1) 启用防火墙                        当前：%s\n' "$FW_NOW"
      printf '    2) 安装防爆破                        当前：%s\n' "$F2B_NOW"
      printf '    %s\n' "$PATCH_ITEM"
      printf '    4) 全部（按 1 → 2 → 3 顺序做，每一步都会再问你一次）\n'
      printf '    q) 退出\n'
      printf '\n  请选择（直接回车 = 退出）：'
      FIX_ANS=""
      read -r FIX_ANS || FIX_ANS=""
      case "${FIX_ANS:-}" in
        1) fix_firewall ;;
        2) fix_fail2ban ;;
        3) fix_patch ;;
        4)
          fix_firewall
          fix_fail2ban
          fix_patch
          printf '\n  全部做完了，备份都在 %s 下面。\n' "$FIX_BACKUP_ROOT"
          ;;
        q|Q) printf '\n  退出，未做任何改动。\n' ;;
        *)   printf '\n  没选到可做的项，退出，未做任何改动。\n' ;;
      esac
    fi
  else
    printf '%s  你加了 --fix，但这次没进修复模式：%s，本次只做了体检。%s\n' \
      "$C_YELLOW" "${FIX_REJECT_TEXT:-当前系统不在允许修复的范围内}" "$C_RESET"
    printf '  未做任何改动。想修复就换白名单系统，或者在终端里交互运行、手动确认一次。\n'
  fi
fi

# ===========================================================================
#  免责声明
# ===========================================================================
printf '\n'
printf '%s  本脚本按原样提供，不保证适用于所有环境。%s\n' "$C_DIM" "$C_RESET"
printf '%s  改动前请自行确认并备份；因使用本脚本造成的损失，作者不承担责任。%s\n' "$C_DIM" "$C_RESET"

printf '%s\n\n' "================================================================"

exit 0
