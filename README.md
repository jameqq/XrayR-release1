# XRayR
A Xray backend framework that can easily support many panels.

一个基于Xray的后端框架，支持V2ay,Trojan,Shadowsocks协议，极易扩展，支持多面板对接

Find the source code here: [jameqq/XrayRP](https://github.com/jameqq/XrayRP)

# 详细使用教程

[教程](https://xrayr-project.github.io/XrayR-doc/)

# 一键安装

```
bash <(curl -Ls https://raw.githubusercontent.com/jameqq/XrayR-release1/master/install.sh)
```
# Docker 安装

将本仓库的 docker-compose.yml 和 config 目录放到 /root/XrayR-release，在本机填写 config/config.yml，确认使用独立、可写的持久化配置目录。切勿提交真实配置。

```bash
cd /root/XrayR-release
docker compose pull xrayr
docker compose up -d --no-deps xrayr
```

旧版客户端将 `docker compose` 换为 `docker-compose`。默认镜像为 `docker.io/jamqi20/xray2023:latest`。通过 SSPanel-Metron 升级时，选择已同步的固定标签，Agent 会锁定摘要并仅重建 xrayr。不要同时手动更新。

Shell 安装使用 XrayRP 的 Release 包和同名 .dgst。指定版本可传完整标签，如 `XrayR update V.9.12.20`，纯数字版本按 V. 前缀解析。面板管理已安装的 XrayR.service 时只替换验证过的程序并通过 systemd 重启，不重新运行安装脚本。
