# aglow Node.js / TypeScript SDK 参考（`@aglow-org/sdk`）

`@aglow-org/sdk` 为 Node.js / TypeScript 应用提供与 E2B 兼容的扶光（Aglow）沙箱 SDK，支持 ESM 与 CommonJS。

## 安装

要求：Node.js `>= 18`。

```bash
npm install @aglow-org/sdk
```

## 环境变量

解析优先级：显式 `ConfigOptions` > `AGLOW_*` > `E2B_*`（仅 URL 与 API Key）> 默认值。

- `AGLOW_API_URL`：API Gateway 根地址（默认 `http://127.0.0.1:8080`）
- `AGLOW_API_KEY`：租户 API Key
- `AGLOW_TEMPLATE_ID`：默认模板标识（如 `coding-agent:1.2.0`）
- `AGLOW_SANDBOX_DOMAIN`：数据面虚拟域名后缀（`runCode` / `commands` / `files` 必填）
- `AGLOW_PROXY_SCHEME`：数据面协议（`http` / `https`；`AGLOW_PROXY_PORT_HTTP=443` 时默认 `https`）
- `AGLOW_PROXY_NODE_IP` / `AGLOW_PROXY_PORT_HTTP`：自定义代理 IP 与端口

## 导入入口

- 根入口：`@aglow-org/sdk`（导出 `Sandbox`、`Template`、`Volume`、`VolumeInfo`、`Billing`、`Config`、`AglowError`、`ApiError`、`AuthenticationError`、`SandboxNotFoundError`）
- 领域子路径：
  - `@aglow-org/sdk/core`（`Config`、`resolveConfig`）
  - `@aglow-org/sdk/sandbox`（`Sandbox`、`Template`、`Volume`、`VolumeInfo` 及 `Resize*` 类型）
  - `@aglow-org/sdk/billing`（`Billing` 及账单/计量类型）

## 沙箱全生命周期

```ts
import { Sandbox } from "@aglow-org/sdk";

let sb = await Sandbox.create({
  template: "coding-agent:1.2.0",
  timeout: 600,
  metadata: { project: "quickstart-demo" },
});
try {
  // 执行代码
  const codeRes = await sb.runCode("x = 21\nx * 2");
  console.log("runCode:", codeRes.text);

  // 执行 Shell 命令
  const cmdRes = await sb.commands.run("echo hello aglow && uname -m");
  console.log("cmd:", cmdRes.exitCode, cmdRes.stdout.trim());

  // 读写文件
  await sb.files.write("/tmp/demo.txt", "hello aglow");
  console.log("file:", await sb.files.read("/tmp/demo.txt"));

  // 暂停与恢复
  await sb.pause();
  sb = await Sandbox.connect(sb.sandboxId);

  // 在线扩容（仅向上扩容：CPU 毫核，内存/磁盘 MiB）
  const resizeRes = await sb.resize({ cpu: 4000, memory: 4096 });
  console.log(resizeRes.cpu_milli, resizeRes.memory_mb, resizeRes.resources?.cpu?.status);
} finally {
  await sb.kill();
}
```

也可以在创建时指定规格：

```ts
const sb = await Sandbox.create({
  cpuCount: 4000, // 毫核，4000 = 4 vCPU
  memoryMb: 2048, // MiB
  rootfsSize: "20Gi",
});
```

## 模板与持久化存储卷（Volume）

```ts
import { Template, Volume } from "@aglow-org/sdk/sandbox";

const templates = await Template.list();
console.log(templates.map((t) => t.templateID));

const vol = await Volume.create({ name: "data-vol", driver: "juicefs", sizeGb: 10 });
const resized = await vol.resize(20);
console.log(resized.sizeGb);

const usage = await vol.getUsage();
console.log(usage.capacityBytes, usage.usedBytes, usage.usedInodes);
```

## 账单、用量、配额与事件（只读）

```ts
import { Billing } from "@aglow-org/sdk/billing";

const billing = new Billing();

const overview = await billing.overview({ billMonth: "2026-12" });
console.log(overview.creditLimit, overview.mtd, overview.remaining); // decimal strings

const quotas = await billing.quotas();
console.log(quotas.usedCpu, "/", quotas.maxTotalCpu);

const usage = await billing.usage({ billMonth: "2026-12", windowSize: "DAY" });
console.log(usage.total, usage.rows.length);

const summary = await billing.meteringSummary({ billMonth: "2026-12", view: "sku" });
console.log(summary.total, summary.rows.length);

const csv = await billing.meteringExport({ billMonth: "2026-12" });
console.log(csv.filename, csv.content.length);

const events = await billing.events({ range: "24h", page: 1, pageSize: 20 });
console.log(events.total);
```

> 金额、余额与用量在 Node.js SDK 中以十进制字符串返回，避免浮点精度丢失。

## 错误处理

```ts
import {
  AglowError,
  ApiError,
  AuthenticationError,
  Sandbox,
  SandboxNotFoundError,
} from "@aglow-org/sdk";

try {
  await Sandbox.connect("missing-id");
} catch (err) {
  if (err instanceof AuthenticationError) {
    console.error("认证失败:", err.statusCode, err.message);
  } else if (err instanceof SandboxNotFoundError) {
    console.error("沙箱不存在:", err.message);
  } else if (err instanceof ApiError || err instanceof AglowError) {
    console.error("调用失败:", err.message);
  }
}
```
