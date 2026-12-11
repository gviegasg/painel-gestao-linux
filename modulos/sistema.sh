#!/bin/bash
# Módulo: Sistema, Hardware, Manutenção/Limpeza, Serviços, Rede, Backup, ZRAM e Ficha Técnica

obter_temp_cpu() {
    local ZONA TIPO TEMP_RAW
    for ZONA in /sys/class/thermal/thermal_zone*; do
        [ -r "$ZONA/type" ] && [ -r "$ZONA/temp" ] || continue
        TIPO=$(cat "$ZONA/type" 2>/dev/null)
        if [ "$TIPO" = "x86_pkg_temp" ] || [ "$TIPO" = "k10temp" ] || [ "$TIPO" = "coretemp" ]; then
            TEMP_RAW=$(cat "$ZONA/temp" 2>/dev/null)
            if [ -n "$TEMP_RAW" ]; then
                echo "$((TEMP_RAW / 1000))°C"
                return 0
            fi
        fi
    done

    if [ -r /sys/class/thermal/thermal_zone0/temp ]; then
        TEMP_RAW=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null)
        [ -n "$TEMP_RAW" ] && echo "$((TEMP_RAW / 1000))°C" && return 0
    fi

    echo "N/A"
}

exibir_mini_dashboard() {
    local CPU_TEMP RAM_RESUMO ZRAM_RESUMO BAT_DIR BAT_RESUMO
    CPU_TEMP=$(obter_temp_cpu)
    RAM_RESUMO=$(free -h 2>/dev/null | awk 'NR==2 {print $3 "/" $2}')
    [ -z "$RAM_RESUMO" ] && RAM_RESUMO="N/A"

    ZRAM_RESUMO=$(zramctl --noheadings -o DISKSIZE 2>/dev/null | head -n 1 | xargs)
    [ -z "$ZRAM_RESUMO" ] && ZRAM_RESUMO="Off"

    BAT_DIR=$(detectar_bateria)
    if [ -n "$BAT_DIR" ]; then
        local B_NOME B_CAP B_ST B_START B_END E_FULL E_DES B_SAUDE="N/A"
        B_NOME=$(basename "$BAT_DIR")
        B_CAP=$(cat "$BAT_DIR/capacity" 2>/dev/null || echo "?")
        B_ST=$(cat "$BAT_DIR/status" 2>/dev/null || echo "?")
        B_START=$(cat "$BAT_DIR/charge_control_start_threshold" 2>/dev/null || echo "?")
        B_END=$(cat "$BAT_DIR/charge_control_end_threshold" 2>/dev/null || echo "?")
        E_FULL=$(cat "$BAT_DIR/energy_full" 2>/dev/null)
        E_DES=$(cat "$BAT_DIR/energy_full_design" 2>/dev/null)
        if [ -n "$E_FULL" ] && [ -n "$E_DES" ] && [ "$E_DES" -gt 0 ] 2>/dev/null; then
            B_SAUDE=$(LC_ALL=C awk "BEGIN {printf \"%.0f%%\", ($E_FULL / $E_DES) * 100}")
        fi
        BAT_RESUMO="${B_NOME}: ${B_CAP}% (${B_ST}) | ❤️ ${B_SAUDE} | 🔌 ${B_START}-${B_END}%"
    else
        BAT_RESUMO="Bateria não detectada"
    fi

    echo -e " ${AMARELO}🌡️ CPU:${SEM_COR} ${CPU_TEMP} | ${AMARELO}🧠 RAM:${SEM_COR} ${RAM_RESUMO} | ${AMARELO}💾 ZRAM:${SEM_COR} ${ZRAM_RESUMO}"
    echo -e " ${AMARELO}🔋${SEM_COR} ${BAT_RESUMO}"
}

# --- MANUTENÇÃO, LIMPEZA PROFUNDA & ANÁLISE DE DISCO ---

executar_update_sistema() {
    echo -e "${CYAN}🔄 Atualizando pacotes APT e removendo dependências órfãs...${SEM_COR}"
    registrar_log "ADMIN" "Iniciada manutenção APT (update/upgrade/autoremove)"
    if sudo apt update && sudo apt upgrade -y && sudo apt autoremove -y; then
        registrar_log "OK" "Manutenção APT concluída com sucesso"
        echo -e "${VERDE}✅ Sistema atualizado com sucesso!${SEM_COR}"
    else
        registrar_log "ERRO" "Falha durante manutenção APT"
        echo -e "${VERMELHO}❌ Ocorreu um erro durante a atualização APT.${SEM_COR}"
        return 1
    fi
}

executar_limpeza_profunda() {
    echo -e "${CYAN}🧹 Executando Limpeza Profunda do Sistema...${SEM_COR}"
    registrar_log "ADMIN" "Iniciada limpeza profunda (APT/Flatpak/Journalctl/Cache)"

    echo -e "${AMARELO}1/4 Limpando cache do APT...${SEM_COR}"
    sudo apt autoremove -y && sudo apt autoclean -y && sudo apt clean

    echo -e "${AMARELO}2/4 Removendo runtimes Flatpak não utilizados...${SEM_COR}"
    if command -v flatpak >/dev/null 2>&1; then
        flatpak uninstall --unused -y
    else
        echo "   Flatpak não instalado (pulado)."
    fi

    echo -e "${AMARELO}3/4 Reduzindo logs antigos do journald (mantendo últimos 7 dias)...${SEM_COR}"
    sudo journalctl --vacuum-time=7d

    echo -e "${AMARELO}4/4 Limpando caches de usuário (pip e thumbnails)...${SEM_COR}"
    if [ -d "$HOME/.cache/pip" ]; then
        rm -rf "$HOME/.cache/pip"
        echo "   Cache pip removido."
    fi
    if [ -d "$HOME/.cache/thumbnails" ]; then
        rm -rf "$HOME/.cache/thumbnails/"*
        echo "   Cache de miniaturas limpo."
    fi

    registrar_log "OK" "Limpeza profunda concluída"
    echo -e "${VERDE}✅ Limpeza profunda concluída!${SEM_COR}"
    df -h --output=source,size,used,avail,pcent,target / 2>/dev/null
}

analisar_espaco_disco() {
    clear
    echo -e "${CYAN}=== 💽 ANÁLISE DE ESPAÇO EM DISCO ===${SEM_COR}"
    echo -e "${AMARELO}Partições montadas:${SEM_COR}"
    df -h -x tmpfs -x devtmpfs -x squashfs 2>/dev/null || df -h
    echo ""
    if command -v ncdu >/dev/null 2>&1; then
        read -p "Deseja abrir o analisador interativo ncdu na pasta HOME? [s/N]: " ABRIR_NCDU
        if [ "$ABRIR_NCDU" = "s" ] || [ "$ABRIR_NCDU" = "S" ]; then
            ncdu "$HOME"
            return 0
        fi
    fi
    echo -e "${AMARELO}Maiores pastas em ${HOME} (Top 15):${SEM_COR}"
    du -h --max-depth=1 "$HOME" 2>/dev/null | sort -hr | head -n 15
}

