<div align="center">

# ◒ MoonGate / 月门

**让每次接口改动，都有证据。**

MoonBit 驱动的本地 JSON 数据契约工作台 · 浏览器 / CLI / SDK

[在线工作台](https://hanserweek.github.io/moongate/) · [三分钟演示](docs/demo.md) · [支持范围](docs/contract-subset.md) · [架构与验证](docs/architecture.md)

[![Verify MoonGate](https://github.com/HanserWeek/moongate/actions/workflows/verify.yml/badge.svg)](https://github.com/HanserWeek/moongate/actions/workflows/verify.yml)
[![MoonBit](https://img.shields.io/badge/Core-MoonBit-7152b8)](https://www.moonbitlang.com/)
[![License MIT](https://img.shields.io/badge/License-MIT-16785d)](LICENSE)

</div>

API 改了一个字段，旧调用方还能正常工作吗？AI 的结构化输出满足下游要求吗？测试样本可以分享吗？MoonGate 把这些问题变成可定位、可复现的检查报告。

## 已实现

| 能力 | 结果 |
| --- | --- |
| 多样本契约推导 | 合并嵌套对象/数组，识别可选字段、null 和联合类型 |
| 数据校验 | 检查结构子集，返回数据路径、契约路径与错误代码 |
| 版本兼容分析 | 区分请求/响应方向，报告潜在破坏与需要复核的变化 |
| **具体反例生成** | 搜索并验证来源契约接受、目标契约拒绝的合成 JSON |
| 字段脱敏 | 递归替换指定字段，不改变原输入，返回路径审计 |
| 工程集成 | CLI 退出码、JSON 报告、SDK、可导出的中文工作台 |

核心算法在 [engine](engine) 中用 MoonBit 实现，浏览器与 CLI 调用同一份编译产物。无 npm 运行依赖、无后端、无 API Key；用户 JSON 在本机内存处理。

## 一分钟启动

安装 [Node.js](https://nodejs.org/) 20 或更新版本，然后：

```bash
git clone https://github.com/HanserWeek/moongate.git
cd moongate
npm run dev
```

打开 **http://127.0.0.1:4173**。仓库包含预编译引擎，运行演示无需 MoonBit，无需 `npm install`。可选择内置 API、AI 输出、遥测与脱敏场景。

## CLI

```bash
node bin/moongate.mjs infer examples/observations.jsonl --jsonl
node bin/moongate.mjs validate examples/user.schema.json examples/user.valid.json
node bin/moongate.mjs validate examples/user.schema.json examples/user.invalid.json
node bin/moongate.mjs compare examples/user.schema.json examples/user.next.schema.json
node bin/moongate.mjs redact examples/private.fixture.json
```

第二条退出 `0`；第三、四条预期退出 `1`。`0` 表示通过，`1` 表示失败/潜在破坏/需复核，`2` 表示输入或契约错误。用 `-` 从 stdin 读取一个输入，`--help` 查看选项。

比较报告包含：

```json
{
  "ok": true,
  "mode": "input",
  "verdict": "breaking",
  "compatible": false,
  "changes": [{ "path": "/region", "severity": "breaking", "code": "required_added", "message": "A previously optional field is now required" }],
  "witnesses": [{ "value": { "id": 0, "name": "x", "role": "reader" }, "rejected_by": [{ "path": "/region", "schema_path": "/required", "code": "required", "message": "Missing required field: region" }] }]
}
```

上例省略其他 findings 和反例。每个返回反例都经两份契约重新校验，是具体数据证据。

## SDK

```js
import { infer, validate, compare, redact } from './sdk/index.mjs';
const { schema } = infer([{ id: 1 }, { id: 2, name: 'Moon' }]);
console.log(validate(schema, { id: 'wrong' }));
console.log(compare({ type: 'integer' }, { type: 'number' }, 'response'));
console.log(redact({ email: 'demo@example.test', id: 42 }));
```

MoonBit 导入 `HanserWeek/moongate/engine` 可调用 `infer`、`validate`、`compare`、`witnesses`、`redact`、`execute`。尚未发布到 Mooncakes/npm，使用本地模块或源码依赖。

## 修改与验证

安装[官方 MoonBit 工具链](https://www.moonbitlang.com/download)，再运行：

```bash
moon fmt --check
moon check --target js --deny-warn
moon test --target js
moon test --target wasm-gc
npm run build
npm test
npm run benchmark
```

已验证 24 项 MoonBit 测试（JS 与 Wasm GC）和 44 项 SDK/CLI 测试，包括 324 组契约组合的不变量检查。口径见 [架构文档](docs/architecture.md)。构建生成 `web/engine.js` 与 SHA-256 元信息，`MOON` 环境变量可指定工具链路径。

## 明确的边界

- 实现 JSON Schema **结构子集**，未知关键字报错，不是完整标准实现。
- 保守比较可能误报。变化的 anyOf 要人工复核，反例搜索不是完备证明。
- 推导反映样本，不能替代业务规则。脱敏按字段名匹配，无法发现自由文本里的全部隐私。
- 双精度数值，输入、深度、报告与搜索规模有限制，详见 [支持范围](docs/contract-subset.md)。

## 开源与参赛

原创建立算法、接口与界面，AI 辅助代码、测试和技术文档，维护者须理解并负责最终成果。参赛者自行撰写申报书、确认官方要求，详见 [演示与准备](docs/demo.md)。

原创代码采用 [MIT](LICENSE)。编译产物含 Apache-2.0 的 MoonBit core，保留 [来源与许可声明](THIRD_PARTY_NOTICES.md)。欢迎通过 Issues 提交真实需求与失败样本，请先清除敏感数据。
