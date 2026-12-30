# aglow API 参考

aglow 的 Python SDK 接口与 E2B 兼容；CLI 与 MCP 提供等价的命令行/工具化操作。

## 常用 Sandbox 方法

| 方法 | 说明 |
|------|------|
| `Sandbox.create(...)` | 创建沙箱 |
| `Sandbox.connect(sandbox_id)` | 连接/恢复已创建的沙箱 |
| `Sandbox.list()` | 列出沙箱 |
| `sb.get_info()` | 查询沙箱详情 |
| `sb.pause()` | 暂停沙箱（保留内存快照） |
| `sb.kill()` | 销毁沙箱 |
| `sb.resize(cpu=..., memory=..., disk_size_mb=..., rootfs_size=...)` | 运行中扩容 CPU/内存/磁盘（仅向上，返回 `ResizeResponse`） |
| `sb.run_code(code)` | 在沙箱中执行 Python 代码 |
| `sb.commands.run(cmd)` | 在沙箱中执行 Shell 命令 |
| `sb.files.read/write/list/remove(...)` | 读写与管理沙箱内文件 |

## `Sandbox.create()` 参数

| 参数 | 类型 | 说明 |
|------|------|------|
| `template` | str | 沙箱模板 ID |
| `timeout` | int | 沙箱最大存活秒数 |
| `allow_internet_access` | bool | 是否允许出网，默认 True |
| `metadata` | dict | 扩展元数据 |
| `cpu_count` | int | 创建规格 CPU，单位毫核（如 `4000` = 4 vCPU），发送为 `cpu` |
| `memory_mb` | int | 创建规格内存，单位 MiB，发送为 `memory` |
| `rootfs_size` | str | 创建规格 rootfs，Kubernetes quantity（如 `"20Gi"`），512 MiB 步进，仅向上，发送为 `rootfsSize` |

## 运行中扩容 `sb.resize()`

`POST {api_url}/sandboxes/{sandbox_id}/resize`，请求字段：

| 字段 | 单位 | 说明 |
|------|------|------|
| `cpu` | 毫核 | 目标总量，须为整 vCPU（1000 毫核的倍数），如 `4000` = 4 vCPU |
| `memory` | MiB | 目标总量，增量（目标减当前）须按 128 MiB 对齐 |
| `diskSizeMB` | MiB | 目标可写 rootfs 总量，512 MiB 步进，仅向上扩容 |
| `rootfsSize` | Kubernetes quantity | 目标 rootfs（如 `"4Gi"`），512 MiB 步进；与 `diskSizeMB` 同时给出时需一致 |

- 至少传一个维度，省略的维度保持不变；不支持缩容，仅运行态可扩容；目标超出模板上限返回 409。
- Python/Node 的 `create`/`connect`/`clone`/`fork` 返回实例均带 `resize`。
- Python SDK 参数：`cpu` / `memory` / `disk_size_mb` / `rootfs_size`；Node SDK 参数：
  `cpu` / `memory` / `diskSizeMB` / `rootfsSize`；Go SDK：`ResizeOptions{CPU, Memory,
  DiskSizeMB, RootfsSize}`；CLI：`--cpu` / `--memory` / `--disk-size-mb` / `--rootfs-size`；
  MCP：`sandbox_resize` 的 `cpu` / `memory` / `disk_size_mb` / `rootfs_size`。
- 响应顶层：`cpu_milli`（毫核）、`memory_mb`（MiB）、`disk_size_mb`（MiB）以及
  `resources.{cpu,memory,disk}`；每项含 `status`（`applied`/`skipped`/`failed`/`unknown`）、
  `requested`/`previous`/`current`/`message`，其中 `resources.disk` 的数值单位为**字节**。
- 错误：404 为沙箱不存在（Python `SandboxNotFoundError` / Node
  `SandboxNotFoundError` / Go 匹配 `ErrSandboxNotFound`）；400（参数不合法/缩容）、
  409（状态不允许或超出模板上限）、501（后端不支持）等返回带 HTTP 状态码与消息的
  错误（Python/Node `ApiError`，Go `*APIError`）。401/403 为鉴权错误。无目标、非正、
  超过 `4294967295` 或非法目标在发请求前报错。