_cabecalho_manutencao() {
    echo -e "${CYAN}=== 🧹 MANUTENÇÃO, LIMPEZA PROFUNDA & DISCO ===${SEM_COR}"
    local USO_RAIZ
    USO_RAIZ=$(df -h --output=size,avail,pcent / 2>/dev/null | awk 'NR==2 {print $1 " total | " $2 " livres (" $3 " usado)"}')
    echo -e "${AMARELO}💽 Disco (/):${SEM_COR} ${USO_RAIZ:-N/A}"
    echo -e "------------------------------------------------------------"
}

manutencao_sistema() {
    local MODO_CLI="$1"
    if [ "$MODO_CLI" = "--no-prompt" ]; then
        executar_update_sistema
        return $?
    elif [ "$MODO_CLI" = "--limpeza" ]; then
        executar_limpeza_profunda
        return $?
    fi

    local -a ITENS=(
        "update|🔄 Atualização do Sistema (apt update + upgrade + autoremove)"
        "limpeza|🧹 Limpeza Profunda (APT + Flatpak + Journalctl 7d + Cache pip)"
        "tudo|⚡ Executar Tudo (Atualização + Limpeza Profunda)"
        "disco|💽 Análise de Espaço em Disco (df / maiores pastas / ncdu)"
        "log|📜 Ver Log de Ações Administrativas (~/.scripts/logs/gestao.log)"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_manutencao" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        clear
        case "$MENU_ESCOLHA" in
            update)  executar_update_sistema ;;
            limpeza) executar_limpeza_profunda ;;
            tudo)    executar_update_sistema && echo "" && executar_limpeza_profunda ;;
            disco)   analisar_espaco_disco ;;
            log)     mostrar_log_acoes; continue ;;
            voltar|"") return ;;
        esac
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}

# --- SAÚDE DO HARDWARE & MONITOR ---

saude_hardware() {
    local MODO_CLI="$1"
    clear
    echo -e "${CYAN}=== 🛡️  RELATÓRIO DE HARDWARE ===${SEM_COR}"
    echo -e "🌡️  Temperatura CPU : ${VERDE}$(obter_temp_cpu)${SEM_COR}"
    if command -v upower >/dev/null 2>&1; then
        local BAT_UPOWER
        BAT_UPOWER=$(upower -e 2>/dev/null | grep 'BAT' | head -n 1)
        if [ -n "$BAT_UPOWER" ]; then
            echo -e "${AMARELO}🔋 Bateria (upower):${SEM_COR}"
            upower -i "$BAT_UPOWER" | grep -E "state|percentage|capacity|energy-rate"
        fi
    fi
    echo ""
    echo -e "${AMARELO}🧠 Memória RAM e Swap:${SEM_COR}"
    free -h
    if command -v zramctl >/dev/null 2>&1; then
        echo ""
        echo -e "${AMARELO}💾 ZRAM:${SEM_COR}"
        zramctl 2>/dev/null || true
    fi
    if [ "$MODO_CLI" != "--no-prompt" ]; then
        echo ""
        read -p "Pressione Enter para voltar."
    fi
}

monitor_processos() {
    if ! command -v htop >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Comando 'htop' não está instalado. Instale com: sudo apt install htop${SEM_COR}"
        read -p "Pressione Enter para voltar."
        return 1
    fi
    echo "📊 Abrindo htop (Pressione 'q' para sair)..."
    sleep 1
    htop
    read -p "Pressione Enter para voltar."
}

# --- DIAGNÓSTICO DE REDE E PORTAS ---

exibir_resumo_rede() {
    echo -e "${CYAN}=== 🌐 RESUMO DE REDE ===${SEM_COR}"
    echo -e "${AMARELO}IP(s) Local(is):${SEM_COR} $(hostname -I 2>/dev/null || echo 'N/A')"
    local GATEWAY DNS_INFO
    GATEWAY=$(ip route show default 2>/dev/null | awk '/default/ {print $3 " (via " $5 ")"}' | head -n 1)
    echo -e "${AMARELO}Gateway Padrão :${SEM_COR} ${GATEWAY:-N/A}"
    if command -v resolvectl >/dev/null 2>&1; then
        DNS_INFO=$(resolvectl dns 2>/dev/null | grep -E ':[[:space:]]+[0-9]' | head -n 3)
    fi
    if [ -z "$DNS_INFO" ]; then
        DNS_INFO=$(awk '/^nameserver/ {print $2}' /etc/resolv.conf 2>/dev/null | paste -sd ', ' -)
    fi
    echo -e "${AMARELO}Servidores DNS :${SEM_COR} ${DNS_INFO:-N/A}"
    echo ""
    echo -e "${AMARELO}Teste de conectividade (ping google.com):${SEM_COR}"
    ping -c 3 -W 2 google.com 2>/dev/null || echo -e "${VERMELHO}❌ Sem resposta do ping (sem internet ou ICMP bloqueado).${SEM_COR}"
}

exibir_portas_escuta() {
    echo -e "${CYAN}=== 🔌 PORTAS LOCAIS EM ESCUTA (TCP/UDP) ===${SEM_COR}"
    if command -v ss >/dev/null 2>&1; then
        ss -tulpn 2>/dev/null
    else
        echo -e "${VERMELHO}❌ Comando 'ss' não encontrado.${SEM_COR}"
    fi
}

teste_velocidade_rede() {
    echo -e "${CYAN}=== 🚀 TESTE RÁPIDO DE VELOCIDADE ===${SEM_COR}"
    if command -v speedtest-cli >/dev/null 2>&1; then
        speedtest-cli --simple
    elif command -v curl >/dev/null 2>&1; then
        echo -e "${AMARELO}Medindo download (10 MB via Cloudflare)...${SEM_COR}"
        local BYTES_S
        BYTES_S=$(curl -o /dev/null -s --max-time 15 -w '%{speed_download}' 'https://speed.cloudflare.com/__down?bytes=10000000' 2>/dev/null)
        if [ -n "$BYTES_S" ] && [ "$BYTES_S" != "0.000" ] && [ "$BYTES_S" != "0" ]; then
            local MBPS
            MBPS=$(LC_ALL=C awk "BEGIN {printf \"%.2f Mbps\", ($BYTES_S * 8) / 1000000}")
            echo -e "${VERDE}✅ Velocidade estimada de Download: ${MBPS}${SEM_COR}"
        else
            echo -e "${VERMELHO}❌ Não foi possível concluir o teste (verifique sua conexão).${SEM_COR}"
        fi
    else
        echo -e "${VERMELHO}❌ Instale 'curl' ou 'speedtest-cli' para testar velocidade.${SEM_COR}"
    fi
}

