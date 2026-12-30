# aglow 账单与用量查询参考

aglow 提供只读的账单、计量、配额与租户事件查询能力，支持 Python SDK、`agcli` 命令行
和 `agcli mcp serve` 工具。账单相关接口需要具备控制面查询权限的 API Key；
连接与认证配置沿用 E2B 兼容方式（与 `Sandbox` 相同）。

## Python SDK

```python
from aglow.billing import Billing

billing = Billing()
overview = billing.overview(bill_month="2026-12")
print(overview.credit_limit, overview.mtd, overview.remaining)
print([(row.sku_code, row.amount) for row in overview.breakdown])
```

### 方法

| 方法 | 说明 | 主要参数 |
|------|------|----------|
| `overview(bill_month=None)` | 账单总览（授信、当月消费、未结、剩余额度、SKU 拆解） | `bill_month`：`YYYY-MM`，默认当月 |
| `settlements()` | 月度账单与核销记录 | 无 |
| `usage(bill_month=None, meter_slug=None, window_size=None)` | 用量窗口（按 meter 统计） | `meter_slug` 默认 `platform_credit_spend`；`window_size`：`MINUTE`/`HOUR`/`DAY`，默认 `DAY` |
| `tags(bill_month, tag_key)` | 标签成本分摊（两个参数必填） | `bill_month`、`tag_key`（如 `project`） |
| `metering_summary(bill_month=None, mode=None, view=None, tag_key=None, resource_id=None, from_time=None, to_time=None)` | 计量汇总 | `mode`：`today`/`month`/`range`；`view`：`sku`/`tag`/`time`/`resource`（默认 `sku`）；`tag_key` 默认 `project` |
| `metering_trends(site_code=None, template_id=None, hours=None)` | 计量趋势桶 | `hours` 默认 `24` |
| `resource_slices(resource_id, bill_month=None, mode=None, tag_key=None, from_time=None, to_time=None)` | 单个资源的计量时间切片 | `resource_id` 必填 |
| `metering_export(bill_month=None, mode=None, view=None, tag_key=None, resource_id=None, from_time=None, to_time=None)` | 导出计量 CSV | 返回 `ExportFile(filename, content)` |
| `quotas()` | 配额上限与实时占用 | 无 |
| `events(level=None, range=None, search=None, site_code=None, page=None, page_size=None)` | 租户生命周期/审计事件 | `level`：`warning`/`normal`；`range`：`1h`/`24h`/`7d`/`30d`；分页默认第 1 页、每页 20 条 |
| `events_export(level=None, range=None, search=None, site_code=None)` | 导出事件 CSV | 返回 `ExportFile(filename, content)` |

### 返回对象

- 金额、余额、用量字段使用高精度十进制数（Python 中为 `decimal.Decimal`，不会转成浮点）。
- `overview()` 返回 `BillingOverview`（`bill_month`、`credit_limit`、`mtd`、`unpaid`、`occupied`、`remaining`、`usage_pct`、`alert_threshold`、`breakdown`）。
- `usage()` 返回 `Usage`（`meter_slug`、`window_size`、`total`、`rows`）。
- `metering_summary()` / `resource_slices()` 返回 `MeteringSummary`（`bill_month`、`mode`、`range`、`view`、`from_time`、`to_time`、`rows`、`total`、`tags`）。
- `events()` 返回 `EventPage`（`items`、`total`、`page`、`page_size`）。
- `metering_export()` / `events_export()` 返回 `ExportFile`（`filename`、`content`）。

### 时间与范围规则

- `bill_month` 使用 `YYYY-MM` 格式，格式非法时请求前即报错。
- `from_time` / `to_time` 支持 RFC3339、`YYYY-MM-DDTHH:MM:SS`、`YYYY-MM-DD HH:MM:SS`、`YYYY-MM-DDTHH:MM`、`YYYY-MM-DD`。
- `mode="range"` 不允许跨月；非法时间会返回参数错误。

## CLI（`agcli billing ...`）

```bash
agcli billing overview --bill-month 2026-12
agcli billing settlements --json
agcli billing usage --bill-month 2026-12 --window-size DAY
agcli billing tags --bill-month 2026-12 --tag-key project
agcli billing metering-summary --bill-month 2026-12 --view sku
agcli billing metering-trends --hours 24
agcli billing metering-slices sbx-123 --bill-month 2026-12
agcli billing metering-export --bill-month 2026-12 -o metering.csv
agcli billing quotas
agcli billing events --level warning --range 24h --page 1 --page-size 20
agcli billing events-export --range 7d -o events.csv
```

| 子命令 | 说明 |
|--------|------|
| `billing overview [--bill-month YYYY-MM]` | 账单总览 |
| `billing settlements` | 月度账单与核销记录 |
| `billing usage [--bill-month] [--meter-slug] [--window-size]` | 用量窗口 |
| `billing tags --bill-month YYYY-MM --tag-key KEY` | 标签成本分摊 |
| `billing metering-summary [--bill-month] [--mode] [--view] [--tag-key] [--resource-id] [--from] [--to]` | 计量汇总 |
| `billing metering-trends [--site-code] [--template-id] [--hours]` | 计量趋势 |
| `billing metering-slices <resource-id> [--bill-month] [--mode] [--tag-key] [--from] [--to]` | 资源计量切片 |
| `billing metering-export [summary filters] [-o FILE]` | 导出计量 CSV（默认输出到 stdout） |
| `billing quotas` | 配额与实时占用 |
| `billing events [--level] [--range] [--search] [--site-code] [--page] [--page-size]` | 租户事件 |
| `billing events-export [event filters] [-o FILE]` | 导出事件 CSV（默认输出到 stdout） |

所有子命令支持 `--json` 输出机器可读 JSON；连接参数与其它 `agcli` 命令一致。
导出子命令在 `--json` 下输出 `{"filename", "content"}`（指定 `-o FILE` 时为
`{"filename", "path"}`）。

## MCP 工具（`agcli mcp serve`）

以下只读工具与上面的 SDK/CLI 能力对应：

| 工具 | 说明 |
|------|------|
| `billing_overview` | 账单总览；参数 `bill_month` |
| `billing_settlements` | 月度账单与核销记录 |
| `billing_usage` | 用量窗口；参数 `bill_month`、`meter_slug`、`window_size` |
| `billing_tags` | 标签成本分摊；参数 `bill_month`、`tag_key`（必填） |
| `metering_summary` | 计量汇总；参数 `bill_month`、`mode`、`view`、`tag_key`、`resource_id`、`from`、`to` |
| `metering_trends` | 计量趋势；参数 `site_code`、`template_id`、`hours` |
| `metering_resource_slices` | 资源计量切片；参数 `resource_id`（必填）、`bill_month`、`mode`、`tag_key`、`from`、`to` |
| `metering_export` | 导出计量 CSV，返回 `filename` 与 `content`（CSV 文本） |
| `billing_quotas` | 配额上限与实时占用 |
| `billing_events` | 租户事件；参数 `level`、`range`、`search`、`site_code`、`page`、`page_size` |
| `billing_events_export` | 导出事件 CSV，返回 `filename` 与 `content`（CSV 文本） |

## 常见错误

- 认证失败或权限不足：确认 API Key 有效并具备控制面查询权限。
- 参数错误：检查 `bill_month` 格式、必填参数（`tag_key`、`resource_id`）以及时间范围是否跨月。
- 调用失败时 SDK 会抛出包含状态码与业务错误信息的异常，CLI 会在 stderr 输出错误并返回非零退出码，MCP 工具会返回 `isError` 结果。