## 存储卷配额、在线扩容与用量查询

- 创建卷：`POST {api_url}/volumes`（或 `/v2/volumes`）支持可选 `sizeGB`（GiB，正整数，省略表示不限制）。
  - Python：`Volume.create(name=..., driver=..., size_gb=10)` / `Volume.create_with_private_data(..., size_gb=10)`
  - Node：`Volume.create({ name, driver, sizeGb: 10 })` / `Volume.createWithPrivateData({ ..., sizeGb: 10 })`
  - Go：`client.CreateVolume(ctx, CreateVolumeOptions{Name, Driver, SizeGB: 10})`
  - CLI：`agcli volume create --name <name> [--driver <driver>] [--size-gb <N>]`
- 在线扩容：`POST {api_url}/volumes/{volumeID}/resize`，请求体 `{"sizeGB": <N>}`（仅向上扩容，相等幂等返回 `200`，缩容 `400`，`deleting` 返回 `409`，驱动不支持 `501`）。
  - Python：`Volume.resize(volume_id, size_gb)` / `vol.resize(size_gb)`
  - Node：`Volume.resize(volumeId, sizeGb)` / `vol.resize(sizeGb)`
  - Go：`client.ResizeVolume(ctx, volumeID, sizeGB)`
  - CLI：`agcli volume resize <volume-id> --size-gb <N>`
- 用量查询：`GET {api_url}/volumes/{volumeID}/usage`，返回 `{"capacityBytes", "usedBytes", "usedInodes"}`。
  - Python：`Volume.get_usage(volume_id)` / `vol.get_usage()`
  - Node：`Volume.getUsage(volumeId)` / `vol.getUsage()`
  - Go：`client.GetVolumeUsage(ctx, volumeID)`
  - CLI：`agcli volume usage <volume-id>`
- 列表与详情响应（`GET /volumes`、`GET /volumes/{id}`）解析 `sizeGB` 到 `size_gb` / `sizeGb` / `SizeGB`，CLI 表格展示 `SIZE_GB`（未限制显示 `-`）。
- 错误映射：404 → Python/Node `VolumeNotFoundError`、Go `ErrVolumeNotFound`；401/403 → `AuthenticationException` / `AuthenticationError` / `ErrAuthentication`；400/409/501 → `ApiError` / `*APIError`。客户端会提前拒绝非正整数及非法 `volume_id`。

## 执行结果字段

```python
result = sb.run_code("...")
result.logs.stdout  # 标准输出列表
result.logs.stderr  # 标准错误列表
result.text         # 主要结果文本
result.error        # 执行异常（None 表示成功）
result.results      # 富文本输出（图表、HTML 等）
```

## MCP 工具（`agcli mcp serve`）

| 工具 | 说明 |
|------|------|
| `sandbox_create` | 创建沙箱，返回 `sandbox_id`、`template_id`、`domain`；支持可选 `cpu`（毫核）、`memory`（MiB）、`rootfs_size`（quantity） |
| `sandbox_list` | 列出沙箱 |
| `sandbox_info` | 查询沙箱详情 |
| `sandbox_pause` | 暂停沙箱 |
| `sandbox_connect` | 连接/恢复沙箱 |
| `sandbox_kill` | 销毁沙箱 |
| `sandbox_resize` | 运行中扩容：`sandbox_id` + `cpu`/`memory`/`disk_size_mb`/`rootfs_size` |
| `sandbox_run_code` | 执行 Python 代码 |
| `sandbox_exec` | 执行 Shell 命令（返回 `exit_code`/`stdout`/`stderr`） |
| `sandbox_file_read` | 读取文本文件 |
| `sandbox_file_write` | 写入文本文件 |
| `sandbox_file_list` | 列出目录 |
| `template_list` | 列出模板 |

## 配置

连接与认证配置与 E2B 兼容，可直接沿用已有的 E2B 配置方式。

## 账单与用量

账单、用量、配额与事件查询接口见 `references/billing.md`。
