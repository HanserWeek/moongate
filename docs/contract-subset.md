# 数据契约边界

MoonGate v0.1 实现限定的 JSON Schema 结构子集，不宣称完整实现任何 draft。`$schema` 是说明性元数据，不会加载元模式或改变算法。

| 类别 | 支持项 |
| --- | --- |
| 基础 | 布尔契约、`type`（字符串或唯一类型数组）、`enum`、`const`、`anyOf` |
| 对象 | `properties`、`required`、`additionalProperties`（布尔或子契约） |
| 数组 | `items`（单一子契约）、`minItems`、`maxItems` |
| 字符串 | `minLength`、`maxLength`，按 Unicode 标量值计数 |
| 数字 | `minimum`、`maximum`，包含边界 |
| 注释 | `$schema`、`$id`、`title`、`description`、`default`、`examples`、`$comment`、`deprecated`、`readOnly`、`writeOnly`，只作注释 |

不支持 `$ref`、`$defs`、`pattern`、`format`、`oneOf`、`allOf`、`not`、条件契约、元组数组、`uniqueItems`、`multipleOf`、排他数值边界等。未知关键字返回 `invalid_schema` 和 `unsupported_keyword`，不能被静默忽略。

推导的对象默认 `additionalProperties: false`，这是严格样本回归策略。生产 API 可能需要手动开放额外字段。必填项取对应对象样本的字段交集；样本不足会低估实际数据范围。空数组输出 `items: {}`。不会从有限观测猜测枚举、最值、格式或业务规则。

## 比较方向

请求输入模式检查 `L(old) ⊆ L(next)`：旧调用方发送的数据是否仍被新服务接受。

响应输出模式检查 `L(next) ⊆ L(old)`：新服务可能返回的数据是否仍被旧客户端接受。

比较类型、必填、额外字段、递归对象与数组、枚举/常量、范围约束。它是保守分析：组合约束可能产生误报，`breaking` 表示**潜在破坏**。有变化的 `anyOf` 返回 `review`，`compatible` 为 `null`。没有静态风险时返回 `compatible`。

反例生成使用合成候选值，每份 `witness` 都重新校验，保证来源契约接受、目标契约拒绝。反例是具体证据；没有反例不是兼容性证明。搜索最多 8 层、每层约 128 个候选、最多返回 5 个反例；枚举最多取 32 项，构造字符串最多 64 个字符，构造数组最多 8 项。

## 资源与隐私限制

- 请求上限 1,048,576 个 UTF-16 代码单元；CLI 单文件上限 1 MiB。解析器默认最大嵌套深度 128；校验和比较最大递归深度 64。
- JSON 重复键报错。网页「格式化」会使用宿主格式化器合并重复键，并提示；原始运行和 CLI 保留原文由 MoonBit 解析。
- 单次校验/变更报告最多 200 条，触顶会标记 `limit_reached`。浏览器 5 秒后终止 Worker 并重建引擎。
- 数字采用 IEEE 754 双精度。超过安全整数范围的 ID 应使用字符串；不是任意精度验证器。
- 脱敏按字段名、不区分大小写匹配，整个命中值替换为字符串 `[REDACTED]`，会改变字段类型。建议对脱敏结果重新推导契约。自定义 keys 替换默认列表。
- 没有自由文本隐私检测、加密或安全保证，请人工复查后分享。

网页只加载静态资产，用户数据在 Worker 内存处理，无统计追踪、远程 AI、API Key 或数据上传。刷新/关闭页面清除会话。静态托管方仍收到普通资源请求；点击 GitHub 链接会访问 GitHub。
