# Plugin FWT para Codex e Claude Code

O plugin inclui o cliente FWT para Windows x64, Linux x64, macOS Intel e macOS Apple Silicon. Ele ajuda você a criar uma chave no painel, salvá-la na máquina e abrir um túnel para a sua aplicação local.

## Usar no Codex

No terminal, adicione o catálogo do GitHub e instale o plugin.

```text
codex plugin marketplace add WillRnz/fwt-tunnel-skill
codex plugin add fwt@fwt-tunnel-skill
```

Quem está no projeto FWT também pode usar o catálogo local a partir da pasta `fwt-codex`.

```text
codex plugin marketplace add .
codex plugin add fwt@fwt-local
```

Abra uma nova conversa local no Codex e selecione **FWT**.

## Usar no Claude Code

No terminal, adicione o catálogo do GitHub e instale o plugin.

```text
claude plugin marketplace add WillRnz/fwt-tunnel-skill
claude plugin install fwt@fwt-tunnel-skill
```

Para testar em uma única sessão, abra o ZIP no terminal do projeto que você quer testar.

```text
claude --plugin-dir "caminho/para/fwt-plugin-v0.3.0.zip"
```

Na sessão local, execute `/fwt:fwt-tuneis` ou peça ajuda para configurar o FWT. Os perfis de domínio são compartilhados com o Codex quando os dois rodam com o mesmo usuário do sistema.

## Começar

Peça **Me ajude a configurar minha chave FWT**. Se você ainda não tiver uma chave, o agente orientará a criação no painel. Cole a chave na janela que o agente abrir. Se a janela não estiver disponível, insira a chave no campo oculto do terminal indicado. A chave é salva diretamente pelo aplicativo FWT.

Para criar um túnel, peça **Abra um túnel para minha aplicação na porta 3000**. O agente mostra o link que o FWT exibir depois de conectar. Mantenha o túnel aberto enquanto estiver usando o link.

## Alternar entre projetos

Ao salvar uma chave, o FWT confirma o domínio dela. O plugin guarda uma chave por domínio neste computador. Para alternar, diga **Liste meus domínios FWT** ou **Use o domínio app.exemplo.com**. Você também pode pedir **Abra um túnel para app.exemplo.com na porta 3000**.

O domínio escolhido vale para os próximos túneis. Se você já tiver uma chave configurada, o plugin tenta preservar o perfil anterior na primeira troca.

## Atualizações

O executável do FWT vem com cada versão do plugin. As chaves e os perfis ficam na configuração local do FWT.

Para gerar um novo ZIP a partir das versões já compiladas do cliente, atualize a versão nos dois manifestos e execute `python fwt-codex/empacotar.py` na raiz do projeto FWT.