_cabecalho_rede() {
    echo -e "${CYAN}=== 🌐 DIAGNÓSTICO DE REDE & PORTAS ===${SEM_COR}"
    echo -e "${AMARELO}IP Local:${SEM_COR} $(hostname -I 2>/dev/null | awk '{print $1}' || echo 'N/A')"
    echo -e "------------------------------------------------------------"
}

status_rede() {
    local MODO_CLI="$1"
    if [ "$MODO_CLI" = "--resumo" ]; then
        exibir_resumo_rede
        return 0
    elif [ "$MODO_CLI" = "--portas" ]; then
        exibir_portas_escuta
        return 0
    fi

    local -a ITENS=(
        "resumo|🌐 Resumo de Rede (IP, Gateway, DNS e Ping)"
        "portas|🔌 Portas Locais em Escuta (ss -tulpn)"
        "velocidade|🚀 Teste Rápido de Velocidade de Download"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_rede" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        clear
        case "$MENU_ESCOLHA" in
            resumo)     exibir_resumo_rede ;;
            portas)     exibir_portas_escuta ;;
            velocidade) teste_velocidade_rede ;;
            voltar|"")  return ;;
        esac
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}

# --- SERVIÇOS E ERROS DO SISTEMA (SYSTEMD) ---

_cabecalho_servicos() {
    echo -e "${CYAN}=== 🛠️  SERVIÇOS E ERROS DO SISTEMA (SYSTEMD) ===${SEM_COR}"
    local QTD_FALHAS
    QTD_FALHAS=$(systemctl --failed --no-legend --no-pager 2>/dev/null | grep -c '.')
    echo -e "${AMARELO}Serviços com falha detectados:${SEM_COR} ${QTD_FALHAS:-0}"
    echo -e "------------------------------------------------------------"
}

modulo_servicos_logs() {
    local MODO_CLI="$1"
    if [ "$MODO_CLI" = "--falhas" ]; then
        systemctl --failed --no-pager 2>/dev/null
        return 0
    elif [ "$MODO_CLI" = "--erros" ]; then
        journalctl -p 3 -xb --no-pager 2>/dev/null | tail -n 50
        return 0
    fi

    local -a ITENS=(
        "falhas|❌ Listar Serviços com Falha (systemctl --failed)"
        "erros|🔥 Últimos Erros Críticos do Boot (journalctl -p 3 -xb)"
        "painel|🔋 Verificar Serviços do Painel (ZRAM e Bateria)"
        "reiniciar|🔄 Consultar ou Reiniciar um Serviço Específico"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_servicos" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        clear
        case "$MENU_ESCOLHA" in
            falhas)
                echo -e "${CYAN}=== ❌ SERVIÇOS COM FALHA ===${SEM_COR}"
                systemctl --failed --no-pager 2>/dev/null || echo "Não foi possível consultar o systemd."
                ;;
            erros)
                echo -e "${CYAN}=== 🔥 ÚLTIMOS ERROS DO BOOT (prioridade err+) ===${SEM_COR}"
                local SAIDA_ERR
                SAIDA_ERR=$(journalctl -p 3 -xb --no-pager 2>/dev/null | tail -n 50)
                if [ -n "$SAIDA_ERR" ]; then
                    echo "$SAIDA_ERR"
                else
                    echo -e "${VERDE}✅ Nenhum erro crítico encontrado no boot atual (ou permissão insuficiente).${SEM_COR}"
                fi
                ;;
            painel)
                echo -e "${CYAN}=== 🔋 SERVIÇOS DO PAINEL ===${SEM_COR}"
                echo -e "${AMARELO}1) ZRAM:${SEM_COR}"
                zramctl 2>/dev/null || echo "Inativo"
                [ -f /usr/local/bin/zram-start.sh ] && echo "   Script ativo: /usr/local/bin/zram-start.sh"
                echo ""
                echo -e "${AMARELO}2) Limite de Carga da Bateria (thinkpad-battery-limit.service):${SEM_COR}"
                if [ -f /etc/systemd/system/thinkpad-battery-limit.service ]; then
                    systemctl status thinkpad-battery-limit.service --no-pager 2>/dev/null || cat /etc/systemd/system/thinkpad-battery-limit.service
                else
                    echo "   Serviço ainda não configurado (use a opção Energia e Bateria)."
                fi
                ;;
            reiniciar)
                read -p "Nome do serviço systemd (ex.: NetworkManager, bluetooth): " NOME_SVC
                if [ -n "$NOME_SVC" ]; then
                    systemctl status "$NOME_SVC" --no-pager 2>/dev/null | head -n 20
                    echo ""
                    read -p "Deseja reiniciar '${NOME_SVC}' com sudo? [s/N]: " CONF_RST
                    if [ "$CONF_RST" = "s" ] || [ "$CONF_RST" = "S" ]; then
                        registrar_log "ADMIN" "Reiniciando serviço systemd: ${NOME_SVC}"
                        if sudo systemctl restart "$NOME_SVC"; then
                            registrar_log "OK" "Serviço reiniciado: ${NOME_SVC}"
                            echo -e "${VERDE}✅ Serviço '${NOME_SVC}' reiniciado com sucesso!${SEM_COR}"
                        else
                            registrar_log "ERRO" "Falha ao reiniciar serviço: ${NOME_SVC}"
                            echo -e "${VERMELHO}❌ Falha ao reiniciar '${NOME_SVC}'.${SEM_COR}"
                        fi
                    fi
                fi
                ;;
            voltar|"") return ;;
        esac
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}

# --- BACKUP & SYNC DOS SCRIPTS / DOTFILES ---

executar_backup_local() {
    local BKP_DIR="${SCRIPT_DIR}/backups_emergencia"
    local DATA_TAG ARQ_TAR
    DATA_TAG=$(date +%Y%m%d_%H%M%S)
    mkdir -p "$BKP_DIR"
    ARQ_TAR="${BKP_DIR}/backup_dotfiles_${DATA_TAG}.tar.gz"

    echo -e "${CYAN}📦 Gerando backup em ${ARQ_TAR}...${SEM_COR}"
    registrar_log "BACKUP" "Iniciado backup local em ${ARQ_TAR}"

    local -a FONTES=()
    [ -f "$HOME/.bashrc" ] && FONTES+=("$HOME/.bashrc")
    [ -f "$HOME/.profile" ] && FONTES+=("$HOME/.profile")
    [ -f /usr/local/bin/zram-start.sh ] && FONTES+=("/usr/local/bin/zram-start.sh")
    [ -f /etc/systemd/system/thinkpad-battery-limit.service ] && FONTES+=("/etc/systemd/system/thinkpad-battery-limit.service")

    if tar -czf "$ARQ_TAR" \
        --exclude='.git' \
        --exclude='backups_emergencia' \
        --exclude='logs' \
        -C "$HOME" ".scripts" \
        "${FONTES[@]}" 2>/dev/null; then
        local TAM_BKP
        TAM_BKP=$(du -h "$ARQ_TAR" | awk '{print $1}')
        registrar_log "OK" "Backup criado: ${ARQ_TAR} (${TAM_BKP})"
        echo -e "${VERDE}✅ Backup salvo com sucesso (${TAM_BKP}): ${ARQ_TAR}${SEM_COR}"
    else
        registrar_log "ERRO" "Falha ao criar backup em ${ARQ_TAR}"
        echo -e "${VERMELHO}❌ Erro ao gerar arquivo de backup.${SEM_COR}"
        return 1
    fi
}

