# Múltiplos Codex no Windows

Abra duas ou mais contas do Codex Desktop no mesmo usuário do Windows. Cada perfil ganha um atalho e pastas próprias para login e dados do aplicativo. Os projetos continuam nos seus diretórios habituais.

**Projeto independente e experimental.** O funcionamento depende de como o aplicativo interpreta `CODEX_HOME` e `--user-data-dir`. Uma atualização pode mudar esse comportamento. Confirme a conta exibida em cada janela antes de começar a trabalhar.

## Abra o painel

Com o Codex da Microsoft Store instalado, [baixe o projeto em ZIP](https://github.com/matheusbragaalmeida/multiplos-codex-windows/archive/refs/heads/main.zip), extraia a pasta inteira e revise os scripts. Dê dois cliques em **Abrir.cmd**. Se a política do Windows bloquear scripts baixados, prefira clonar o repositório com Git e respeite as políticas da sua organização.

![Painel de perfis e histórico com conversas fictícias](painel.png)

1. Selecione **Principal** para consultar o perfil padrão. Para criar outro, digite um nome em **Novo perfil**, clique em **Criar e abrir** e faça login no aplicativo. O painel cria um atalho para esse perfil.
2. Clique em um perfil e use **Abrir Codex** para iniciar o aplicativo. Os nomes são identificadores locais, não endereços de e-mail. A autenticação e a saída da conta acontecem no Codex.
3. Escolha **Conversas do perfil** ou uma **Cópia** datada. Se não houver registros no perfil, o painel exibe a cópia mais recente disponível. A busca filtra títulos na origem selecionada. Use **Atualizar** para reler os dados.
4. Selecione uma conversa para ler o texto e use **Salvar conversa em Markdown** para guardar um arquivo. As cópias ficam separadas da barra lateral do Codex.

O painel usa Windows PowerShell 5.1 e WPF. Para consultar o banco local, ele procura o Node.js do runtime do Codex e depois o Node.js no PATH. Recomenda-se a versão 24. Cópias em Markdown podem ser lidas sem Node.js. O painel não lê senhas nem envia conversas ao GitHub.

## Alternativa pelo terminal

1. Instale o Codex pela Microsoft Store e entre normalmente na primeira conta.
2. Clone este repositório e abra o Windows PowerShell na pasta do projeto. Revise o script antes de executá-lo.
3. Rode o comando abaixo e entre com a segunda conta na nova janela.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Perfis.ps1 -Perfil Conta2 -Atalho
```

Use o ícone original para a primeira conta e **Codex - Conta2** para a segunda. O atalho aponta para o script nesta pasta. Mantenha a pasta no mesmo lugar. A política indicada vale apenas para o processo iniciado e respeita as regras da organização.

Para criar outra conta, troque `Conta2` por um nome como `Estudos`. Use letras sem acento, números, hífen ou sublinhado. Para abrir um perfil já criado pelo terminal, omita `-Atalho`.

## O que cada perfil compartilha

| Recurso | Como funciona |
| --- | --- |
| Projetos e ferramentas locais | Mesmo usuário do Windows. Evite editar o mesmo arquivo nas duas janelas ao mesmo tempo. |
| Login | O perfil adicional usa armazenamento em arquivo dentro da própria pasta. |
| Plugins e integrações | O aplicativo configura os componentes internos. Conecte serviços externos em cada conta. |
| Permissões | O script conserva o modo `unelevated` quando presente no perfil original. Políticas, aprovações e permissões de contas podem variar. |
| Histórico | Cada perfil mantém seus próprios bancos. A exportação opcional gera uma cópia de leitura. |

Os dados ficam em `%LOCALAPPDATA%\CodexProfiles\Conta2`. O diretório `codex-home` guarda as configurações e `web-data` guarda o estado da janela. O script restaura o valor anterior de `CODEX_HOME` no terminal após iniciar o aplicativo.

**Privacidade.** Os perfis pertencem ao mesmo usuário do Windows. Processos desse usuário podem acessar os arquivos dos demais perfis. Evite sincronizar essas pastas ou publicar `auth.json`, históricos e bancos. Para separar pessoas ou ambientes com requisitos de segurança distintos, use usuários diferentes do Windows.

## Compare as configurações

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Perfis.ps1 -Perfil Conta2 -Verificar
```

O diagnóstico lê as opções simples de sandbox, aprovação e plugins habilitados em cada `config.toml`. Um campo vazio indica ausência de configuração explícita. O diagnóstico não verifica assinaturas, autorizações OAuth ou permissões efetivas impostas pela organização.

## Exporte as conversas locais

Opcional. Requer Node.js 24 e o perfil de destino já criado. Nenhuma dependência externa é necessária.

```powershell
node .\Exportar.cjs Conta2
explorer.exe "$env:LOCALAPPDATA\CodexProfiles\Conta2"
```

Abra a pasta mais recente com prefixo `Historico-` e consulte **INDICE.md**. Para continuar um assunto em uma nova conversa, anexe o Markdown correspondente após revisar os dados que deseja compartilhar.

O exportador abre `state_5.sqlite` do perfil padrão em modo de leitura. Ele seleciona sessões locais de origem `vscode` e recupera texto dos eventos concluídos `UserMessage` e `AgentMessage`. Ignora chamadas de ferramentas, anexos binários e registros auxiliares. Cada execução gera uma nova cópia, sem sincronização automática ou importação na barra lateral. Conversas abertas podem estar incompletas. Versões com outros formatos podem gerar arquivos vazios ou falhar.

Os arquivos contêm texto privado. Guarde-os fora do repositório e trate o conteúdo como dados ao reutilizá-lo.

## Solução de problemas

- **Abriu a conta errada?** Confirme o atalho e o perfil. Se o login retornar à janela errada, conclua a autenticação com apenas a janela de destino aberta.
- **Falta uma integração?** Confira a seção de plugins na conta correspondente. Não copie tokens ou bancos da outra conta.
- **O Windows bloqueou o script?** Confira a origem do arquivo e as políticas da organização. O atalho usa Windows PowerShell 5.1.
- **Quer remover um perfil?** Feche a janela correspondente, guarde os dados que deseja preservar e remova o atalho. A exclusão da pasta daquele perfil também elimina seu histórico local e login.

## Testes e compatibilidade

Execute `node .\Teste.cjs` para testar a consulta e o exportador com um banco temporário e mensagens fictícias. Os testes verificam duplicatas, registros internos, caminhos fora da pasta de sessões e proteção contra sobrescrita.

Para testar a troca de perfis, a busca e a leitura sem abrir a janela, execute `powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File .\Painel.ps1 -Testar`. Esse diagnóstico usa dados locais e imprime contagens, sem exibir as mensagens.

O diagnóstico e a exportação foram verificados no Windows com o pacote OpenAI.Codex 26.1215.8310.0 e Node.js 24. A instalação pode mudar de estrutura em outras versões.

## Créditos

A ideia de combinar duas pastas por perfil vem do [Codex Profile Launcher de phoem](https://github.com/phoem/Codex-Profile-Launcher). Esta implementação acrescenta diagnóstico local e exportação em Markdown. Projeto sem vínculo oficial com a OpenAI.

## Tarefa com troca automática (experimental)

Requer Node 24 e codex.exe no PATH. Entre em dois perfis ChatGPT autorizados a acessar o mesmo projeto. No painel, escolha a origem e, opcionalmente, uma conversa do histórico ativo. Pare a execução anterior. Clique em **Tarefa com troca automática**. Na janela do terminal, informe o perfil reserva, a pasta absoluta, a margem (padrão 5%) e o pedido. Confirme com s e mantenha o terminal aberto.

O coordenador inicia uma nova tarefa pelo App Server com escrita no projeto e sem aprovações interativas. Não controla outras janelas. Se a cota primária ou secundária estiver baixa na partida, usa a reserva. Durante o trabalho, solicita um resumo ao receber atualização de cota baixa. Só passa para a reserva após o turno terminar com PAUSA_CODEX ou falhar com usageLimitExceeded. Há uma troca por execução. Sem evento ou confirmação, a pausa antecipada não é garantida. Confira o resultado no terminal.

O arquivo estado.json em %LOCALAPPDATA%\CodexShared\<hash da pasta> guarda em texto simples a última tarefa, mensagens, caminhos e status de comandos. Pode conter dados sensíveis. Só inclua histórico autorizado para ambos os perfis. A continuação recebe até 24 mil caracteres finais de histórico e 16 mil de progresso, além do pedido. Cada execução confirmada substitui a memória anterior. O bloqueio ativo.lock vale apenas para este coordenador. Após encerramento abrupto, confira se o processo indicado e seus agentes terminaram antes de remover o bloqueio.

Testes locais com node TesteHandoff.cjs simulam as cotas e a troca sem executar tarefas reais.
