# 架构与复现

```mermaid
flowchart LR
  Browser[中文工作台] --> Worker[Web Worker]
  Worker --> JS[MoonBit 编译生成的 ESM]
  CLI[Node CLI] --> JS
  SDK[JavaScript SDK] --> JS
  JS --> Core[MoonBit engine]
  Core --> Infer[多样本推导]
  Core --> Validate[契约校验]
  Core --> Compare[兼容性分析]
  Compare --> Witness[生成并验证反例]
  Core --> Redact[字段脱敏]
```

算法在 `engine/*.mbt`。`api/api.mbt` 公开 ABI，SDK 做 JSON 编解码，CLI 做文件读取与退出码转换，网页做编辑与展示。没有另一份 JavaScript 校验器。`execute(String) -> String` 使用 JSON 协议。`ok` 表示请求正确处理，`valid` 才表示校验通过。

无 npm 运行依赖。预编译引擎在 `web/engine.js`，干净克隆后只需 Node.js 就能演示。修改 MoonBit 后运行 `npm run build` 更新 release ESM 与 SHA-256 元信息。CI 先测试预构建产物，再用官方 stable 重建并测试。

本地验证工具链：`moonc v1.0.0-rc1+3c0520448 (2026-11-26)`，`moon 0.1.20261126`，Node `v24.22.3`。CI 的 stable 随官方更新，日志记录实际版本；不声称不同编译器版本输出字节相同。

## 验证方法

1. `moon check --target js --deny-warn` 与 `moon fmt --check`。
2. `moon test --target js`、`moon test --target wasm-gc`：各 24 项 MoonBit 测试。
3. `npm test`：44 项 Node 测试，包括 34 个契约判定、全部演示、40 轮固定种子样本、324 组契约组合的不变量、反例验证、CLI 错误码、重复键、上限和脱敏不变性。
4. 浏览器实测四个主要流程，Node 测试不替代浏览器检查。
5. `npm run benchmark` 包括序列化、解析与引擎调用，报告环境、100 次中位数/P95。不作未经测量的跨语言性能声明。

有限语料不是正确性证明，当前未通过完整 JSON Schema 官方套件。

## 设计决策

- 保留 null 与缺失值的区别；整数与小数合并为 number。
- 使用 RFC 6901 指针，转义 `~` 与 `/`。
- lint 先于校验，未知功能直接报错。
- 静态分析和反例互补，没找到反例不等于兼容。
- 用 DOM `textContent` 展示用户数据，避免把 JSON 当 HTML。
- 脱敏构造新值，审计不复制原始敏感值。
