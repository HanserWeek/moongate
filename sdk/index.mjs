import { execute } from '../web/engine.js';

/** The sole host boundary. Algorithms and input checks are implemented in MoonBit. */
export function run(request) { return JSON.parse(execute(JSON.stringify(request))); }
export { execute };
export const infer = samples => run({op:'infer',samples});
export const validate = (schema,value) => run({op:'validate',schema,value});
export const compare = (old,next,mode='input') => run({op:'compare',old,next,mode});
export const redact = (value,keys) => run({op:'redact',value,...(keys === undefined ? {} : {keys})});
