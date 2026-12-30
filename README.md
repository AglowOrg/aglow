# 扶光（Aglow）SDK / CLI / Agent Skills

扶光（Aglow）为 AI Agent 与开发者提供隔离、高速的云端代码执行沙箱（兼容 E2B 接口）。本仓库提供公开接入文档、Agent Skills 以及 `agcli` 跨平台静态二进制发布。

## 安装矩阵

| 组件 | 平台 / 分发源 | 安装命令 |
|---|---|---|
| Python SDK | PyPI (`aglow-sdk`，导入名 `aglow`) | `pip install aglow-sdk` |
| Node.js / TS SDK | npm (`@aglow-org/sdk`) | `npm install @aglow-org/sdk` |
| Go SDK | GitHub (`AglowOrg/aglow-go`) | `go get github.com/agloworg/aglow-go@v0.6.5` |
| CLI (`agcli`) | GitHub Releases | `curl -fsSL https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.sh \| bash` |
| Agent Skills | GitHub (`skills/aglow/`) | 见下方 Skills 章节 |

### Windows PowerShell 安装 `agcli`

```powershell
irm https://github.com/AglowOrg/aglow/releases/latest/download/install-agcli.ps1 | iex
```

支持 `linux` / `darwin` / `windows` × `amd64` / `arm64`，安装脚本自动校验 `SHA256SUMS.txt`。如需使用自定义镜像源，可通过 `--base-url` 或环境变量 `AGLOW_DOWNLOAD_BASE_URL` 覆盖。

## 环境变量

解析优先级：显式参数 / CLI flag > `AGLOW_*` > `E2B_*`（仅 URL 与 API Key）> 默认值。

- `AGLOW_API_URL`：API Gateway 根地址（控制面必填）
- `AGLOW_API_KEY`：租户 API Key（控制面必填）
- `AGLOW_TEMPLATE_ID`：默认模板标识（如 `coding-agent:1.2.0`）
- `AGLOW_SANDBOX_DOMAIN`：沙箱虚拟域名后缀（数据面调用必填）
- `AGLOW_PROXY_SCHEME`：数据面协议（`http` / `https`；端口为 `443` 时默认 `https`）
- `AGLOW_PROXY_NODE_IP` / `AGLOW_PROXY_PORT_HTTP`：自定义代理 IP 与端口

## 快速开始

### Python SDK

```python
from aglow import Sandbox

with Sandbox.create(template="coding-agent:1.2.0") as sb:
    print(sb.run_code("6 * 7").text)
```

### Node.js / TypeScript SDK

```ts
import { Sandbox } from "@aglow-org/sdk";

const sb = await Sandbox.create({ template: "coding-agent:1.2.0" });
try {
  console.log((await sb.runCode("6 * 7")).text);
} finally {
  await sb.kill();
}
```

### Go SDK

详见 [github.com/agloworg/aglow-go](https://github.com/agloworg/aglow-go) 与 `skills/aglow/references/go-sdk.md`。

### CLI & MCP

```bash
agcli health
agcli template list
agcli run "print(6 * 7)"
agcli billing quotas
```

## Agent Skills

`skills/aglow/` 包含完整的扶光沙箱技能定义（`SKILL.md`）与分语言/分能力参考文档：

- `skills/aglow/references/api.md`：Python SDK / CLI / MCP 工具参考
- `skills/aglow/references/billing.md`：账单、用量、配额与事件查询
- `skills/aglow/references/examples.md`：Python SDK & CLI 示例
- `skills/aglow/references/node-sdk.md`：Node.js / TypeScript SDK 示例
- `skills/aglow/references/go-sdk.md`：Go SDK 示例

完整接入规范与环境变量说明见 [`docs/integration-guide.md`](docs/integration-guide.md)。

## 许可证

Apache License 2.0，见 `LICENSE`。
