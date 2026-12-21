'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');

function mensagens(raw) {
  const linhas = raw.split('\n');
  const saida = [];
  const vistos = new Set();
  for (const [i, linha] of linhas.entries()) {
    if (!linha.trim()) continue;
    let evento;
    try { evento = JSON.parse(linha); }
    catch (erro) {
      if (i === linhas.length - 1) break; // escrita ainda em curso
      throw erro;
    }
    const item = evento.payload?.item;
    if (evento.type !== 'event_msg' || evento.payload.type !== 'item_completed'
        || !['UserMessage','AgentMessage'].includes(item?.type)) continue;
    if (item.id && vistos.has(item.id)) continue;
    if (item.id) vistos.add(item.id);
    const texto = item.content.map(c => c.text || '').join('\n').trim();
    if (texto) saida.push('## ' + (item.type === 'UserMessage' ? 'Você' : 'Codex') + '\n\n' + texto);
  }
  return saida;
}

function lerSessao(raiz, caminho) {
  const arquivo = fs.realpathSync(caminho);
  const rel = path.relative(path.toNamespacedPath(raiz),path.toNamespacedPath(arquivo)).split(path.sep);
  if (!['sessions','archived_sessions'].includes(rel[0]) || path.extname(arquivo) !== '.jsonl') throw Error('Arquivo fora das sessões');
  return mensagens(fs.readFileSync(arquivo,'utf8'));
}

function exportar(origem, destino) {
  const raiz = fs.realpathSync(origem);
  const db = new DatabaseSync(path.join(raiz,'state_5.sqlite'), {readOnly:true});
  try {
    const dados = db.prepare("SELECT rollout_path, title, archived FROM threads WHERE source='vscode' ORDER BY updated_at DESC").all();
    fs.mkdirSync(destino); // nunca sobrescrever uma exportação
    const indice = ['# Conversas do Codex', '', 'Cópia local em ' + new Date().toLocaleString('pt-BR') + '. Apenas texto. Revise antes de compartilhar.', ''];
    let total = 0;
    for (const [i, linha] of dados.entries()) {
      const lista = lerSessao(raiz, linha.rollout_path);
      const nome = 'conversa-' + String(i+1).padStart(3,'0') + '.md';
      const titulo = (linha.title || nome).replace(/[\r\n\[\]<>]/g,' ').slice(0,150);
      const status = linha.archived ? 'Arquivada' : 'Ativa';
      indice.push('- [' + titulo + '](' + nome + ') · ' + status + ' · ' + lista.length + ' mensagens');
      fs.writeFileSync(path.join(destino,nome), ['# '+titulo,status,...(lista.length ? lista : ['Sem mensagens de texto recuperáveis neste registro.'])].join('\n\n'), {flag:'wx'});
      if (lista.length) total++;
      console.log(nome, status, lista.length);
    }
    fs.writeFileSync(path.join(destino,'INDICE.md'), indice.join('\n'), {flag:'wx'});
    console.log(total, 'conversas com texto de', dados.length);
  } finally { db.close(); }
}
if (require.main === module) {
  const perfil = process.argv[2] || 'Conta2';
  if (!/^[A-Za-z0-9_-]{1,32}$/.test(perfil)) throw Error('Perfil inválido');
  const pasta = path.join(process.env.USERPROFILE,'AppData','Local','CodexProfiles',perfil);
  if (!fs.existsSync(path.join(pasta,'codex-home'))) throw Error('Perfil não encontrado');
  exportar(path.join(process.env.USERPROFILE,'.codex'),path.join(pasta,'Historico-'+Date.now()));
}
module.exports = {mensagens,exportar,lerSessao};
