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
全新安装后先编辑 `/etc/XrayR/config.yml`，配置完成后执行 `systemctl enable --now XrayR`。原有的指定版本更新方式继续可用。

## 联合安装 Metron Agent 1.4.0 与 XrayR

新 VPS 请先在 [SSPanel-Metron](https://github.com/jameqq/SSPanel-Metron) 运维中心选择“新增节点 / VPS”，生成一次性绑定码。优先使用面板生成的安装命令。也可以下载本仓库的脚本，使用自己的 HTTPS 面板地址运行以下命令。

```bash
curl -fsSL https://raw.githubusercontent.com/jameqq/XrayR-release1/master/install.sh -o install.sh &&
bash install.sh --with-agent https://panel.example.org
```

请先在面板部署并签署 Agent 1.4.0 的 amd64 和 arm64 程序包。安装或更新完成后脚本会检查服务并显示本机实际版本。若版本偏旧，请先核对面板分发的签名包。

此入口校验匹配的面板安装脚本 SHA-256，然后交给面板的 `full` 流程。请在终端提示时输入绑定码，勿将它拼进命令。面板脚本校验签名并启动 Agent，使用固定提交的安装器下载 XrayRP 正式版。脚本校验失败时不会降级到未验证的安装方式。

- 新机需使用支持 systemd 和 OpenSSL 3.x 或 1.1.1 的 Linux amd64 或 arm64。OpenSSL 1.1.1 通过 Python 3 标准库 ctypes 调用系统 libcrypto.so.1.1 验证 Ed25519 签名，验签失败即停止。安装后手动配置 ApiHost、NodeID 和 ApiKey，再启动 XrayR。等待心跳，在运维中心分别升级 Agent 和 XrayR。
- 已有 Shell 或 Docker 后端请在面板选择仅安装 Agent，避免重新安装后端。已绑定主机可使用原绑定网站的升级入口，或用本版脚本执行 `bash install.sh --update-agent https://panel.example.org`。请替换为绑定时的面板地址。此命令只升级 Agent，检查原身份和任务状态、校验签名并备份原文件，不重装或重启 XrayR。
- 面板安装脚本有更新时，请使用后台生成的配套命令。不要关闭校验。

# Docker 安装

将本仓库的 docker-compose.yml 和 config 目录放到 /root/XrayR-release，在本机填写 config/config.yml，确认使用独立、可写的持久化配置目录。切勿提交真实配置。

```bash
cd /root/XrayR-release
docker compose pull xrayr
docker compose up -d --no-deps xrayr
```

旧版客户端将 `docker compose` 换为 `docker-compose`。新部署默认固定 `docker.io/jamqi20/xray2023:V.9.13.2`，手动部署可在同目录的 `.env` 设置 `XRAYR_TAG=V.9.13.1` 回退。通过 SSPanel-Metron 升级时，选择已同步的固定标签，Agent 会锁定摘要并仅重建 xrayr。不要同时手动更新。

Shell 安装使用 XrayRP 的 Release 包和同名 .dgst。指定版本可传完整标签，如 `XrayR update V.9.12.20`，纯数字版本按 V. 前缀解析。面板管理已安装的 XrayR.service 时只替换验证过的程序并通过 systemd 重启，不重新运行安装脚本。

### 9.12.32 更新和回退

Shell 安装器先校验下载包和管理脚本。更新时请预留一份旧程序的空间。原程序及顶层 YAML、JSON 和 rulelist 保存在输出提示的 backup 目录，备份含敏感配置，请妥善保管。原服务正在运行时才重启，重启失败或 3 秒后未运行则恢复旧程序并返回失败。该检查只确认服务状态，更新后还需核对节点心跳和真实连接。人工回退时停止服务、用备份内的 XrayR 替换 /usr/local/XrayR/XrayR 后启动，保留流量队列。

Docker 部署请在 docker-compose.yml 中直接填写固定镜像标签或完整摘要，例如 docker.io/jamqi20/xray2023:V.9.12.32。保留 image 字段的字面值供 Agent 核对。更新前记录旧镜像摘要并备份 config，先 pull 再 up，回退时改回旧摘要并重复上述步骤。

9.12.31 起，SSPanel 节点通过原有心跳上报 REALITY 要求和 VLESS 传输、加密开关及 Vision 生效状态，不上报解密参数。更新后请核对节点编辑页的订阅诊断。旧后端不需要新增配置。对使用 XHTTP 的节点，分别核对 ClashMeta、V2Ray-VLESS 和 Shadowrocket 的路径、模式和实际连接。保持现有 Agent 与生产服务不变时，只需更新安装文件，无需执行安装命令。

9.12.32 在替换旧程序前检查可用空间及已有配置是否为空。程序启动后，从 SSPanel 节点列表展开「订阅健康检查」。VLESS 节点心跳会附带版本、传输、XHTTP 模式、Vision 和公钥摘要。报告不含解密密钥。旧版上报缺少字段时显示待上报。升级前备份配置并保留队列，如需回退可固定 V.9.12.31。配置非空检查不能替代客户端实连。

## 9.13.2 与 Agent 1.5.1

升级前核对面板流量核查页。Agent 将阻止存在隔离文件、无法读取队列或积压超过 2 分钟的实例升级。先核对网络、时钟和账单，保留队列文件。恢复和备份仍可执行。Shell 安装器校验 9.12 和 9.13 的程序版本及发布摘要。Docker 手动升级先拉取固定版本，成功后执行 `docker compose up -d --no-deps xrayr`，保留配置挂载。

## 9.12.33 与 Agent 1.4.1

REALITY 目标 TLS、SNI 与短 ID 核对在订阅健康检查中查看。HY2 自动跳跃仅限直连 IPv4，需预留并放行 UDP 端口，安装 nft 并确认网络管理权限。默认不更改容器权限。启用示例为 `port=443|port_hop_enable=1|mport=25000-25100|hop_interval=15`。刷新订阅前先检查就绪报告并实测公网 UDP。回退先关闭自动跳跃，确认规则已清理，再恢复旧配置和 V.9.12.32。
