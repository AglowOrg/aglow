# aglow 完整示例

## create.py — 创建沙箱并查看信息

```python
from aglow import Sandbox

with Sandbox.create(template="<template-id>") as sandbox:
    print("sandbox info:", sandbox.get_info())
```

## exec_code.py — 执行 Python 代码

```python
from aglow import Sandbox

with Sandbox.create() as sandbox:
    result = sandbox.run_code('print("hello aglow"); 6 * 7')
    print(result.logs.stdout, result.text, result.error)
```

## cmd.py — 执行 Shell 命令

```python
from aglow import Sandbox

with Sandbox.create() as sandbox:
    result = sandbox.commands.run("echo hello aglow")
    print(result.exit_code, result.stdout)
```

## read.py — 读写沙箱内文件

```python
from aglow import Sandbox

with Sandbox.create() as sandbox:
    sandbox.files.write("/tmp/hello.txt", "hello aglow")
    content = sandbox.files.read("/tmp/hello.txt")
    print(content)
```

## pause.py — 暂停与恢复

```python
from aglow import Sandbox

sb = Sandbox.create()
try:
    sb.pause()
    sb2 = Sandbox.connect(sb.sandbox_id)
    print(sb2.get_info())
    sb2.kill()
finally:
    try:
        sb.kill()
    except Exception:
        pass
```

## network_no_internet.py — 完全断网

```python
from aglow import Sandbox

with Sandbox.create(allow_internet_access=False) as sandbox:
    r = sandbox.commands.run("echo offline")
    print(r.stdout)
```

## resize.py — 创建规格与运行中扩容

```python
from aglow import Sandbox

with Sandbox.create(cpu_count=4000, memory_mb=2048, rootfs_size="20Gi") as sandbox:
    result = sandbox.resize(cpu=4000, memory=2048, disk_size_mb=4096)
    print(result.cpu_milli, result.memory_mb, result.disk_size_mb)
    print(result.resources["cpu"].status, result.resources["disk"].status)
    sandbox.resize(memory=4096)
```

## volume.py — 存储卷配额创建、在线扩容与用量查询

```python
from aglow import Volume

vol = Volume.create(name="data-vol", driver="juicefs", size_gb=10)
print(vol.volume_id, vol.size_gb)
vol.resize(20)
usage = vol.get_usage()
print(usage.capacity_bytes, usage.used_bytes, usage.used_inodes)
```

## billing.py — 账单、用量、配额与事件查询

```python
from aglow.billing import Billing

billing = Billing()
overview = billing.overview(bill_month="2026-12")
print(overview.credit_limit, overview.mtd, overview.remaining)
print(billing.quotas())
print(billing.metering_summary(bill_month="2026-12", view="sku").total)
```

## CLI 示例

```bash
agcli health
agcli template list
agcli billing quotas
agcli billing overview --bill-month 2026-12
sid="$(agcli create --template coding-agent:1.2.0)"
agcli run --sandbox "$sid" "print('hello aglow')"
agcli exec --sandbox "$sid" "echo hello"
agcli files write --sandbox "$sid" /tmp/a.txt "hello"
agcli files read --sandbox "$sid" /tmp/a.txt
agcli pause "$sid"
agcli connect "$sid"
agcli resize "$sid" --cpu 4000 --memory 2048 --disk-size-mb 4096
agcli kill "$sid"
agcli volume create --name data-vol --driver juicefs --size-gb 10
agcli volume resize data-vol --size-gb 20
agcli volume usage data-vol --json
```

## MCP stdio 配置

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

连接与认证配置与 E2B 兼容，沿用已有的 E2B 配置即可。