executar_git_sync() {
    if ! command -v git >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Comando 'git' não instalado.${SEM_COR}"
        return 1
    fi
    if [ ! -d "${SCRIPT_DIR}/.git" ]; then
        echo -e "${VERMELHO}❌ ${SCRIPT_DIR} não é um repositório Git.${SEM_COR}"
        return 1
    fi

    echo -e "${CYAN}🔄 Status do repositório (${SCRIPT_DIR}):${SEM_COR}"
    git -C "$SCRIPT_DIR" status -s
    echo ""
    if [ -z "$(git -C "$SCRIPT_DIR" status --porcelain)" ]; then
        echo -e "${VERDE}✅ Nenhuma alteração pendente para commit.${SEM_COR}"
        read -p "Deseja executar apenas 'git push'? [s/N]: " SO_PUSH
        if [ "$SO_PUSH" = "s" ] || [ "$SO_PUSH" = "S" ]; then
            git -C "$SCRIPT_DIR" push
        fi
        return 0
    fi

    read -p "Mensagem do commit (Enter para padrão com data): " MSG_COMMIT
    [ -z "$MSG_COMMIT" ] && MSG_COMMIT="chore: atualização do painel ($(date '+%Y-%m-%d %H:%M'))"

    registrar_log "GIT" "Commit/Sync em ${SCRIPT_DIR}: ${MSG_COMMIT}"
    git -C "$SCRIPT_DIR" add gestao.sh modulos/ README.md 2>/dev/null || git -C "$SCRIPT_DIR" add -A
    if git -C "$SCRIPT_DIR" commit -m "$MSG_COMMIT"; then
        echo -e "${VERDE}✅ Commit criado!${SEM_COR}"
        read -p "Deseja enviar (git push) para o GitHub agora? [S/n]: " FAZER_PUSH
        if [ "$FAZER_PUSH" != "n" ] && [ "$FAZER_PUSH" != "N" ]; then
            if git -C "$SCRIPT_DIR" push; then
                registrar_log "OK" "Git push concluído com sucesso"
                echo -e "${VERDE}✅ Sincronizado com o repositório remoto!${SEM_COR}"
            else
                registrar_log "ERRO" "Falha no git push"
                echo -e "${VERMELHO}❌ Falha ao fazer push (verifique internet/autenticação).${SEM_COR}"
            fi
        fi
    else
        echo -e "${AMARELO}⚠️  Nenhum arquivo novo commitado.${SEM_COR}"
    fi
}

_cabecalho_backup() {
    echo -e "${CYAN}=== 💾 BACKUP & SYNC (SCRIPTS / DOTFILES) ===${SEM_COR}"
    local QTD_BKPS
    QTD_BKPS=$(find "${SCRIPT_DIR}/backups_emergencia" -maxdepth 1 -type f 2>/dev/null | wc -l)
    echo -e "${AMARELO}Backups em backups_emergencia/:${SEM_COR} ${QTD_BKPS}"
    echo -e "------------------------------------------------------------"
}

modulo_backup_sync() {
    local MODO_CLI="$1"
    if [ "$MODO_CLI" = "--local" ]; then
        executar_backup_local
        return $?
    fi

    local -a ITENS=(
        "local|📦 Criar Backup Local (scripts + .bashrc + zram + serviço bateria)"
        "git|☁️  Sincronizar Scripts via Git (commit + push para GitHub)"
        "listar|📂 Listar Backups em backups_emergencia/"
        "timeshift|🕒 Snapshots do Sistema (Timeshift)"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_backup" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        clear
        case "$MENU_ESCOLHA" in
            local)  executar_backup_local ;;
            git)    executar_git_sync ;;
            listar)
                echo -e "${CYAN}=== 📂 BACKUPS EM ${SCRIPT_DIR}/backups_emergencia ===${SEM_COR}"
                ls -lh "${SCRIPT_DIR}/backups_emergencia" 2>/dev/null || echo "Pasta vazia."
                ;;
            timeshift)
                if command -v timeshift >/dev/null 2>&1; then
                    echo -e "${CYAN}=== 🕒 TIMESHIFT SNAPSHOTS ===${SEM_COR}"
                    sudo timeshift --list
                    echo ""
                    read -p "Deseja criar um novo snapshot agora? [s/N]: " CRIAR_SNAP
                    if [ "$CRIAR_SNAP" = "s" ] || [ "$CRIAR_SNAP" = "S" ]; then
                        registrar_log "ADMIN" "Criando snapshot Timeshift"
                        sudo timeshift --create --comments "Painel Gestao $(date '+%Y-%m-%d %H:%M')"
                    fi
                else
                    echo -e "${AMARELO}ℹ️  Timeshift não está instalado neste sistema.${SEM_COR}"
                    echo -e "   Para instalar: ${VERDE}sudo apt install timeshift${SEM_COR}"
                fi
                ;;
            voltar|"") return ;;
        esac
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}

# --- ZRAM (SWAP COMPRIMIDO) ---

