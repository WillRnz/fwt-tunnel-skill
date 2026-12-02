#!/usr/bin/env bash

umask 077

acao=${1:-salvar}
dominio_informado=${2:-}
sistema=$(uname -s)
if [[ "$sistema" == Darwin ]]; then
  pasta_fwt="$HOME/Library/Application Support/fwt"
else
  pasta_fwt="${XDG_CONFIG_HOME:-$HOME/.config}/fwt"
fi
pasta_perfis="$pasta_fwt/perfis-codex"
padrao_chave='^fwt_[0-9a-f]{48}$'
campo_chave='"token"[[:space:]]*:[[:space:]]*"(fwt_[0-9a-f]{48})"'
campo_dominio='"host"[[:space:]]*:[[:space:]]*"([a-zA-Z0-9.-]+)"'

cliente_embutido() {
  local arquitetura pacote pasta binario
  arquitetura=$(uname -m)
  case "$sistema" in
    Darwin)
      if [[ "$arquitetura" == arm64 || "$(sysctl -n hw.optional.arm64 2>/dev/null)" == 1 ]]; then
        pacote=macos-silicon
      elif [[ "$arquitetura" == x86_64 ]]; then
        pacote=macos-intel
      fi
      ;;
    Linux)
      if [[ "$arquitetura" == x86_64 ]]; then
        pacote=linux-x64
      fi
      ;;
  esac

  if [[ -z "$pacote" ]]; then
    printf '%s\n' 'Este pacote do FWT inclui clientes para Linux x64 e macOS Intel ou Apple Silicon.' >&2
    return 1
  fi

  pasta=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P) || return 1
  binario="$pasta/bin/$pacote/fwt"
  if [[ ! -f "$binario" ]]; then
    printf '%s\n' 'O cliente FWT não foi encontrado no pacote. Reinstale o plugin.' >&2
    return 1
  fi
  if [[ ! -x "$binario" ]] && ! chmod u+x "$binario"; then
    printf '%s\n' 'Não foi possível executar o cliente incluído no plugin.' >&2
    return 1
  fi
  printf '%s' "$binario"
}

