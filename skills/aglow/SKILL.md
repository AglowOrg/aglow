---
name: aglow
description: >
  aglow 安全沙箱执行技能（兼容 E2B）。当需要安全执行 Python 代码、Shell 命令、
  读写隔离环境中的文件，或暂停/恢复沙箱时使用。
  适用场景：
  (1) 用户要求"在沙箱中执行代码"、"跑一段 Python"、"安全执行"、"隔离环境运行"；
  (2) 需要执行可能有副作用的代码（文件操作、网络请求、安装包等），希望通过沙箱隔离风险；
  (3) 需要读写沙箱内文件；
  (4) 需要暂停/恢复沙箱（保留内存快照以实现快速复用）；
  (5) 需要查询账单、用量、配额或租户事件。
  可通过 aglow Python / Node.js / Go SDK、agcli 命令行或 agcli mcp serve（MCP stdio）使用。
---

# aglow Skill

aglow 为 AI Agent 提供隔离的代码执行环境，SDK 接口与 E2B 兼容。
已有的 E2B 用法、连接与认证配置可以直接沿用；不熟悉 E2B 时，按下面的 aglow 示例使用即可。

## 安装

**Python SDK**（发行包名 `aglow-sdk`，导入名保持 `import aglow`，Python 3.9+）：

```bash
pip install aglow-sdk
```

**Node.js / TypeScript SDK**（Node.js 18+）：

```bash
npm install @aglow-org/sdk
```

**Go SDK**（Go 1.22+）：

```bash
go get github.com/agloworg/aglow-go@v0.6.5
```

**agcli**（单文件静态二进制，自动识别系统与架构并校验 `SHA256SUMS.txt`）：

```bash
# Linux / macOS 一键安装
curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh | bash

# 安装指定版本或自定义目录
curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh | bash -s -- --version 0.6.5 --install-dir /usr/local/bin

# 使用自定义镜像源
curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh | bash -s -- --base-url "https://<mirror>/agcli"
```

```powershell
# Windows PowerShell 一键安装
irm https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.ps1 | iex
```

支持 `linux` / `darwin` / `windows` × `amd64` / `arm64`。`agcli version` 输出与包版本一致的 `agcli <version>`。

### 环境变量

优先级：显式参数 / CLI flag > `AGLOW_*` > `E2B_*`（仅 URL / API Key）。

- `AGLOW_API_URL`：API 网关地址（例如 `https://api.<domain>`）
- `AGLOW_API_KEY`：租户 API Key
- `AGLOW_TEMPLATE_ID`：默认模板 ID（如 `coding-agent:1.2.0`）
- `AGLOW_SANDBOX_DOMAIN`：数据面虚拟域名后缀（`run_code` / `commands` / `files` 必填）
- `AGLOW_PROXY_SCHEME`：数据面协议（`http` / `https`；`AGLOW_PROXY_PORT_HTTP=443` 时默认 `https`）
- `AGLOW_PROXY_NODE_IP` / `AGLOW_PROXY_PORT_HTTP`：内网/自定义代理 IP 与端口

## 使用方式

### 方式一：Python SDK（推荐用于代码控制）

```python
from aglow import Sandbox

with Sandbox.create() as sb:
    result = sb.run_code("print('hello aglow'); 6 * 7")
    print(result.text)
```

### 方式二：agcli 命令行

```bash
agcli health
agcli template list
agcli create                         # 输出 sandbox ID
agcli create --cpu 4000 --memory 2048 --rootfs-size 20Gi  # 指定创建规格
agcli run --sandbox <id> "print('hello aglow')"
agcli exec --sandbox <id> "echo hello"
agcli files write --sandbox <id> /tmp/out.txt "hello"
agcli files read --sandbox <id> /tmp/out.txt
agcli pause <id>
agcli connect <id>
agcli resize <id> --cpu 4000 --memory 2048 --disk-size-mb 4096
agcli kill <id>
```