aplicar_zram() {
    local TAMANHO_GB="$1"
    case "$TAMANHO_GB" in
        2|4|6|8|12) ;;
        *)
            echo -e "${VERMELHO}❌ Tamanho inválido: '${TAMANHO_GB}'. Valores aceitos: 2, 4, 6, 8 ou 12 (GB).${SEM_COR}"
            return 1
            ;;
    esac

    local MODO_ZRAM=""
    if [ -f /usr/local/bin/zram-start.sh ]; then
        MODO_ZRAM="zram-start"
    elif [ -f /etc/systemd/zram-generator.conf ] && systemctl is-active --quiet systemd-zram-setup@zram0.service 2>/dev/null; then
        MODO_ZRAM="zram-generator"
    elif [ -f /usr/bin/init-zram-swapping ]; then
        MODO_ZRAM="zram-config"
    elif [ -f /etc/systemd/zram-generator.conf ] || [ -f /usr/lib/systemd/zram-generator.conf ] || [ -x /usr/lib/systemd/system-generators/systemd-zram-generator ] || [ -x /lib/systemd/system-generators/systemd-zram-generator ]; then
        MODO_ZRAM="zram-generator"
    fi

    local DATA_BKP
    DATA_BKP=$(date +%Y%m%d_%H%M%S)
    registrar_log "ADMIN" "Solicitada alteração de ZRAM para ${TAMANHO_GB}GB (modo: ${MODO_ZRAM:-desconhecido})"

    if [ "$MODO_ZRAM" = "zram-start" ]; then
        local ARQ_ZRAM="/usr/local/bin/zram-start.sh"
        local BACKUP="${ARQ_ZRAM}.bak.${DATA_BKP}"

        echo -e "${CYAN}🔍 Detectado: script customizado (${ARQ_ZRAM})${SEM_COR}"
        if ! sudo cp "$ARQ_ZRAM" "$BACKUP"; then
            echo -e "${VERMELHO}❌ Erro ao criar backup de ${ARQ_ZRAM}. Operação cancelada.${SEM_COR}"
            return 1
        fi
        echo -e "${VERDE}✅ Backup salvo em: ${BACKUP}${SEM_COR}"

        if ! printf '%s\n' \
            '#!/bin/bash' \
            "# Gerenciado pelo Painel de Gestão (gestao.sh) - ZRAM: ${TAMANHO_GB}GB (zstd)" \
            'modprobe zram num_devices=1 2>/dev/null || modprobe zram' \
            '' \
            'echo zstd > /sys/block/zram0/comp_algorithm' \
            "echo ${TAMANHO_GB}G > /sys/block/zram0/disksize" \
            '' \
            'mkswap /dev/zram0' \
            'swapon /dev/zram0 -p 100' \
            | sudo tee "$ARQ_ZRAM" > /dev/null; then
            echo -e "${VERMELHO}❌ Falha ao gravar ${ARQ_ZRAM}.${SEM_COR}"
            return 1
        fi
        sudo chmod +x "$ARQ_ZRAM"

        echo -e "${CYAN}🔄 Tentando reiniciar o ZRAM a quente para ${TAMANHO_GB} GB (zstd)...${SEM_COR}"
        if sudo swapoff /dev/zram0 2>/dev/null && echo 1 | sudo tee /sys/block/zram0/reset >/dev/null 2>&1 && sudo "$ARQ_ZRAM" >/dev/null 2>&1; then
            registrar_log "OK" "ZRAM atualizado a quente para ${TAMANHO_GB}GB (zram-start.sh)"
            echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
        else
            if ! swapon --show=NAME --noheadings 2>/dev/null | grep -q '/dev/zram0'; then
                sudo swapon /dev/zram0 -p 100 2>/dev/null || true
            fi
            registrar_log "AVISO" "ZRAM salvo (${TAMANHO_GB}GB) para o próximo boot (dispositivo ocupado)"
            echo -e "${AMARELO}⚠️  O dispositivo ZRAM está ocupado no momento e não pôde ser reiniciado a quente.${SEM_COR}"
            echo -e "${CYAN}ℹ️  A alteração para ${TAMANHO_GB} GB (zstd) foi salva e será aplicada automaticamente no próximo boot.${SEM_COR}"
        fi

    elif [ "$MODO_ZRAM" = "zram-config" ]; then
        local ARQ_ZRAM="/usr/bin/init-zram-swapping"
        local BACKUP="${ARQ_ZRAM}.bak.${DATA_BKP}"
        local TAMANHO_BYTES=$((TAMANHO_GB * 1024 * 1024 * 1024))

        echo -e "${CYAN}🔍 Detectado: zram-config (${ARQ_ZRAM})${SEM_COR}"
        if ! sudo cp "$ARQ_ZRAM" "$BACKUP"; then
            echo -e "${VERMELHO}❌ Erro ao criar backup de ${ARQ_ZRAM}. Operação cancelada.${SEM_COR}"
            return 1
        fi
        echo -e "${VERDE}✅ Backup salvo em: ${BACKUP}${SEM_COR}"

        if ! printf '%s\n' \
            '#!/bin/sh' \
            "# Gerenciado pelo Painel de Gestão (gestao.sh) - ZRAM: ${TAMANHO_GB}GB (zstd)" \
            '' \
            'modprobe zram' \
            '' \
            'if [ ! -e /dev/zram0 ]; then' \
            '    exit 1' \
            'fi' \
            '' \
            'echo zstd > /sys/block/zram0/comp_algorithm 2>/dev/null || true' \
            "echo ${TAMANHO_BYTES} > /sys/block/zram0/disksize" \
            'mkswap /dev/zram0 >/dev/null' \
            'swapon -p 5 /dev/zram0' \
            | sudo tee "$ARQ_ZRAM" > /dev/null; then
            echo -e "${VERMELHO}❌ Falha ao gravar ${ARQ_ZRAM}.${SEM_COR}"
            return 1
        fi
        sudo chmod +x "$ARQ_ZRAM"

        echo -e "${CYAN}🔄 Tentando reiniciar o ZRAM a quente para ${TAMANHO_GB} GB (zstd)...${SEM_COR}"
        if sudo systemctl restart zram-config 2>/dev/null; then
            registrar_log "OK" "ZRAM atualizado a quente para ${TAMANHO_GB}GB (zram-config)"
            echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
        elif sudo swapoff /dev/zram0 2>/dev/null && echo 1 | sudo tee /sys/block/zram0/reset >/dev/null 2>&1 && sudo "$ARQ_ZRAM" >/dev/null 2>&1; then
            registrar_log "OK" "ZRAM atualizado via reset manual para ${TAMANHO_GB}GB"
            echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
        else
            if ! swapon --show=NAME --noheadings 2>/dev/null | grep -q '/dev/zram0'; then
                sudo swapon -p 5 /dev/zram0 2>/dev/null || true
            fi
            registrar_log "AVISO" "ZRAM salvo (${TAMANHO_GB}GB) para o próximo boot (dispositivo ocupado)"
            echo -e "${AMARELO}⚠️  O dispositivo ZRAM está ocupado no momento e não pôde ser reiniciado a quente.${SEM_COR}"
            echo -e "${CYAN}ℹ️  A alteração para ${TAMANHO_GB} GB (zstd) foi salva e será aplicada automaticamente no próximo boot.${SEM_COR}"
        fi

    elif [ "$MODO_ZRAM" = "zram-generator" ]; then
        local ARQ_ZRAM="/etc/systemd/zram-generator.conf"
        local TAMANHO_MB=$((TAMANHO_GB * 1024))

        echo -e "${CYAN}🔍 Detectado: systemd-zram-generator (${ARQ_ZRAM})${SEM_COR}"
        if [ -f "$ARQ_ZRAM" ]; then
            local BACKUP="${ARQ_ZRAM}.bak.${DATA_BKP}"
            if ! sudo cp "$ARQ_ZRAM" "$BACKUP"; then
                echo -e "${VERMELHO}❌ Erro ao criar backup de ${ARQ_ZRAM}. Operação cancelada.${SEM_COR}"
                return 1
            fi
            echo -e "${VERDE}✅ Backup salvo em: ${BACKUP}${SEM_COR}"
        fi

        if ! printf '%s\n' \
            "# Gerenciado pelo Painel de Gestão (gestao.sh) - ZRAM: ${TAMANHO_GB}GB (zstd)" \
            '[zram0]' \
            "zram-size = ${TAMANHO_MB}" \
            'compression-algorithm = zstd' \
            'swap-priority = 100' \
            'fs-type = swap' \
            | sudo tee "$ARQ_ZRAM" > /dev/null; then
            echo -e "${VERMELHO}❌ Falha ao gravar ${ARQ_ZRAM}.${SEM_COR}"
            return 1
        fi

        echo -e "${CYAN}🔄 Tentando reiniciar o ZRAM a quente para ${TAMANHO_GB} GB (zstd)...${SEM_COR}"
        sudo systemctl daemon-reload 2>/dev/null
        if sudo systemctl stop dev-zram0.swap 2>/dev/null && sudo systemctl restart systemd-zram-setup@zram0.service 2>/dev/null && sudo systemctl start dev-zram0.swap 2>/dev/null; then
            registrar_log "OK" "ZRAM atualizado a quente para ${TAMANHO_GB}GB (zram-generator)"
            echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
        else
            if ! swapon --show=NAME --noheadings 2>/dev/null | grep -q '/dev/zram0'; then
                sudo systemctl start dev-zram0.swap 2>/dev/null || sudo swapon /dev/zram0 2>/dev/null || true
            fi
            registrar_log "AVISO" "ZRAM salvo (${TAMANHO_GB}GB) para o próximo boot (dispositivo ocupado)"
            echo -e "${AMARELO}⚠️  O dispositivo ZRAM está ocupado no momento e não pôde ser reiniciado a quente.${SEM_COR}"
            echo -e "${CYAN}ℹ️  A alteração para ${TAMANHO_GB} GB (zstd) foi salva e será aplicada automaticamente no próximo boot.${SEM_COR}"
        fi

    else
        registrar_log "ERRO" "Nenhum gerenciador ZRAM compatível encontrado"
        echo -e "${VERMELHO}❌ Nenhum serviço ZRAM compatível foi detectado no sistema.${SEM_COR}"
        echo -e "${AMARELO}Arquivos verificados: /usr/local/bin/zram-start.sh, /usr/bin/init-zram-swapping e /etc/systemd/zram-generator.conf${SEM_COR}"
        return 1
    fi
}