normalizar_dominio() {
  local valor rotulo='[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?'
  valor=$(printf '%s' "$1" | LC_ALL=C tr 'A-Z' 'a-z')
  valor="${valor#"${valor%%[![:space:]]*}"}"
  valor="${valor%"${valor##*[![:space:]]}"}"
  valor=${valor#https://}
  valor=${valor#http://}
  valor=${valor%%[/?#]*}
  if [[ "$valor" =~ :[0-9]+$ ]]; then
    valor=${valor%:*}
  fi
  valor=${valor%.}
  if [[ ${#valor} -le 255 && "$valor" =~ ^$rotulo(\.$rotulo)+$ ]]; then
    printf '%s' "$valor"
  fi
}

caminho_perfil() {
  local hash
  if [[ "$sistema" == Darwin ]]; then
    hash=$(printf '%s' "$1" | shasum -a 256) || return 1
  else
    hash=$(printf '%s' "$1" | sha256sum) || return 1
  fi
  printf '%s/%s.json' "$pasta_perfis" "${hash%% *}"
}

ler_chave() {
  local dados
  [[ -f "$1" ]] || return 0
  dados=$(<"$1") || return 1
  if [[ "$dados" =~ $campo_chave ]]; then
    printf '%s' "${BASH_REMATCH[1]}"
  fi
}

salvar_perfil() {
  local caminho rascunho
  mkdir -p "$pasta_perfis" || return 1
  caminho=$(caminho_perfil "$1") || return 1
  rascunho=$(mktemp "$pasta_perfis/perfil.XXXXXXXX") || return 1
  if printf '{"host":"%s","token":"%s"}\n' "$1" "$2" >"$rascunho" && mv -f "$rascunho" "$caminho"; then
    return 0
  fi
  rm -f "$rascunho"
  return 1
}

consultar_dominio() {
  local regiao resposta status dados confirmado
  [[ "$1" =~ $padrao_chave ]] || return 4
  for regiao in br01 br02 us01; do
    resposta=$(printf 'X-Auth-Token: %s\n' "$1" | curl --disable --silent --proto '=https' --connect-timeout 4 --max-time 8 \
      --header @- --write-out $'\n%{http_code}' "https://server-$regiao.fwt.app.br/tunnel?defaults=true") || continue
    status=${resposta##*$'\n'}
    if [[ "$status" == 401 ]]; then
      return 4
    fi
    dados=${resposta%$'\n'*}
    if [[ "$status" == 200 && "$dados" =~ $campo_dominio ]]; then
      confirmado=$(normalizar_dominio "${BASH_REMATCH[1]}")
      if [[ -n "$confirmado" ]]; then
        printf '%s' "$confirmado"
        return 0
      fi
    fi
  done
  return 5
}

preservar_chave_anterior() {
  local anterior codigo caminho
  if [[ -z "$chave_ativa" || "$chave_ativa" == "$2" || "$ativa_salva" == sim ]]; then
    return 0
  fi
  anterior=$(consultar_dominio "$chave_ativa")
  codigo=$?
  case "$codigo" in
    4) return 0 ;;
    5) printf '%s\n' 'Não foi possível conferir a chave anterior no FWT. Nenhuma chave foi trocada.' >&2; return 1 ;;
  esac
  if [[ "$anterior" != "$1" ]]; then
    caminho=$(caminho_perfil "$anterior") || return 1
    [[ -f "$caminho" ]] || salvar_perfil "$anterior" "$chave_ativa" || return 1
  fi
}

case "$acao" in
  listar) ;;
  salvar|usar|iniciar|ajuda) fwt=$(cliente_embutido) || exit 1 ;;
  *) printf '%s\n' 'Escolha salvar, listar, usar ou iniciar.' >&2; exit 1 ;;
esac

if [[ "$acao" == ajuda ]]; then
  exec "$fwt" help
fi
if [[ "$acao" == iniciar ]]; then
  rota=${2:-/}
  porta=${3:-}
  if [[ ! "$porta" =~ ^[0-9]{1,5}$ ]] || ((10#$porta < 1 || 10#$porta > 65535)); then
    printf '%s\n' 'Informe uma porta entre 1 e 65535.' >&2
    exit 1
  fi
  # O cliente pula a verificação de atualização quando a entrada não é um terminal.
  exec "$fwt" start "$rota" "$porta" </dev/null
fi

chave_ativa=$(ler_chave "$pasta_fwt/config.json") || exit 1
ativa_salva=nao
total=0
for arquivo in "$pasta_perfis"/*.json; do
  [[ -f "$arquivo" ]] || continue
  dados=$(<"$arquivo") || exit 1
  [[ "$dados" =~ $campo_dominio ]] || continue
  salvo=${BASH_REMATCH[1]}
  [[ "$salvo" == "$(normalizar_dominio "$salvo")" ]] || continue
  ((total += 1))
  if [[ "$dados" =~ $campo_chave && -n "$chave_ativa" && "$chave_ativa" == "${BASH_REMATCH[1]}" ]]; then
    ativa_salva=sim
    [[ "$acao" != listar ]] || printf '%s (ativo)\n' "$salvo"
  elif [[ "$acao" == listar ]]; then
    printf '%s\n' "$salvo"
  fi
done

if [[ "$acao" == listar ]]; then
  [[ "$total" != 0 ]] || printf '%s\n' 'Nenhum domínio salvo no plugin.'
  if [[ -n "$chave_ativa" && "$ativa_salva" == nao ]]; then
    printf '%s\n' 'O FWT já tem uma chave ativa sem perfil salvo.'
  fi
  exit 0
fi

esperado=$(normalizar_dominio "$dominio_informado")
if [[ -z "$esperado" && ( -n "$dominio_informado" || "$acao" == usar ) ]]; then
  printf '%s\n' 'Informe um domínio válido, como app.exemplo.com.' >&2
  exit 1
fi

if [[ "$acao" == usar ]]; then
  perfil=$(caminho_perfil "$esperado") || exit 1
  chave=$(ler_chave "$perfil") || exit 1
  if [[ -z "$chave" ]]; then
    printf 'Nenhuma chave salva para %s. Configure uma chave para esse domínio.\n' "$esperado" >&2
    exit 1
  fi
  preservar_chave_anterior "$esperado" "$chave" || exit 1
  if ! "$fwt" auth "$chave" >/dev/null 2>&1; then
    printf '%s\n' 'O FWT não conseguiu ativar essa chave. Tente novamente.' >&2
    exit 1
  fi
  printf 'Domínio ativo: %s\n' "$esperado"
  exit 0
fi

mensagem='Cole a chave do painel do FWT. O domínio desta chave ficará ativo neste computador.'
if [[ -t 0 && -t 2 ]]; then
  printf '%s\n' "$mensagem" >&2
  IFS= read -r -s -p 'Chave de acesso: ' chave || chave=''
  printf '\n' >&2
elif [[ "$sistema" == Darwin ]]; then
  chave=$(osascript -e 'text returned of (display dialog "Cole a chave do painel do FWT. O domínio desta chave ficará ativo neste computador." with title "Configurar chave de acesso FWT" default answer "" with hidden answer buttons {"Cancelar", "Salvar chave"} default button "Salvar chave" cancel button "Cancelar")' 2>/dev/null) || chave=''
elif [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] && command -v zenity >/dev/null 2>&1; then
  chave=$(zenity --entry --hide-text --title='Configurar chave de acesso FWT' --text="$mensagem" --ok-label='Salvar chave' --cancel-label='Cancelar' 2>/dev/null) || chave=''
else
  printf '%s\n' 'Abra um terminal para inserir a chave do FWT.' >&2
  exit 3
fi

chave="${chave#"${chave%%[![:space:]]*}"}"
chave="${chave%"${chave##*[![:space:]]}"}"
if [[ -z "$chave" ]]; then
  printf '%s\n' 'Configuração cancelada.'
  exit 2
fi

dominio=$(consultar_dominio "$chave")
case "$?" in
  4) printf '%s\n' 'Chave inválida ou indisponível. Confira a chave no painel do FWT.' >&2; exit 1 ;;
  5) printf '%s\n' 'Não foi possível consultar o FWT. Confira a conexão e tente novamente.' >&2; exit 1 ;;
esac

if [[ -n "$esperado" && "$esperado" != "$dominio" ]]; then
  printf 'Esta chave pertence a %s. O domínio informado foi %s. Nenhuma chave foi trocada.\n' "$dominio" "$esperado" >&2
  exit 1
fi

preservar_chave_anterior "$dominio" "$chave" || exit 1
if ! salvar_perfil "$dominio" "$chave"; then
  printf '%s\n' 'Não foi possível salvar a chave. Tente novamente.' >&2
  exit 1
fi
if ! "$fwt" auth "$chave" >/dev/null 2>&1; then
  printf 'Chave salva para %s. O FWT não conseguiu ativá-la. Tente selecionar esse domínio novamente.\n' "$dominio" >&2
  exit 1
fi
printf 'Chave salva. Domínio ativo: %s\n' "$dominio"