不传 `--sandbox` 时，`agcli run` / `agcli exec` 会创建临时沙箱并在结束后自动销毁（`--keep` 可保留）。
所有命令支持 `--json`，`exec` 会透传远端退出码。

### 方式三：MCP stdio（适用于支持 MCP 的 Agent）

在 MCP 客户端配置中加入：

```json
{
  "mcpServers": {
    "aglow": {
      "command": "agcli",
      "args": ["mcp", "serve"]
    }
  }
}
```

连接与认证沿用与 aglow/E2B 相同的环境配置。

可用工具：`sandbox_create`、`sandbox_list`、`sandbox_info`、`sandbox_pause`、
`sandbox_connect`、`sandbox_kill`、`sandbox_resize`、`sandbox_run_code`、
`sandbox_exec`、`sandbox_file_read`、`sandbox_file_write`、`sandbox_file_list`、
`template_list`。
`sandbox_create` 可传 `cpu`（毫核）、`memory`（MiB）、`rootfs_size`（Kubernetes quantity）；
`sandbox_resize` 可传 `sandbox_id` 与 `cpu`/`memory`/`disk_size_mb`/`rootfs_size`。
另有只读账单/用量工具（`billing_overview`、`billing_settlements`、`billing_usage`、
`billing_tags`、`metering_summary`、`metering_trends`、`metering_resource_slices`、
`metering_export`、`billing_quotas`、`billing_events`、`billing_events_export`），详见
`references/billing.md`。

> stdio 模式下 stdout 仅输出 MCP JSON-RPC 消息，日志走 stderr；不要用 shell 重定向污染 stdout。

## 账单与用量查询

aglow 还支持只读查询账单总览、结算记录、用量、计量汇总/趋势/导出、配额与租户事件：
Python 使用 `from aglow.billing import Billing`，命令行使用 `agcli billing ...`，
MCP 使用上面的 `billing_*` / `metering_*` 工具。账单接口需要具备控制面查询权限的
API Key，连接与认证沿用 E2B 兼容配置。完整参数与示例见 `references/billing.md`。

## 核心用法

### 执行 Python 代码

```python
from aglow import Sandbox

with Sandbox.create(template="<template-id>") as sb:
    result = sb.run_code("x = 21\nx * 2")
    print(result.logs.stdout)
    print(result.text)        # "42"
    print(result.error)       # None 表示成功
```

### 执行 Shell 命令

```python
from aglow import Sandbox

with Sandbox.create() as sb:
    r = sb.commands.run("echo hello && uname -m")
    print(r.exit_code, r.stdout, r.stderr)
```

### 读写沙箱文件

```python
from aglow import Sandbox

with Sandbox.create() as sb:
    sb.files.write("/tmp/out.txt", "hello")
    print(sb.files.read("/tmp/out.txt"))
```

### 网络访问控制

```python
from aglow import Sandbox

# 禁止沙箱访问互联网
with Sandbox.create(allow_internet_access=False) as sb:
    r = sb.commands.run("echo offline")
    print(r.stdout)
```

### 创建规格与运行中扩容

单位约定：CPU 为**毫核**（`4000` = 4 vCPU），内存/磁盘为 **MiB**，rootfs 为
Kubernetes quantity 字符串（如 `"20Gi"`）。运行中扩容仅支持运行态、仅向上扩容，
不能缩容；CPU 目标须为整 vCPU（1000 毫核的倍数），内存增量（目标减当前）须按
128 MiB 对齐，磁盘/rootfs 目标须为 512 MiB 步进，目标超出模板上限返回 409。
`Sandbox.create`/`connect`/`clone`/`fork` 返回的实例均带 `resize`。