_cabecalho_zram() {
    echo -e "${CYAN}=== 💾 GERENCIAR TAMANHO DO ZRAM (SWAP) ===${SEM_COR}"
    echo -e "${AMARELO}📊 Status Atual do ZRAM:${SEM_COR}"
    if command -v zramctl >/dev/null 2>&1; then
        local STATUS_ZRAM
        STATUS_ZRAM=$(zramctl 2>/dev/null)
        if [ -n "$STATUS_ZRAM" ]; then
            echo "$STATUS_ZRAM"
        else
            echo -e "${AMARELO}Nenhum dispositivo ZRAM ativo no momento.${SEM_COR}"
        fi
    else
        echo -e "${VERMELHO}Comando 'zramctl' não encontrado no sistema.${SEM_COR}"
    fi
    echo -e "------------------------------------------------------------"
}

configurar_zram() {
    local -a ITENS=(
        "2|Definir ZRAM para 2 GB (zstd)"
        "4|Definir ZRAM para 4 GB (zstd)"
        "6|Definir ZRAM para 6 GB (zstd)"
        "8|Definir ZRAM para 8 GB (zstd)"
        "12|Definir ZRAM para 12 GB (zstd)"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_zram" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        case "$MENU_ESCOLHA" in
            2|4|6|8|12)
                clear
                aplicar_zram "$MENU_ESCOLHA"
                echo ""
                read -p "Pressione Enter para continuar..."
                ;;
            voltar|"") return ;;
        esac
    done
}

# --- FICHA TÉCNICA COMPLETA PARA VENDA ---

