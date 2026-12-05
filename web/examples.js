const contract = {type:'object',properties:{id:{type:'integer'},name:{type:'string',minLength:1},role:{enum:['reader','editor']},active:{type:'boolean'}},required:['id','name','role'],additionalProperties:false};
export const scenarios = {
  validate: [
    {name:'API 联调 · 找到三个问题',left:contract,right:{id:'usr_42',name:'Moon',role:'admin',debug:true}},
    {name:'AI 输出 · 检查结构化结果',left:{type:'object',properties:{title:{type:'string'},confidence:{type:'number',minimum:0,maximum:1},sources:{type:'array',items:{type:'string'},minItems:1}},required:['title','confidence','sources'],additionalProperties:false},right:{title:'月球观测摘要',confidence:1.2,sources:[]}},
    {name:'有效样本 · 全部通过',left:contract,right:{id:42,name:'Moon',role:'reader',active:true}},
    {name:'未知关键字 · 明确拒绝',left:{type:'string',pattern:'^[a-z]+$'},right:'hello'},
  ],
  infer: [
    {name:'多份样本 · 推导可选字段',left:[{id:1,name:'Moon',active:true,tags:['api']},{id:2,name:null,tags:['cli','moonbit']},{id:3,tags:[]}]},
    {name:'设备遥测 · 数值类型合并',left:[{sensor:'temp-01',value:21,unit:'C'},{sensor:'temp-02',value:21.8,unit:'C'},{sensor:'door-01',value:true}]},
    {name:'数组样本 · 合并元素结构',left:[[{sku:'M01',count:1}],[{sku:'M02',count:2,note:'fragile'}],[]]},
  ],
  compare: [
    {name:'新版本 · 新增必填与收紧枚举',left:contract,right:{...contract,properties:{...contract.properties,role:{enum:['reader']},region:{type:'string'}},required:['id','name','role','region']}},
    {name:'放宽输入 · integer → number',left:{type:'object',properties:{score:{type:'integer'}},required:['score'],additionalProperties:false},right:{type:'object',properties:{score:{type:'number'}},required:['score'],additionalProperties:false}},
    {name:'联合类型 · 需要人工复核',left:{anyOf:[{type:'null'},{type:'string'}]},right:{type:'string'}},
  ],
  redact: [
    {name:'测试样本 · 递归隐藏敏感字段',left:{request_id:'demo-0042',user:{id:42,name:'Demo User',email:'demo@example.test',phone:'DEMO-PHONE'},sessions:[{token:'DEMO-TOKEN-NOT-REAL',active:true}],authorization:'Bearer DEMO-NOT-A-REAL-KEY'}},
    {name:'大小写与数组 · 路径审计',left:{users:[{Email:'alice@example.test',role:'reader'},{Email:'bob@example.test',role:'editor'}],API_KEY:'DEMO-KEY-NOT-REAL',notes:'备注自由文本不在自动脱敏范围内'}},
  ],
};
export const operations = {
  validate:{title:'给数据一次上线前的检查',hint:'检查类型、必填项与约束，精确定位每个不符合契约的字段。',left:'契约 / schema.json',right:'待检查数据 / payload.json',run:'运行检查'},
  infer:{title:'从真实样本，长出第一份契约',hint:'输入样本组成的 JSON 数组。缺失字段变为可选，null 和混合类型保留为联合类型。',left:'独立观察样本 / samples.json',run:'推导契约'},
  compare:{title:'版本升级，先看影响范围',hint:'分析两份契约接受的数据范围。潜在破坏会阻止通过，无法证明的变化标为人工复核。',left:'原有契约 / old.json',right:'新契约 / next.json',run:'分析变更'},
  redact:{title:'分享样本，保留结构与边界',hint:'递归替换指定字段的整个值，并列出命中的 JSON Pointer。请在分享前人工复查。',left:'原始样本 / sample.json',run:'生成脱敏样本'},
};
