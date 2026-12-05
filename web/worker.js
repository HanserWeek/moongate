import { execute } from './engine.js';
self.postMessage({ready:true});
self.onmessage = ({data}) => {
  const start = performance.now();
  try { self.postMessage({id:data.id,result:JSON.parse(execute(data.request)),ms:performance.now()-start}); }
  catch { self.postMessage({id:data.id,result:{ok:false,error:{code:'engine_error',message:'引擎无法处理当前输入，请缩小数据后重试。'}},ms:performance.now()-start}); }
};
