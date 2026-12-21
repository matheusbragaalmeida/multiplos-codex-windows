'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const { exportar } = require('./Exportar.cjs');
const { consultar } = require('./Historico.cjs');
const tmp = fs.mkdtempSync(path.join(os.tmpdir(),'teste-perfis-'));
try {
  const pasta = path.join(tmp,'sessions');
  fs.mkdirSync(pasta);
  const arq = path.join(pasta,'teste.jsonl');
  function evento(type,id,text) {
    return JSON.stringify({type:'event_msg',payload:{type:'item_completed',item:{type,id,content:[{text}]}}});
  }
  fs.writeFileSync(arq,[evento('UserMessage','1','Pergunta'),evento('AgentMessage','2','Resposta'),
    evento('AgentMessage','2','Resposta'),evento('CommandExecution','3','interno'),'{"incompleto":'].join('\n'));
  const db = new DatabaseSync(path.join(tmp,'state_5.sqlite'));
  db.exec('CREATE TABLE threads(rollout_path,title,archived,source,updated_at)');
  const inserir = db.prepare('INSERT INTO threads VALUES(?,?,?,?,?)');
  inserir.run(path.toNamespacedPath(arq),'Teste',0,'vscode',1);
  inserir.run(arq,'Auxiliar',0,'subagent',2);
  const saida = path.join(tmp,'saida');
  exportar(tmp,saida);
  const texto = fs.readFileSync(path.join(saida,'conversa-001.md'),'utf8');
  assert.match(texto,/Pergunta/);
  assert.equal(texto.split('Resposta').length,2);
  assert.doesNotMatch(texto,/interno/);
  assert.equal(fs.readdirSync(saida).length,2);
  assert.throws(()=>exportar(tmp,saida),/EEXIST/);
  const fora = path.join(tmp,'fora.jsonl');
  fs.writeFileSync(fora,'');
  inserir.run(fora,'Fora',0,'vscode',3);
  db.exec('ALTER TABLE threads ADD COLUMN id TEXT');
  db.exec("UPDATE threads SET id=title");
  assert.equal(consultar(tmp).length,2);
  assert.match(consultar(tmp,'Teste'),/Resposta/);
  assert.throws(()=>consultar(tmp,'Auxiliar'),/não encontrada/);
  assert.throws(()=>consultar(tmp,'Fora'),/fora das sessões/);
  db.close();
  assert.throws(()=>exportar(tmp,path.join(tmp,'outra')), /fora das sessões/);
  console.log('Testes concluídos.');
} finally {
  fs.rmSync(tmp,{recursive:true,force:true});
}
