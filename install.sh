#!/bin/bash

red='\033[0;31m'
green='\033[0;32m'
plain='\033[0m'

cur_dir=$(pwd)
github_repo="jameqq/XrayRP"
github_url="https://github.com/${github_repo}"
script_repo="jameqq/XrayR-release1"
raw_base="https://raw.githubusercontent.com/${script_repo}/master"

[[ $EUID -ne 0 ]] && echo -e "${red}错误：${plain} 必须使用root用户运行此脚本！\n" && exit 1

# The panel owns enrollment, signature checks and the pinned XrayR installer.
if [[ ${1:-} == --with-agent || ${1:-} == --update-agent ]]; then
    mode=full
    if [[ $1 == --update-agent ]]; then mode=update; fi
    panel=${2%/}
    if [[ $# != 2 || ! $panel =~ ^https://[a-zA-Z0-9.-]+(:[0-9]+)?$ ]]; then
        echo '用法：bash install.sh {--with-agent|--update-agent} https://panel.example.org' >&2
        exit 2
    fi
    umask 077
    installer=$(mktemp) || exit 1
    trap 'rm -f -- "$installer"' EXIT
    curl -fsS --connect-timeout 10 --max-time 60 --retry 2 "$panel/manager/install.sh" -o "$installer" || exit 1
    # Check the bootstrap before it verifies the signed Agent.
    if ! echo "d8320d02bc3713233fdc30371ebdfcd51254725687a1c13b5412c1a39e2e2a08  $installer" | sha256sum -c --status - &&
       ! echo "47be624bd079a6b045d1a7c8e78910d2b1446058456685088623e9a004b78f4c  $installer" | sha256sum -c --status - &&
       ! echo "fa333b0f371dfda62f84ab7a72e917aee9aede6ac672b037cf88ec0dc5eaf485  $installer" | sha256sum -c --status - &&
       ! echo "ed655d844e55d7a5378d19c8016bcfa2706311a8739b7f85d225fb514b8d997b  $installer" | sha256sum -c --status -; then
        echo '面板安装脚本版本不匹配，请使用运维中心生成的安装命令。' >&2
        exit 1
    fi
    bash "$installer" "$panel" "$mode" || exit $?
    if ! systemctl is-active --quiet metron-agent || ! installed=$(/usr/local/bin/metron-agent version); then
        echo '无法确认 Agent 运行状态，请检查 metron-agent 服务。' >&2
        exit 1
    fi
    echo "Metron Agent $installed"
    if [[ $(printf '%s\n' 1.5.1 "$installed" | sort -V | head -n 1) != 1.5.1 ]]; then
        echo '当前 Agent 低于 1.5.1，请核对面板分发的签名包。' >&2
    fi
    exit 0
fi

if [[ -f /etc/redhat-release ]]; then
    release="centos"
elif grep -Eqi "debian" /etc/issue /proc/version 2>/dev/null; then
    release="debian"
elif grep -Eqi "ubuntu" /etc/issue /proc/version 2>/dev/null; then
    release="ubuntu"
elif grep -Eqi "centos|red hat|redhat" /etc/issue /proc/version 2>/dev/null; then
    release="centos"
else
    echo -e "${red}未检测到系统版本，请联系脚本作者！${plain}\n"
    exit 1
fi

arch=$(arch)
if [[ $arch == "x86_64" || $arch == "x64" || $arch == "amd64" ]]; then
    arch="64"
elif [[ $arch == "aarch64" || $arch == "arm64" ]]; then
    arch="arm64-v8a"
elif [[ $arch == "s390x" ]]; then
    arch="s390x"
else
    echo -e "${red}不支持的架构：${arch}${plain}"
    exit 1
fi

echo "架构: ${arch}"

if [ "$(getconf WORD_BIT)" != '32' ] && [ "$(getconf LONG_BIT)" != '64' ]; then
    echo "本软件不支持 32 位系统(x86)，请使用 64 位系统(x86_64)"
    exit 2
fi

install_base() {
    if [[ $release == "centos" ]]; then
        yum install epel-release -y
        yum install wget curl unzip tar crontabs socat -y
    else
        apt update -y
        apt install wget curl unzip tar cron socat -y
    fi
}

check_status() {
    systemctl is-active --quiet XrayR
}

download() {
    curl --fail --location --show-error --silent --retry 3 --connect-timeout 10 -o "$1" "$2"
}

install_XrayR() {
    mkdir -p /usr/local/XrayR/ || exit 1
    exec 9>/usr/local/XrayR/.install.lock || exit 1
    flock -n 9 || { echo '已有安装任务正在执行'; exit 1; }
    stage=$(mktemp -d /usr/local/XrayR/.install.XXXXXXXX) || exit 1
    trap 'rm -rf -- "$stage"' EXIT
    cd "$stage" || exit 1

    if [[ $# == 0 || -z ${1:-} ]]; then
        last_version=$(curl --fail --location --show-error --silent --retry 3 \
            "https://api.github.com/repos/${github_repo}/releases/latest" |
            sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
        if [[ -z $last_version ]]; then
            echo -e "${red}检测 XrayR 版本失败，可能是 GitHub API 限流或网络异常${plain}"
            exit 1
        fi
    else
        if [[ $1 == v* || $1 == V* ]]; then
            last_version=$1
        else
            last_version="V.$1"
        fi
    fi

    [[ $last_version =~ ^[vV]?\.?[0-9]+\.[0-9]+\.[0-9]+([+-][A-Za-z0-9.-]+)?$ ]] || { echo "版本号无效";exit 1; }
    echo -e "检测到 XrayR 版本：${last_version}，开始安装"
    download XrayR-linux.zip \
        "${github_url}/releases/download/${last_version}/XrayR-linux-${arch}.zip" || {
        echo -e "${red}下载 XrayR ${last_version} 失败${plain}"
        exit 1
    }

    download XrayR-linux.zip.dgst "${github_url}/releases/download/${last_version}/XrayR-linux-${arch}.zip.dgst" || exit 1
    digest=$(awk '/^SHA(2-)?256=/ {print $2}' XrayR-linux.zip.dgst)
    [[ $digest =~ ^[a-fA-F0-9]{64}$ ]] && echo "$digest  XrayR-linux.zip" | sha256sum -c - || {
        echo "XrayR SHA-256 校验失败，未替换程序"
        exit 1
    }
    unzip -o XrayR-linux.zip || {
        echo -e "${red}解压 XrayR-linux.zip 失败${plain}"
        exit 1
    }
    rm -f XrayR-linux.zip XrayR-linux.zip.dgst

    # Release 中若不是标准文件名 XrayR，则自动把唯一的 XrayR-* 二进制改名。
    if [[ ! -f XrayR ]]; then
        xrayr_binary=$(find . -maxdepth 1 -type f -name 'XrayR-*' -print -quit)
        if [[ -z $xrayr_binary ]]; then
            echo -e "${red}解压后未找到 XrayR 或 XrayR-* 二进制文件${plain}"
            exit 1
        fi
        mv -f -- "$xrayr_binary" XrayR
        echo "已将 ${xrayr_binary#./} 重命名为 XrayR"
    fi

    if [[ ! -s XrayR ]]; then
        echo -e "${red}XrayR 二进制文件不存在或为空${plain}"
        exit 1
    fi
    chmod +x XrayR || exit 1
    banner=$(./XrayR version) || exit 1
    if [[ ( $last_version == V.9.12.* || $last_version == V.9.13.* ) && $banner != "XrayR ${last_version#V.} "* ]]; then
        echo "版本与下载目标不符，未替换程序"
        exit 1
    fi
    # Verify recovery space and local configuration before replacing a running installation.
    if [[ -f /usr/local/XrayR/XrayR ]]; then
        if [[ -f /etc/XrayR/config.yml && ! -s /etc/XrayR/config.yml ]]; then
            echo "配置为空，未替换程序。请先检查 /etc/XrayR/config.yml"
            exit 1
        fi
        local available needed
        available=$(df -Pk /usr/local/XrayR | awk 'END {print $4}')
        needed=$(du -sk /usr/local/XrayR/XrayR XrayR /etc/XrayR 2>/dev/null | awk '{s+=$1} END{print s+8192}')
        if [[ ! $available =~ ^[0-9]+$ || $available -lt $needed ]]; then
            echo "备份及更新空间不足，未替换程序"
            exit 1
        fi
    fi
    download XrayR.sh "${raw_base}/XrayR.sh" && bash -n XrayR.sh || exit 1
    active=0
    if [[ -f /usr/local/XrayR/XrayR ]]; then
        check_status && active=1
        backup=$(mktemp -d /usr/local/XrayR/backup.XXXXXXXX) || exit 1
        cp -p /usr/local/XrayR/XrayR "$backup/XrayR" || exit 1
        for config_file in /etc/XrayR/*.{yml,yaml,json} /etc/XrayR/rulelist; do
            [[ -f $config_file ]] || continue
            cp -p "$config_file" "$backup/" || exit 1
        done
        echo "已备份旧程序和配置到 $backup"
    fi

    mkdir -p /etc/XrayR/
    fresh_install=0
    [[ ! -f /etc/XrayR/config.yml ]] && fresh_install=1
    for config_file in geoip.dat geosite.dat config.yml dns.json route.json custom_outbound.json custom_inbound.json rulelist; do
        if [[ ! -f /etc/XrayR/$config_file ]]; then
            download "$config_file.new" "${raw_base}/config/${config_file}" && install -m 0644 "$config_file.new" "/etc/XrayR/$config_file" || {
                echo -e "${red}下载配置文件 ${config_file} 失败${plain}"
                exit 1
            }
        fi
    done

    if [[ ! -e /etc/systemd/system/XrayR.service ]]; then
        download XrayR.service "${raw_base}/XrayR.service" || exit 1
        install -m 0644 XrayR.service /etc/systemd/system/XrayR.service || exit 1
        systemctl daemon-reload || exit 1
    fi
    install -m 0755 XrayR.sh /usr/bin/XrayR || exit 1
    ln -sfn /usr/bin/XrayR /usr/bin/xrayr || exit 1
    for asset in geoip.dat geosite.dat; do
        if [[ -f $asset && ! -e /usr/local/XrayR/$asset ]]; then mv "$asset" /usr/local/XrayR/ || exit 1; fi
    done
    mv -f XrayR /usr/local/XrayR/XrayR || exit 1

    if [[ $fresh_install == 1 ]]; then
        echo -e "${green}XrayR ${last_version}${plain} 安装完成，等待手动配置"
        echo "NaiveProxy 请参考 config/naive.example.yml，9.12.29 起面板可选 H2（TCP）、H3（UDP）或双协议。请按需放行端口。"
        echo "全新安装，请先编辑 /etc/XrayR/config.yml，配置完成后执行：systemctl enable --now XrayR"
    elif [[ $active == 1 ]]; then
        if systemctl restart XrayR && sleep 3 && check_status; then
            echo -e "${green}XrayR ${last_version} 安装并启动成功${plain}"
        else
            echo '新版本启动失败，正在恢复原程序' >&2
            if cp -p "$backup/XrayR" "$stage/previous" && mv -f "$stage/previous" /usr/local/XrayR/XrayR &&
               systemctl restart XrayR && sleep 3 && check_status; then
                echo '旧程序已恢复运行' >&2
            else
                echo "回滚失败，请检查 $backup 和服务日志" >&2
            fi
            exit 1
        fi
    else
        echo '程序已安装，服务保持停止。核对配置后执行 systemctl enable --now XrayR'
    fi

    if [[ $last_version == V.9.12.33 || $last_version == V.9.13.* ]]; then
        echo '请在面板节点列表的订阅健康检查中核对版本、REALITY、传输、Vision 和公钥摘要，刷新订阅后实测。启用 HY2 自动跳跃需 nft、网络管理权限及放行对应 UDP 范围。'
    fi
    cd "$cur_dir" || exit 1
    echo "XrayR 管理脚本已安装，可执行：XrayR"
}

echo -e "${green}开始安装${plain}"
install_base
install_XrayR "${1:-}"