ficha_tecnica_venda() {
    local MODO_CLI="$1"
    [ "$MODO_CLI" != "--no-prompt" ] && [ "$MODO_CLI" != "--salvar" ] && clear

    local FABRICANTE MODELO_VER MODELO_COD BIOS_VER BIOS_DATA
    FABRICANTE=$(cat /sys/devices/virtual/dmi/id/sys_vendor 2>/dev/null || echo "N/A")
    MODELO_VER=$(cat /sys/devices/virtual/dmi/id/product_version 2>/dev/null || echo "")
    MODELO_COD=$(cat /sys/devices/virtual/dmi/id/product_name 2>/dev/null || echo "N/A")
    BIOS_VER=$(cat /sys/devices/virtual/dmi/id/bios_version 2>/dev/null | xargs || echo "N/A")
    BIOS_DATA=$(cat /sys/devices/virtual/dmi/id/bios_date 2>/dev/null || echo "N/A")

    local EQUIPAMENTO="${FABRICANTE}"
    [ -n "$MODELO_VER" ] && [ "$MODELO_VER" != "None" ] && EQUIPAMENTO="${EQUIPAMENTO} ${MODELO_VER}"
    [ -n "$MODELO_COD" ] && [ "$MODELO_COD" != "$MODELO_VER" ] && EQUIPAMENTO="${EQUIPAMENTO} (${MODELO_COD})"

    local CPU_MODELO CPU_NUCLEOS CPU_THREADS CPU_MAX_MHZ CPU_MAX_GHZ
    CPU_MODELO=$(LC_ALL=C lscpu 2>/dev/null | awk -F: '/^Model name:/ {gsub(/^[ \t]+/, "", $2); print $2; exit}')
    CPU_NUCLEOS=$(LC_ALL=C lscpu 2>/dev/null | awk -F: '/^Core\(s\) per socket:/ {gsub(/^[ \t]+/, "", $2); print $2; exit}')
    CPU_THREADS=$(LC_ALL=C lscpu 2>/dev/null | awk -F: '/^CPU\(s\):/ {gsub(/^[ \t]+/, "", $2); print $2; exit}')
    CPU_MAX_MHZ=$(LC_ALL=C lscpu 2>/dev/null | awk -F: '/^CPU max MHz:/ {gsub(/^[ \t]+/, "", $2); print $2; exit}')
    if [ -n "$CPU_MAX_MHZ" ]; then
        CPU_MAX_GHZ=$(LC_ALL=C awk "BEGIN {printf \"%.2f GHz\", $CPU_MAX_MHZ / 1000}")
    else
        CPU_MAX_GHZ="N/A"
    fi

    local GPU_INFO
    GPU_INFO=$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed 's/^.*: //' | paste -sd ' | ' -)
    [ -z "$GPU_INFO" ] && GPU_INFO="N/A"

    local RAM_TOTAL_KB RAM_GIB RAM_COMERCIAL ZRAM_INFO
    RAM_TOTAL_KB=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo 2>/dev/null)
    if [ -n "$RAM_TOTAL_KB" ]; then
        RAM_GIB=$(LC_ALL=C awk "BEGIN {printf \"%.1f GiB\", $RAM_TOTAL_KB / 1048576}")
        RAM_COMERCIAL=$(LC_ALL=C awk "BEGIN {g = $RAM_TOTAL_KB / 1048576; if (g <= 4) print \"4 GB\"; else if (g <= 8) print \"8 GB\"; else if (g <= 12) print \"12 GB\"; else if (g <= 16) print \"16 GB\"; else if (g <= 24) print \"24 GB\"; else if (g <= 32) print \"32 GB\"; else printf \"%.0f GB\", g}")
    else
        RAM_GIB="N/A"
        RAM_COMERCIAL="N/A"
    fi
    ZRAM_INFO=$(zramctl --noheadings -o DISKSIZE,ALGORITHM 2>/dev/null | awk '{print $1 " (" $2 ")"}' | paste -sd ', ' -)
    [ -z "$ZRAM_INFO" ] && ZRAM_INFO="Inativo"

    local DISCOS_LISTA=""
    while read -r D_NAME D_SIZE D_ROTA D_TRAN D_MODEL; do
        [ -z "$D_NAME" ] && continue
        case "$D_NAME" in
            loop*|zram*|sr*) continue ;;
        esac
        local TIPO_DISCO="SSD"
        [ "$D_ROTA" = "1" ] && TIPO_DISCO="HDD/Removível"
        [ "$D_TRAN" = "usb" ] && TIPO_DISCO="Mídia USB/SD"
        local INTERF="${D_TRAN^^}"
        [ -z "$INTERF" ] && INTERF="N/A"
        [ -z "$D_MODEL" ] && D_MODEL="Disco Genérico"
        DISCOS_LISTA="${DISCOS_LISTA}   - ${D_MODEL} | ${D_SIZE} | ${TIPO_DISCO} (${INTERF})\n"
    done < <(lsblk -d -n -o NAME,SIZE,ROTA,TRAN,MODEL 2>/dev/null)
    [ -z "$DISCOS_LISTA" ] && DISCOS_LISTA="   - N/A\n"

    local ESPACO_RAIZ
    ESPACO_RAIZ=$(df -h --output=size,avail,pcent / 2>/dev/null | awk 'NR==2 {print $1 " total (" $2 " livres / " $3 " usado)"}')

    local TELAS_INFO=""
    local S_FILE
    for S_FILE in /sys/class/drm/card*-*/status; do
        if [ -r "$S_FILE" ] && [ "$(cat "$S_FILE" 2>/dev/null)" = "connected" ]; then
            local D_PATH CONECTOR RES_MAX
            D_PATH=$(dirname "$S_FILE")
            CONECTOR=$(basename "$D_PATH" | sed 's/^card[0-9]*-//')
            RES_MAX=$(head -n 1 "$D_PATH/modes" 2>/dev/null)
            [ -n "$RES_MAX" ] && TELAS_INFO="${TELAS_INFO}${CONECTOR}: ${RES_MAX}  "
        fi
    done
    [ -z "$TELAS_INFO" ] && TELAS_INFO="N/A"

    local BAT_DIR
    BAT_DIR=$(detectar_bateria)

    local BAT_MODELO="Não detectada" BAT_CICLOS="N/A" BAT_SAUDE="N/A" BAT_ATUAL="N/A"
    if [ -n "$BAT_DIR" ]; then
        local B_FAB B_MOD B_TEC B_CAP B_ST E_FULL E_DES C_FULL C_DES
        B_FAB=$(cat "$BAT_DIR/manufacturer" 2>/dev/null)
        B_MOD=$(cat "$BAT_DIR/model_name" 2>/dev/null)
        B_TEC=$(cat "$BAT_DIR/technology" 2>/dev/null)
        BAT_MODELO="${B_FAB} ${B_MOD} (${B_TEC})"
        BAT_CICLOS=$(cat "$BAT_DIR/cycle_count" 2>/dev/null || echo "N/A")
        B_CAP=$(cat "$BAT_DIR/capacity" 2>/dev/null || echo "N/A")
        B_ST=$(cat "$BAT_DIR/status" 2>/dev/null || echo "N/A")
        BAT_ATUAL="${B_CAP}% (${B_ST})"

        E_FULL=$(cat "$BAT_DIR/energy_full" 2>/dev/null)
        E_DES=$(cat "$BAT_DIR/energy_full_design" 2>/dev/null)
        C_FULL=$(cat "$BAT_DIR/charge_full" 2>/dev/null)
        C_DES=$(cat "$BAT_DIR/charge_full_design" 2>/dev/null)

        if [ -n "$E_FULL" ] && [ -n "$E_DES" ] && [ "$E_DES" -gt 0 ] 2>/dev/null; then
            BAT_SAUDE=$(LC_ALL=C awk "BEGIN {printf \"%.1f%% (%.2f Wh de %.2f Wh originais)\", ($E_FULL / $E_DES) * 100, $E_FULL / 1000000, $E_DES / 1000000}")
        elif [ -n "$C_FULL" ] && [ -n "$C_DES" ] && [ "$C_DES" -gt 0 ] 2>/dev/null; then
            BAT_SAUDE=$(LC_ALL=C awk "BEGIN {printf \"%.1f%%\", ($C_FULL / $C_DES) * 100}")
        fi
    fi

    local WIFI_INFO ETH_INFO BT_INFO CAM_INFO CARD_INFO BIO_INFO
    WIFI_INFO=$(lspci 2>/dev/null | grep -iE 'network controller|wireless|wi-fi' | sed 's/^.*: //' | head -n 1)
    ETH_INFO=$(lspci 2>/dev/null | grep -i 'ethernet controller' | sed 's/^.*: //' | head -n 1)
    BT_INFO=$(lsusb 2>/dev/null | grep -i 'bluetooth' | sed 's/^.*ID [0-9a-f:]* //' | head -n 1)
    CAM_INFO=$(lsusb 2>/dev/null | grep -iE 'camera|webcam' | sed 's/^.*ID [0-9a-f:]* //' | head -n 1)
    CARD_INFO=$(lsusb 2>/dev/null | grep -i 'card reader' | sed 's/^.*ID [0-9a-f:]* //' | head -n 1)
    BIO_INFO=$(lsusb 2>/dev/null | grep -iE 'fingerprint|biometric|validity|synaptics.*fp' | sed 's/^.*ID [0-9a-f:]* //' | head -n 1)

    [ -z "$WIFI_INFO" ] && WIFI_INFO="Não detectado"
    [ -z "$ETH_INFO" ] && ETH_INFO="Não detectado"
    [ -z "$BT_INFO" ] && BT_INFO="Não detectado"
    [ -z "$CAM_INFO" ] && CAM_INFO="Não detectada"

    local OS_NOME KERNEL_VER
    OS_NOME=$(awk -F= '/^PRETTY_NAME=/ {gsub(/"/, "", $2); print $2}' /etc/os-release 2>/dev/null || echo "Linux")
    KERNEL_VER=$(uname -r)

    echo -e "${AZUL}============================================================${SEM_COR}"
    echo -e "${CYAN}         📋 FICHA TÉCNICA COMPLETA (PARA VENDA)             ${SEM_COR}"
    echo -e "${AZUL}============================================================${SEM_COR}"
    echo -e "${AMARELO}💻 EQUIPAMENTO:${SEM_COR}"
    echo -e "   Modelo        : ${VERDE}${EQUIPAMENTO}${SEM_COR}"
    echo -e "   BIOS          : ${BIOS_VER} (${BIOS_DATA})"
    echo ""
    echo -e "${AMARELO}⚙️  PROCESSADOR & VÍDEO:${SEM_COR}"
    echo -e "   CPU           : ${VERDE}${CPU_MODELO}${SEM_COR}"
    echo -e "   Núcleos/Clock : ${CPU_NUCLEOS} núcleos / ${CPU_THREADS} threads (Turbo até ${CPU_MAX_GHZ})"
    echo -e "   GPU           : ${GPU_INFO}"
    echo -e "   Tela          : ${TELAS_INFO}"
    echo ""
    echo -e "${AMARELO}🧠 MEMÓRIA & ARMAZENAMENTO:${SEM_COR}"
    echo -e "   Memória RAM   : ${VERDE}${RAM_COMERCIAL}${SEM_COR} (${RAM_GIB} utilizável)"
    echo -e "   ZRAM (Swap)   : ${ZRAM_INFO}"
    echo -e "   Discos        :"
    echo -ne "${DISCOS_LISTA}"
    echo -e "   Partição /    : ${ESPACO_RAIZ}"
    echo ""
    echo -e "${AMARELO}🔋 SAÚDE DA BATERIA:${SEM_COR}"
    echo -e "   Modelo        : ${BAT_MODELO}"
    echo -e "   Saúde Real    : ${VERDE}${BAT_SAUDE}${SEM_COR}"
    echo -e "   Ciclos        : ${BAT_CICLOS} ciclos"
    echo -e "   Estado Atual  : ${BAT_ATUAL}"
    echo ""
    echo -e "${AMARELO}📡 CONECTIVIDADE & PERIFÉRICOS:${SEM_COR}"
    echo -e "   Wi-Fi         : ${WIFI_INFO}"
    echo -e "   Ethernet      : ${ETH_INFO}"
    echo -e "   Bluetooth     : ${BT_INFO}"
    echo -e "   Webcam        : ${CAM_INFO}"
    [ -n "$CARD_INFO" ] && echo -e "   Leitor SD     : ${CARD_INFO}"
    [ -n "$BIO_INFO" ] && echo -e "   Biometria     : ${BIO_INFO}"
    echo ""
    echo -e "${AMARELO}🐧 SISTEMA OPERACIONAL:${SEM_COR}"
    echo -e "   Sistema       : ${OS_NOME} (Kernel ${KERNEL_VER})"
    echo -e "${AZUL}============================================================${SEM_COR}"

    local SALVAR_FICHA="n"
    if [ "$MODO_CLI" = "--salvar" ]; then
        SALVAR_FICHA="s"
    elif [ "$MODO_CLI" != "--no-prompt" ]; then
        read -p "Deseja salvar esta ficha em ~/Documentos/ficha_tecnica_pc.txt (pronta p/ anúncio)? [s/N]: " SALVAR_FICHA
    fi

    if [ "$SALVAR_FICHA" = "s" ] || [ "$SALVAR_FICHA" = "S" ]; then
        local ARQ_SAIDA="$HOME/Documentos/ficha_tecnica_pc.txt"
        mkdir -p "$HOME/Documentos"
        {
            echo "=== FICHA TÉCNICA DO COMPUTADOR ==="
            echo "Gerado em: $(date '+%d/%m/%Y %H:%M')"
            echo ""
            echo "EQUIPAMENTO"
            echo "- Modelo: ${EQUIPAMENTO}"
            echo "- BIOS: ${BIOS_VER} (${BIOS_DATA})"
            echo ""
            echo "PROCESSADOR E VÍDEO"
            echo "- CPU: ${CPU_MODELO} (${CPU_NUCLEOS} núcleos / ${CPU_THREADS} threads, até ${CPU_MAX_GHZ})"
            echo "- GPU: ${GPU_INFO}"
            echo "- Tela: ${TELAS_INFO}"
            echo ""
            echo "MEMÓRIA E ARMAZENAMENTO"
            echo "- Memória RAM: ${RAM_COMERCIAL} (${RAM_GIB} utilizável) | ZRAM: ${ZRAM_INFO}"
            echo "- Discos:"
            printf "%b" "${DISCOS_LISTA}"
            echo "- Sistema de arquivos (/): ${ESPACO_RAIZ}"
            echo ""
            echo "SAÚDE DA BATERIA"
            echo "- Modelo: ${BAT_MODELO}"
            echo "- Saúde Real: ${BAT_SAUDE}"
            echo "- Ciclos de carga: ${BAT_CICLOS}"
            echo "- Estado atual: ${BAT_ATUAL}"
            echo ""
            echo "CONECTIVIDADE E PERIFÉRICOS"
            echo "- Wi-Fi: ${WIFI_INFO}"
            echo "- Ethernet: ${ETH_INFO}"
            echo "- Bluetooth: ${BT_INFO}"
            echo "- Webcam: ${CAM_INFO}"
            [ -n "$CARD_INFO" ] && echo "- Leitor de cartão: ${CARD_INFO}"
            [ -n "$BIO_INFO" ] && echo "- Biometria: ${BIO_INFO}"
            echo ""
            echo "SISTEMA OPERACIONAL"
            echo "- ${OS_NOME} (Kernel ${KERNEL_VER})"
        } > "$ARQ_SAIDA"
        echo -e "${VERDE}✅ Ficha salva com sucesso em: ${ARQ_SAIDA}${SEM_COR}"
    fi

    if [ "$MODO_CLI" != "--no-prompt" ] && [ "$MODO_CLI" != "--salvar" ]; then
        echo ""
        read -p "Pressione Enter para voltar ao menu."
    fi
}
