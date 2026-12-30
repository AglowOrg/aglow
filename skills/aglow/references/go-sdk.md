# aglow Go SDK 参考（`github.com/agloworg/aglow-go`）

`github.com/agloworg/aglow-go` 为 Go 应用提供与 E2B 兼容的扶光（Aglow）沙箱 SDK。

## 安装

要求：Go `>= 1.22`。

```bash
go get github.com/agloworg/aglow-go@v0.6.5
```

## 环境变量

解析优先级：显式 `Config` > `AGLOW_*` > `E2B_*`（仅 URL 与 API Key）> 默认值。

- `AGLOW_API_URL`：API Gateway 根地址（默认 `http://127.0.0.1:8080`）
- `AGLOW_API_KEY`：租户 API Key
- `AGLOW_TEMPLATE_ID`：默认模板标识（如 `coding-agent:1.2.0`）
- `AGLOW_SANDBOX_DOMAIN`：数据面虚拟域名后缀（`RunCode` / `Commands` / `Files` 必填）
- `AGLOW_PROXY_SCHEME`：数据面协议（`http` / `https`）
- `AGLOW_PROXY_NODE_IP` / `AGLOW_PROXY_PORT_HTTP`：自定义代理 IP 与端口

## 导入路径

- 根包（兼容门面）：`github.com/agloworg/aglow-go`
- 领域子包：
  - `github.com/agloworg/aglow-go/core`（共享 `Config`、`NewConfigFromEnv`、`DefaultAPIURL`）
  - `github.com/agloworg/aglow-go/sandbox`（沙箱、模板、Volume 与 `ResizeSandbox`）
  - `github.com/agloworg/aglow-go/billing`（账单、用量、配额与事件只读查询）

## 沙箱全生命周期

```go
package main

import (
	"context"
	"fmt"
	"log"

	aglow "github.com/agloworg/aglow-go"
)

func main() {
	ctx := context.Background()
	client := aglow.NewClientFromEnv()
	defer client.Close()

	cpu, mem := uint32(2000), uint32(4096)
	sb, err := client.Create(ctx, aglow.CreateOptions{
		TemplateID: "coding-agent:1.2.0",
		CPU:        &cpu,
		Memory:     &mem,
		RootfsSize: "20Gi",
	})
	if err != nil {
		log.Fatal(err)
	}
	defer func() { _ = sb.Kill(ctx) }()

	// 执行代码
	res, err := sb.RunCode(ctx, "x = 21\nx * 2", aglow.RunCodeOptions{})
	if err != nil {
		log.Fatal(err)
	}
	fmt.Println("run_code:", res.Text)

	// 暂停与恢复
	if err := sb.Pause(ctx); err != nil {
		log.Fatal(err)
	}
	sb, err = client.Connect(ctx, sb.SandboxID, aglow.ConnectOptions{})
	if err != nil {
		log.Fatal(err)
	}

	// 在线扩容（CPU 毫核，内存/磁盘 MiB）
	resized, err := client.ResizeSandbox(ctx, sb.SandboxID, aglow.ResizeOptions{
		CPU:    aglow.Uint32Ptr(4000),
		Memory: aglow.Uint32Ptr(4096),
	})
	if err != nil {
		log.Fatal(err)
	}
	fmt.Printf("resized: cpu=%d mem=%d\n", resized.CPUMilli, resized.MemoryMB)
}
```

> `sb.Commands` 与 `sb.Files` 直接透传自上游沙箱实例，可用于执行 Shell 命令及读写文件。

## 模板与持久化存储卷（Volume）

```go
templates, err := client.ListTemplates(ctx)
if err != nil {
	log.Fatal(err)
}
fmt.Println("templates:", len(templates))

vol, err := client.CreateVolume(ctx, aglow.CreateVolumeOptions{
	Name:   "data-vol",
	Driver: "juicefs",
	SizeGB: 10,
})
if err != nil {
	log.Fatal(err)
}
resized, err := client.ResizeVolume(ctx, vol.VolumeID, 20)
if err != nil {
	log.Fatal(err)
}
usage, err := client.GetVolumeUsage(ctx, resized.VolumeID)
if err != nil {
	log.Fatal(err)
}
fmt.Printf("volume bytes=%d/%d inodes=%d\n", usage.UsedBytes, usage.CapacityBytes, usage.UsedInodes)
```

## 账单、用量、配额与事件（只读）

```go
package main

import (
	"context"
	"fmt"
	"log"

	"github.com/agloworg/aglow-go/billing"
)

func main() {
	ctx := context.Background()
	client := billing.NewClientFromEnv()

	overview, err := client.Overview(ctx, billing.OverviewOptions{BillMonth: "2026-12"})
	if err != nil {
		log.Fatal(err)
	}
	fmt.Printf("credit=%s mtd=%s remaining=%s\n", overview.CreditLimit, overview.MTD, overview.Remaining)

	quotas, err := client.Quotas(ctx)
	if err != nil {
		log.Fatal(err)
	}
	fmt.Printf("cpu=%d/%d\n", quotas.UsedCPU, quotas.MaxTotalCPU)

	summary, err := client.MeteringSummary(ctx, billing.MeteringOptions{BillMonth: "2026-12", View: "sku"})
	if err != nil {
		log.Fatal(err)
	}
	fmt.Println("metering total:", summary.Total)

	csvFile, err := client.MeteringExport(ctx, billing.MeteringOptions{BillMonth: "2026-12"})
	if err != nil {
		log.Fatal(err)
	}
	fmt.Printf("export=%s bytes=%d\n", csvFile.Filename, len(csvFile.Content))
}
```

> 金额、余额与用量在 Go SDK 中保持十进制字符串，避免浮点精度丢失。
