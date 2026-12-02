---
name: fwt-tuneis
description: Ajude a criar chaves de acesso (tokens) no FWT, salvar ou trocar o domínio ativo neste computador e abrir túneis para aplicações locais.
---

# FWT

Use o terminal da máquina em que a aplicação roda. O plugin inclui o cliente FWT para Windows x64, Linux x64, macOS Intel e macOS Apple Silicon. Use os scripts desta habilidade para iniciar a cópia que vem no pacote. Se a tarefa estiver em um ambiente remoto sem acesso à máquina da aplicação, oriente a pessoa a continuar em uma sessão local.

## Criar uma chave

Leve a pessoa a [Domínios, no painel do FWT](https://fwt.app.br/dashboard/domains).

- Se já tiver um endereço, peça que o abra e selecione **Chaves deste endereço** → **Criar nova chave**. A pessoa pode dar um nome que identifique o computador.
- Se ainda não tiver um endereço, oriente a escolher **Subdomínio Aleatório** e selecionar **Criar endereço**. A primeira chave é gerada junto com o endereço.
- Explique que o valor completo aparece uma única vez. Oriente a copiar a chave e manter o endereço à mão. Se ela já tiver a chave, siga direto para a configuração.

## Salvar uma chave para um domínio

Quando a pessoa quiser configurar uma chave, abra o campo de entrada local. O plugin confirma no FWT a qual domínio a chave pertence, salva o perfil e torna esse domínio ativo. Salvar uma nova chave para o mesmo domínio atualiza o perfil. Se a pessoa informar um domínio ou uma URL, passe esse valor ao script como argumento para conferir se corresponde à chave. O domínio é opcional. A confirmação pertence à pessoa no campo de entrada.

- **Windows.** Execute `powershell.exe -NoProfile -STA -File "<caminho absoluto desta habilidade>\scripts\configurar-chave.ps1" -Acao salvar` e acrescente `-Dominio "app.exemplo.com"` se a pessoa informou um endereço. Avise que ela deve colar a chave na janela e clicar em **Salvar chave**. Se a janela não abrir, use o mesmo script com `-Terminal` em um terminal visível à pessoa.
- **macOS e Linux.** Execute `bash "<caminho absoluto desta habilidade>/scripts/configurar-chave.sh" salvar` e acrescente `"app.exemplo.com"` se a pessoa informou um endereço. Execute localmente sem alocar um terminal de entrada ao agente. O script abre uma janela no macOS e no Linux com Zenity disponível. Se a máquina não tiver uma janela disponível, abra o mesmo script em um terminal visível à pessoa. Se não puder abrir esse terminal, entregue o comando com o caminho real para ela executá-lo no terminal dela e continue quando ela confirmar.

Localize os scripts na pasta `scripts` ao lado deste `SKILL.md`. No Claude Code, `${CLAUDE_SKILL_DIR}` aponta para essa pasta da habilidade. Passe ao terminal apenas o caminho, a ação e os valores da operação, como argumentos literais. Nunca solicite a chave em mensagens, formulários de chat ou argumentos de ferramenta. Se ela já tiver sido enviada no chat, não a repita nem a use. Oriente a revogação no painel e guie a criação de outra chave. Use os scripts para consultar os perfis, sem ler nem mostrar os arquivos que guardam as chaves.

Se a pessoa cancelar, respeite o cancelamento. Mostre o domínio confirmado após salvar. Se a chave pertencer a outro domínio, diga qual foi identificado e pergunte se ela quer configurar a chave para esse endereço. Se ela quiser, execute novamente a ação de salvar para esse domínio. Em caso de falha temporária, informe que pode tentar novamente.

## Listar ou trocar o domínio ativo

Use o mesmo script com estas ações. Substitua `app.exemplo.com` pelo domínio solicitado.

| Ação | Windows | macOS e Linux |
| --- | --- | --- |
| Listar domínios salvos | `-Acao listar` | `listar` |
| Ativar um domínio salvo | `-Acao usar -Dominio "app.exemplo.com"` | `usar "app.exemplo.com"` |

A listagem marca o domínio ativo. Para usar um domínio já salvo, selecione-o sem pedir a chave novamente. Se ainda não estiver salvo, guie a configuração da chave. Se `listar` mostrar uma chave antiga sem perfil, oriente a pessoa a adicionar a próxima chave normalmente. O plugin tenta guardar a chave anterior para o domínio confirmado pelo FWT. A troca vale para os túneis abertos em seguida. Túneis já em execução continuam usando o domínio com que foram iniciados.

## Abrir um túnel

Quando a pessoa pedir um túnel para um domínio específico, ative esse perfil antes de iniciar. Se ela omitir o domínio, use o que estiver ativo. Use a porta e a rota solicitadas. Se a rota não for especificada, use `/`. Informe que o endereço será acessível pela internet.

- **Windows.** Execute `powershell.exe -NoProfile -File "<caminho absoluto desta habilidade>\scripts\configurar-chave.ps1" -Acao iniciar -Rota "/" -Porta 3000`.
- **macOS e Linux.** Execute `bash "<caminho absoluto desta habilidade>/scripts/configurar-chave.sh" iniciar / 3000`.

Ajuste a rota e a porta ao pedido. Mantenha o processo rodando e aguarde `URL ->` no console. Retorne a URL fornecida pelo FWT. Se a URL não aparecer, informe o estado real da conexão e ajude a resolver o erro. Se o agente não puder manter o processo em execução, oriente a pessoa a executar o comando no próprio terminal.

O túnel permanece disponível enquanto o FWT estiver rodando. Para encerrar, use `Ctrl+C` no terminal que abriu o túnel ou encerre apenas o processo iniciado para ele.
