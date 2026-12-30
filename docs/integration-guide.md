# 扶光（Aglow）外部接入指南

> 本文档对应扶光 SDK / CLI **`0.6.5`**，面向外部开发者接入与集成使用。

## 1. 统一命名与分发矩阵

| 维度 | 统一包名 / 制品 | 说明 |
|---|---|---|
| Python SDK | 发行包名 `aglow-sdk`；导入名 `aglow` | Python `>= 3.9`，通过 PyPI 安装 |
| Node.js / TS SDK | `@aglow-org/sdk` | Node.js `>= 18`，兼容 ESM / CJS，导出 `.`、`./core`、`./sandbox`、`./billing` |
| Go SDK | `github.com/agloworg/aglow-go` | Go `>= 1.22`，版本标签使用 `v<version>`（当前 `v0.6.5`） |
| CLI 工具 | `agcli`（单文件静态二进制） | 支持 `linux`/`darwin`/`windows` × `amd64`/`arm64`，提供一键安装脚本与 `SHA256SUMS.txt` |
| Agent Skill | `aglow`（`skills/aglow/`） | 含 `SKILL.md` 及 API、账单、Python/Node/Go 示例参考文档 |
| 默认示例模板 | `coding-agent:1.2.0` | 其他已发布模板以控制台 `/tools` 或 `agcli template list` 为准（如 `browser-cdp:1.2.0`、`desktop:1.1.0`） |

## 2. 安装命令

### 2.1 Python SDK（`aglow-sdk`）

```bash
pip install aglow-sdk
```

Python 版本要求：`>= 3.9`。安装后导入名保持 `from aglow import Sandbox`。

### 2.2 Node.js / TS SDK（`@aglow-org/sdk`）

```bash
npm install @aglow-org/sdk
```

Node.js 版本要求：`>= 18`。

### 2.3 Go SDK（`github.com/agloworg/aglow-go`）

```bash
go get github.com/agloworg/aglow-go@v0.6.5
```

Go 版本要求：`>= 1.22`。

### 2.4 CLI（`agcli`）

**Linux / macOS 一键安装（自动识别系统与架构，并校验 `SHA256SUMS.txt`）：**

```bash
curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh | bash

# 安装指定版本或自定义目录
curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh \
  | bash -s -- --version 0.6.5 --install-dir /usr/local/bin

# 若使用自定义镜像源，通过 --base-url 或 AGLOW_DOWNLOAD_BASE_URL 覆盖
curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh \
  | bash -s -- --base-url "https://<mirror>/agcli" --version latest
```

**Windows PowerShell 一键安装：**

```powershell
irm https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.ps1 | iex
```

**手动下载与校验：**

```bash
VERSION=0.6.5
BASE="https://github.com/AglowOrg/aglow/releases/download/v${VERSION}"
curl -fsSL "${BASE}/agcli-linux-amd64" -o agcli
curl -fsSL "${BASE}/SHA256SUMS.txt" -o SHA256SUMS.txt
grep "agcli-linux-amd64" SHA256SUMS.txt | sha256sum -c -
chmod +x agcli && sudo mv agcli /usr/local/bin/agcli
agcli version
```

## 3. 环境变量规范与域名说明

解析优先级（Python / Node / Go / CLI 完全一致）：**显式参数 / CLI Flag > `AGLOW_*` > `E2B_*`（仅 URL 与 API Key） > 默认值**。

| 环境变量 | 必填 | 默认值 | 所属平面 | 说明 |
|---|---|---|---|---|
| `AGLOW_API_URL` | 是 | `http://127.0.0.1:8080` | 控制面 | API Gateway 根地址（例如 `https://api.<your-domain>`） |
| `AGLOW_API_KEY` | 是 | 无 | 控制面 | 租户 API Key；账单/配额/事件/沙箱写操作需具备控制面 `full` 权限 |
| `AGLOW_TEMPLATE_ID` | 否 | 无 | 控制面 | 默认模板标识（如 `coding-agent:1.2.0`） |
| `AGLOW_SANDBOX_DOMAIN` | **数据面调用必填** | 无（生产按实际泛域名配置） | 数据面 | 沙箱虚拟域名后缀；`run_code`/`commands.run`/`files`/`pty` 访问 `<port>-<sandboxID>.<domain>` |
| `AGLOW_PROXY_SCHEME` | 否 | `proxy_port==443` 时为 `https`，否则 `http` | 数据面 | 数据面协议（`http` 或 `https`） |
| `AGLOW_PROXY_NODE_IP` | 否 | 无 | 数据面 | 内网/VPC 直连代理 IP（绕过 DNS 解析，保留 `Host` 与 HTTPS SNI） |
| `AGLOW_PROXY_PORT_HTTP` | 否 | `80` | 数据面 | 数据面代理端口（`1`–`65535`） |
| `AGLOW_MCP_TEMPLATE_ID` | 否 | `mcp-gateway` | 数据面 | `Sandbox.create(mcp=...)` 默认模板 |

### 控制面与数据面接入模式

