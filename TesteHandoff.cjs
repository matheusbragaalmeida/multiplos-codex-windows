const assert=require('node:assert/strict');
const {baixo,coordenar}=require('./Handoff.cjs');
const rate=usedPercent=>({primary:{usedPercent}});
async function teste(mode,expected){
  const state={perfis:['A','B'],margem:5,progress:'',historico:'',task:'teste'};
  const log=[];
  function connect(name){
    log.push(name);
    return {
      init(){},close(){log.push('fim'+name)},
      async call(method,p){
        if(method==='account/read') return {account:{type:'chatgpt'}};
        if(method==='account/rateLimits/read') return {rateLimits:rate(mode==='inicio'&&name==='A'?95:20)};
        if(method==='thread/start') return {thread:{id:name}};
        if(method==='turn/steer'){log.push('pausa');return {}}
        if(method==='turn/start'){
          if(name==='B' && mode==='durante') assert.match(p.input[0].text,/progresso/);
          const emit=(k,v)=>this.onEvent(k,{threadId:name,...v});
          emit('turn/started',{turn:{id:'t'}});
          if(mode==='durante') emit('account/rateLimits/updated',{rateLimits:rate(97)});
          emit('item/completed',{item:{type:'agentMessage',text:'progresso\nPAUSA_CODEX'}});
          emit('turn/completed',{turn:mode==='erro'&&name==='A'?{status:'failed',error:{codexErrorInfo:'usageLimitExceeded'}}:{status:'completed'}});
          return {turn:{id:'t'}};
        }
      }
    }
  }
  await coordenar(state,()=>{},connect);
  assert.deepEqual(log,expected);
}
(async()=>{
  assert(baixo({secondary:rate(96).primary},5));
  assert(!baixo({primary:{usedPercent:100,resetsAt:1}},5));
  await teste('inicio',['A','fimA','B','fimB']);
  await teste('durante',['A','pausa','fimA','B','fimB']);
  await teste('normal',['A','fimA']);
  await teste('erro',['A','fimA','B','fimB']);
  console.log('OK');
})();
