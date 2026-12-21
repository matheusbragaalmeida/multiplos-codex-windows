'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { DatabaseSync } = require('node:sqlite');
const { lerSessao } = require('./Exportar.cjs');

function consultar(pasta, id) {
  const raiz = fs.realpathSync(pasta);
  const banco = path.join(raiz, 'state_5.sqlite');
  if (!fs.existsSync(banco)) {
    if (fs.readdirSync(raiz).some(n => /^state_\d+\.sqlite$/.test(n))) throw Error('Versão de banco incompatível');
    return [];
  }
  const db = new DatabaseSync(banco, {readOnly:true});
  try {
    if (!id) return db.prepare("SELECT id, title, archived FROM threads WHERE source='vscode' ORDER BY updated_at DESC").all();
    const row = db.prepare("SELECT rollout_path FROM threads WHERE id=? AND source='vscode'").get(id);
    if (!row) throw Error('Conversa não encontrada');
    return lerSessao(raiz,row.rollout_path).join('\n\n');
  } finally { db.close(); }
}
if (require.main === module) {
  const [, , perfil, id] = process.argv;
  if (!/^[a-zA-Z0-9_-]{1,32}$/.test(perfil)) throw Error('Perfil inválido');
  const home = process.env.USERPROFILE;
  const pasta = perfil === '-' ? path.join(home,'.codex') :
    path.join(home,'AppData','Local','CodexProfiles',perfil,'codex-home');
  process.stdout.write(JSON.stringify({valor:consultar(pasta,id)}));
}
module.exports = {consultar};