1. **控制面（`AGLOW_API_URL`）**：负责沙箱生命周期（`create`/`list`/`info`/`pause`/`connect`/`resize`/`kill`）、模板/快照/存储卷管理、账单/用量/配额/事件查询（`/openapi/v1/*`）以及远端 HTTP MCP（`POST <AGLOW_API_URL>/mcp`）。
2. **数据面（`AGLOW_SANDBOX_DOMAIN` + `AGLOW_PROXY_SCHEME` / `AGLOW_PROXY_PORT_HTTP` / `AGLOW_PROXY_NODE_IP`）**：
   - **生产泛域名 HTTPS 模式（推荐）**：
     ```bash
     export AGLOW_API_URL="https://api.<your-domain>"
     export AGLOW_API_KEY="<api-key>"
     export AGLOW_SANDBOX_DOMAIN="<sandbox-wildcard-domain>"
     export AGLOW_PROXY_SCHEME="https"
     export AGLOW_PROXY_PORT_HTTP="443"
     ```
   - **内网 / VPC 代理直连模式**：
     ```bash
     export AGLOW_API_URL="https://api.<your-domain>"
     export AGLOW_API_KEY="<api-key>"
     export AGLOW_SANDBOX_DOMAIN="<sandbox-internal-domain>"
     export AGLOW_PROXY_NODE_IP="<proxy-vpc-ip>"
     export AGLOW_PROXY_SCHEME="http"
     export AGLOW_PROXY_PORT_HTTP="80"
     ```

## 4. 最小可运行示例代码

### 4.1 Python SDK：沙箱全生命周期

```python
from aglow import Sandbox

# 创建 → 执行代码 → Shell 命令 → 文件读写 → 暂停/恢复 → 在线扩容 → 销毁
sb = Sandbox.create(
    template="coding-agent:1.2.0",
    timeout=600,
    metadata={"project": "quickstart-demo"},
)
try:
    code_res = sb.run_code("x = 21\nx * 2")
    print("run_code:", code_res.text)

    cmd_res = sb.commands.run("echo hello aglow && uname -m")
    print("cmd:", cmd_res.exit_code, cmd_res.stdout.strip())

    sb.files.write("/tmp/demo.txt", "hello aglow")
    print("file:", sb.files.read("/tmp/demo.txt"))

    sb.pause()
    sb = Sandbox.connect(sb.sandbox_id)
    print("resumed state:", sb.get_info().state)

    # 在线扩容（单位：CPU 毫核，内存 MiB）
    resize_res = sb.resize(cpu=4000, memory=4096)
    print("resized:", resize_res.cpu_count, resize_res.cpu_milli, resize_res.memory_mb)
finally:
    sb.kill()
```

### 4.2 Python SDK：账单、用量、配额与事件（只读）

```python
from aglow.billing import Billing

billing = Billing()

overview = billing.overview(bill_month="2026-12")
print("credit:", overview.credit_limit, "mtd:", overview.mtd, "remaining:", overview.remaining)

quotas = billing.quotas()
print("cpu:", quotas.used_cpu, "/", quotas.max_total_cpu)

usage = billing.usage(bill_month="2026-12", window_size="DAY")
print("usage total:", usage.total, "windows:", len(usage.rows))

summary = billing.metering_summary(bill_month="2026-12", view="sku")
print("metering total:", summary.total)

csv_file = billing.metering_export(bill_month="2026-12")
print("export:", csv_file.filename, "bytes:", len(csv_file.content))

events = billing.events(range="24h", page=1, page_size=20)
print("events:", events.total)
```

> 金额、余额与用量在 Python SDK 中解析为 `decimal.Decimal`，避免浮点精度损失。Node.js / Go 示例分别见 `skills/aglow/references/node-sdk.md` 与 `skills/aglow/references/go-sdk.md`。

### 4.3 `agcli` 常用命令

```bash
export AGLOW_API_URL="https://api.<your-domain>"
export AGLOW_API_KEY="<api-key>"
export AGLOW_TEMPLATE_ID="coding-agent:1.2.0"

agcli health
agcli template list
agcli billing quotas
agcli billing overview --bill-month 2026-12
agcli billing metering-summary --bill-month 2026-12 --view sku

sid="$(agcli create)"
agcli run --sandbox "$sid" "print('hello aglow')"
agcli exec --sandbox "$sid" -- echo hello
agcli files write --sandbox "$sid" /tmp/demo.txt "hello"
agcli files read --sandbox "$sid" /tmp/demo.txt
agcli pause "$sid"
agcli connect "$sid"
agcli resize "$sid" --cpu 4000 --memory 4096
agcli kill "$sid"
```

### 4.4 MCP 接入

**方式 A：本地 MCP stdio（`agcli mcp serve`）**

```json
{
  "mcpServers": {
    "aglow": {
      "command": "agcli",
      "args": ["mcp", "serve"],
      "env": {
        "AGLOW_API_URL": "https://api.<your-domain>",
        "AGLOW_API_KEY": "<api-key>",
        "AGLOW_TEMPLATE_ID": "coding-agent:1.2.0",
        "AGLOW_SANDBOX_DOMAIN": "<sandbox-wildcard-domain>",
        "AGLOW_PROXY_SCHEME": "https",
        "AGLOW_PROXY_PORT_HTTP": "443"
      }
    }
  }
}
```

> 包含 13 个沙箱/模板工具与 11 个只读账单/计量/配额/事件工具，详见 `skills/aglow/references/billing.md`。

**方式 B：远端控制面 HTTP JSON-RPC（`POST <AGLOW_API_URL>/mcp`）**

```bash
curl -fsS -X POST "${AGLOW_API_URL}/mcp" \
  -H "Content-Type: application/json" \
  -H "X-API-Key: ${AGLOW_API_KEY}" \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
```