```python
from aglow import Sandbox

# 创建时指定规格
sb = Sandbox.create(cpu_count=4000, memory_mb=2048, rootfs_size="20Gi")
try:
    # 运行中扩容（可只传单维度，或组合 cpu/memory/disk_size_mb/rootfs_size）
    result = sb.resize(cpu=4000, memory=2048, disk_size_mb=4096)
    print(result.cpu_milli, result.memory_mb, result.disk_size_mb)
    # resources.{cpu,memory,disk}.status: applied / skipped / failed / unknown
    print(result.resources["cpu"].status, result.resources["disk"].status)

    # 单维度
    sb.resize(memory=4096)
    sb.resize(rootfs_size="8Gi")
finally:
    sb.kill()
```

```bash
agcli create --cpu 4000 --memory 2048 --rootfs-size 20Gi
agcli resize <id> --cpu 4000 --memory 2048
agcli resize <id> --disk-size-mb 4096
agcli resize <id> --rootfs-size 8Gi --json
```

```json
{"tool": "sandbox_resize", "arguments": {"sandbox_id": "<id>", "cpu": 4000, "memory": 2048, "disk_size_mb": 4096}}
```

404 表示沙箱不存在；400/409/501 等返回错误并带 HTTP 状态码与服务端详情
（例如参数未对齐、CPU 非整 vCPU、内存增量非 128 MiB 对齐、磁盘非 512 MiB 步进、
非运行态、缩容、超出模板上限为 409、后端不支持为 501）。客户端会提前拒绝非正整数。

### 存储卷配额、在线扩容与用量查询

存储卷支持在创建时指定硬容量配额（单位 **GiB**），运行中仅支持**向上**在线扩容
（`sizeGB >= currentSizeGB`），并可查询真实已用空间与 inode 数：

```python
from aglow import Volume

vol = Volume.create(name="data-vol", driver="juicefs", size_gb=10)
print(vol.size_gb)            # 10
info = vol.resize(20)         # 在线扩容至 20 GiB，同时更新 vol.size_gb
print(info.size_gb)           # 20
usage = vol.get_usage()       # VolumeUsage(capacity_bytes, used_bytes, used_inodes)
print(usage.used_bytes, usage.used_inodes)
```

```bash
agcli volume create --name data-vol --driver juicefs --size-gb 10
agcli volume list
agcli volume get data-vol
agcli volume resize data-vol --size-gb 20
agcli volume usage data-vol --json
```

### 暂停与恢复

```python
from aglow import Sandbox

sb = Sandbox.create()
try:
    sb.pause()
    sb2 = Sandbox.connect(sb.sandbox_id)
    print(sb2.get_info())
finally:
    sb2.kill()
```

## 使用流程

1. **准备连接配置**：按 E2B 兼容的方式提供 aglow 的服务地址与凭据。
2. **创建沙箱**：`Sandbox.create()` / `agcli create` / MCP `sandbox_create`。
3. **执行任务**：`run_code`（Python 代码解释器）、`commands.run` / `agcli exec` / `sandbox_exec`（Shell）、files API。
4. **清理资源**：`with Sandbox.create(...) as sb:` 自动销毁，或显式 `kill()` / `sandbox_kill`。
5. **复用状态**：`pause()` + `Sandbox.connect(sandbox_id)`，不要重复创建。

## 常见问题

### 连接或认证失败

确认服务地址、凭据与服务状态正常；如使用自建服务，请联系服务管理员确认访问方式。
连接配置与 E2B 保持兼容，已有 E2B 配置可直接复用。

### 沙箱创建超时或调用失败

检查服务是否可用以及模板是否存在；沙箱操作完成后记得 `kill()` 或使用 `with` 语句释放资源。

## 详细参考

- Python SDK / CLI / MCP 工具参考：见 `references/api.md`
- 账单、用量、配额与事件查询：见 `references/billing.md`
- Python SDK & CLI 完整示例：见 `references/examples.md`
- Node.js / TypeScript SDK 安装与示例：见 `references/node-sdk.md`
- Go SDK 安装与示例：见 `references/go-sdk.md`
