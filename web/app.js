import {scenarios,operations} from './examples.js';
const $ = id => document.getElementById(id);
const pretty = value => JSON.stringify(value,null,2);
let op = 'validate', worker, ready = false, pending, lastResult, lastOp, sequence = 0, importTarget;
const drafts = {};
function setBusy(value){for(const node of document.querySelectorAll('textarea,select,#keys,#reset,[data-op],[data-format],[data-import],#use-schema'))node.disabled=value;}
function toast(message) { $('toast').textContent=message; $('toast').hidden=false; clearTimeout(toast.timer); toast.timer=setTimeout(()=>$('toast').hidden=true,4000); }
function createWorker() {
  ready=false; $('run').disabled=true;
  worker=new Worker(new URL('./worker.js',import.meta.url),{type:'module'});
  worker.onmessage=({data})=>{
    if(data.ready){ready=true;$('engine-state').textContent='● MoonBit 引擎就绪';$('run').disabled=!!pending;return;}
    if(!pending || data.id!==pending.id)return;
    const completedOp=pending.op;
    clearTimeout(pending.timeout);pending=null;setBusy(false);
    $('run').disabled=false;$('run').textContent=operations[op].run+' ↵';
    document.querySelector('.results').setAttribute('aria-busy','false');
    lastResult=data.result;lastOp=completedOp;render(data.result,data.ms,completedOp);
  };
  worker.onerror=()=>{
    if(pending)clearTimeout(pending.timeout);pending=null;ready=false;setBusy(false);
    $('engine-state').textContent='引擎加载失败 · 请刷新页面';
    $('run').disabled=true;toast('无法加载 MoonBit 引擎，请确认使用 HTTP 服务打开。');
  };
}
function clearReport() {
  lastResult=null;$('findings').replaceChildren();$('report').hidden=true;$('report').textContent='';
  $('result-summary').className='empty-result';$('result-summary').replaceChildren();
  const icon=document.createElement('span');icon.textContent='◎';
  const group=document.createElement('div'), title=document.createElement('h3'), hint=document.createElement('p');
  title.textContent='把变化变成可追溯的结果';hint.textContent='选择演示场景，或粘贴你的 JSON，点击运行。';group.append(title,hint);$('result-summary').append(icon,group);
  $('download').disabled=true;$('view-report').disabled=true;$('view-report').textContent='查看 JSON';$('use-schema').hidden=true;$('timing').textContent='READY';
}
function saveDraft(){drafts[op]={left:$('left').value,right:$('right').value,scenario:$('scenario').value};}
function selectOperation(next) {
  if(next===op && $('scenario').options.length)return;
  if(pending){toast('请等待当前操作完成');return;}
  if($('scenario').options.length)saveDraft();
  op=next;
  for(const tab of document.querySelectorAll('[data-op]')){tab.setAttribute('aria-selected',String(tab.dataset.op===op));tab.tabIndex=tab.dataset.op===op?0:-1;}
  const meta=operations[op];$('operation-title').textContent=meta.title;$('operation-hint').textContent=meta.hint;$('left-label').textContent=meta.left;$('right-label').textContent=meta.right||'';
  const single=!meta.right;$('right-panel').hidden=single;document.querySelector('.editors').classList.toggle('single',single);
  $('options').hidden=op!=='compare'&&op!=='redact';$('mode-label').hidden=op!=='compare';$('keys-label').hidden=op!=='redact';
  updateNote();$('run').textContent=meta.run+' ↵';$('run').disabled=!ready;
  $('scenario').replaceChildren(...scenarios[op].map((s,i)=>{const option=document.createElement('option');option.value=i;option.textContent=s.name;return option;}));
  if(drafts[op]){$('left').value=drafts[op].left;$('right').value=drafts[op].right;$('scenario').value=drafts[op].scenario;}else loadScenario();
  clearReport();updateMeta();
}
function updateNote(){
  $('option-note').textContent=op==='compare'?($('mode').value==='input'?'检查：旧契约允许的请求，是否仍能被新契约接受。':'检查：新契约可能产生的响应，是否仍被旧客户端接受。'):'按字段名不区分大小写匹配；自由文本中的隐私不会自动识别。自定义列表会替换默认列表。';
}
function loadScenario(){const example=scenarios[op][Number($('scenario').value)||0];$('left').value=pretty(example.left);$('right').value=example.right===undefined?'':pretty(example.right);clearReport();updateMeta();}
function updateMeta(){for(const side of ['left','right'])$(side+'-meta').textContent=`JSON · ${$(side).value.split('\n').length} lines · ${new TextEncoder().encode($(side).value).length.toLocaleString()} bytes`;}
function requestText(){
  const left=$('left').value,right=$('right').value;
  if(!left.trim() || (operations[op].right&&!right.trim()))throw new Error('请先填写需要处理的 JSON。');
  if(op==='infer')return `{"op":"infer","samples":${left}}`;
  if(op==='validate')return `{"op":"validate","schema":${left},"value":${right}}`;
  if(op==='compare')return `{"op":"compare","old":${left},"next":${right},"mode":${JSON.stringify($('mode').value)}}`;
  return `{"op":"redact","value":${left},"keys":${JSON.stringify($('keys').value.split(',').map(s=>s.trim()).filter(Boolean))}}`;
}
function run(){
  if(!ready || pending)return;
  let request;try{request=requestText();if(request.length>1048576)throw new Error('请求过大，请使用小于 1 Mi 字符的样本。');}catch(error){toast(error.message);return;}
  clearReport();setBusy(true);$('run').disabled=true;$('run').textContent='处理中…';document.querySelector('.results').setAttribute('aria-busy','true');
  const id=++sequence;
  pending={id,op,timeout:setTimeout(()=>{
    worker.terminate();pending=null;setBusy(false);document.querySelector('.results').setAttribute('aria-busy','false');
    render({ok:false,error:{code:'timeout',message:'计算超过 5 秒，已取消。请减少输入规模。'}},5000,op);createWorker();$('run').textContent=operations[op].run+' ↵';
  },5000)};
  worker.postMessage({id,request});
}
function element(tag,text,className){const node=document.createElement(tag);if(text!==undefined)node.textContent=text;if(className)node.className=className;return node;}
function render(result,ms,completedOp){
  let title,description,tone='success',icon='✓';
  const issues=result.issues||result.changes||result.old_issues||result.next_issues||[];
  if(!result.ok){title='输入或契约需要修正';description=result.error?.message||'无法完成操作';tone='error';icon='!';}
  else if(completedOp==='validate'){
    title=result.valid?'数据符合当前契约':`发现 ${result.issues.length} 个契约问题`;description=result.valid?'所有支持的约束均已通过。此结果仅针对当前输入与所选契约。':'按下方字段路径修正数据，或审查契约是否与业务一致。';if(!result.valid){tone='error';icon='!';}
  } else if(completedOp==='infer'){
    title=`已从 ${result.sample_count} 份样本生成契约`;description='推导结果是样本观察，不是业务规范。当前对象默认拒绝额外字段；请人工审查必填与联合类型。';
  } else if(completedOp==='compare'){
    title=result.verdict==='compatible'?'在支持范围内，未发现不兼容变化':result.verdict==='review'?'当前变化需要人工复核':`发现 ${result.changes.filter(c=>c.severity==='breaking').length} 处潜在破坏`;
    description=result.verdict==='compatible'?'根据当前检查方向，接受范围没有收窄。建议用实际业务样本再做回归。':result.verdict==='review'?'联合类型等变化尚不能自动证明兼容，结果不会被当作通过。':'部分数据可能被目标契约拒绝。分析是保守的，部分组合约束可能产生误报。';
    if(result.verdict!=='compatible'){tone='warning';icon='!';}
  } else {title=`已隐藏 ${result.redacted_count} 个字段`;description='只替换命中的字段值，保留其余数据。自由文本和未列出的字段仍可能含隐私，请人工检查。';}
  const summary=$('result-summary');summary.className='summary'+(tone==='success'?'':' '+tone);summary.replaceChildren();
  const text=element('div');text.append(element('h3',title),element('p',description));summary.append(element('span',icon,'summary-icon'),text);
  $('timing').textContent=`${ms<1?'< 1':ms.toFixed(1)} ms · MoonBit`;
  $('findings').replaceChildren();
  for(const issue of issues){const row=element('div',undefined,'finding');const text=element('div');text.append(element('code',issue.path||'(根节点)'),element('p',issue.message));if(issue.schema_path!==undefined)text.append(element('small','schema '+(issue.schema_path||'(root)')));row.append(element('span',issue.severity==='review'?'REVIEW':issue.code,issue.severity==='review'?'tag review':'tag'),text);$('findings').append(row);}
  if(completedOp==='redact'&&result.ok){for(const path of result.paths){const row=element('div',undefined,'finding');row.append(element('span','REDACTED','tag path'),element('code',path));$('findings').append(row);}}
  if(completedOp==='compare'&&result.ok){
    const evidence=element('section',undefined,'evidence');
    evidence.append(element('h3',result.witnesses.length?`已验证反例 · ${result.witnesses.length} 份`:'本次未生成反例'));
    evidence.append(element('p',result.witnesses.length?'以下合成值已通过来源契约、未通过目标契约。契约中的 const/enum 值可能被保留，请复查后分享。':'反例搜索有深度和规模上限。没有找到反例不代表兼容，请结合静态分析结论。'));
    for(const witness of result.witnesses){const box=element('details');box.append(element('summary',`反例 → ${witness.rejected_by.map(i=>i.path||'(根节点)').join(', ')}`),element('pre',pretty(witness.value)));evidence.append(box);}
    $('findings').append(evidence);
  }
  if(result.limit_reached)$('findings').append(element('p','已达到 200 条报告上限，请修复后继续检查。','muted'));
  $('report').textContent=pretty(result.ok&&completedOp==='infer'?result.schema:result.ok&&completedOp==='redact'?result.value:result);
  $('report').hidden=!(result.ok&&(completedOp==='infer'||completedOp==='redact'));
  $('view-report').disabled=false;$('view-report').textContent=$('report').hidden?'查看 JSON':'收起 JSON';$('download').disabled=false;$('use-schema').hidden=!(completedOp==='infer'&&result.ok);
}
for(const tab of document.querySelectorAll('[data-op]')){
  tab.addEventListener('click',()=>selectOperation(tab.dataset.op));
  tab.addEventListener('keydown',event=>{if(!['ArrowLeft','ArrowRight','Home','End'].includes(event.key))return;event.preventDefault();const names=Object.keys(operations);let index=names.indexOf(op);index=event.key==='Home'?0:event.key==='End'?names.length-1:(index+(event.key==='ArrowRight'?1:-1)+names.length)%names.length;selectOperation(names[index]);$('tab-'+op).focus();});
}
$('scenario').addEventListener('change',()=>{if(pending){toast('请等待当前操作完成');return;}loadScenario();});
$('mode').addEventListener('change',()=>{updateNote();if(!pending)clearReport();});
$('reset').addEventListener('click',()=>{if(!pending)loadScenario();});$('run').addEventListener('click',run);
document.addEventListener('keydown',event=>{if((event.ctrlKey||event.metaKey)&&event.key==='Enter'){event.preventDefault();run();}});
for(const side of ['left','right'])$(side).addEventListener('input',()=>{updateMeta();if(!pending)clearReport();});
$('keys').addEventListener('input',()=>{if(!pending)clearReport();});
for(const button of document.querySelectorAll('[data-format]'))button.addEventListener('click',()=>{if(pending)return;const area=$(button.dataset.format);try{area.value=pretty(JSON.parse(area.value));updateMeta();clearReport();toast('已格式化。重复键会被 JSON 格式化器合并。');}catch{toast('JSON 格式有误，请先检查逗号与引号。');}});
for(const button of document.querySelectorAll('[data-import]'))button.addEventListener('click',()=>{if(pending)return;importTarget=button.dataset.import;$('file-input').value='';$('file-input').click();});
$('file-input').addEventListener('change',async()=>{const file=$('file-input').files[0];if(!file)return;if(file.size>1048576){toast('文件超过 1 MiB 上限。');return;}const side=importTarget;$(side).value=(await file.text()).replace(/^\uFEFF/,'');updateMeta();clearReport();});
$('view-report').addEventListener('click',()=>{$('report').hidden=!$('report').hidden;$('view-report').textContent=$('report').hidden?'查看 JSON':'收起 JSON';});
$('download').addEventListener('click',()=>{if(!lastResult)return;const data=lastResult.ok&&lastOp==='infer'?lastResult.schema:lastResult.ok&&lastOp==='redact'?lastResult.value:lastResult;const url=URL.createObjectURL(new Blob([pretty(data)+'\n'],{type:'application/json'}));const a=document.createElement('a');a.href=url;a.download=`moongate-${lastOp}.json`;a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);});
$('use-schema').addEventListener('click',()=>{if(!lastResult?.schema)return;const schema=lastResult.schema;selectOperation('validate');$('left').value=pretty(schema);clearReport();updateMeta();toast('已将生成的契约放入校验工作台。');});
selectOperation('validate');createWorker();
