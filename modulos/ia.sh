#!/bin/bash
# Módulo: Inteligência Artificial (Ollama, Seek and Fix e Antigravity CLI)

chat_ollama() {
    if ! command -v ollama >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Comando 'ollama' não encontrado.${SEM_COR}"
        read -p "Pressione Enter para voltar ao menu."
        return 1
    fi
    echo "🧠 Iniciando LLM Local via Ollama..."
    echo "💡 Dica: Digite /bye para encerrar o chat e voltar ao menu."
    echo "---------------------------------------------------------"
    ollama run llama3.2:1b
    read -p "Pressione Enter para voltar ao menu."
}

iniciar_seek_and_fix() {
    python3 ~/.scripts/projeto_ads/seek_and_fix.py
    read -p "Pressione Enter para voltar ao menu."
}

verificar_agy() {
    if ! command -v agy >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Antigravity CLI ('agy') não encontrado no PATH.${SEM_COR}"
        echo -e "${AMARELO}Verifique se ~/.local/bin está no seu PATH ou instale o agy CLI.${SEM_COR}"
        return 1
    fi
    return 0
}

tem_internet() {
    if command -v curl >/dev/null 2>&1; then
        curl -s --head --max-time 3 https://antigravity.google >/dev/null 2>&1 && return 0
    fi
    ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1
}

obter_modelo_ollama() {
    local MODELO_PADRAO="llama3.2:1b"
    if ollama list 2>/dev/null | awk 'NR>1 {print $1}' | grep -qx "$MODELO_PADRAO"; then
        echo "$MODELO_PADRAO"
        return 0
    fi
    local PRIMEIRO_MODELO
    PRIMEIRO_MODELO=$(ollama list 2>/dev/null | awk 'NR==2 {print $1}')
    echo "${PRIMEIRO_MODELO:-$MODELO_PADRAO}"
}

executar_prompt_com_fallback() {
    local PROMPT="$1"

    if command -v agy >/dev/null 2>&1 && tem_internet; then
        echo -e "${AMARELO}🤖 Enviando para o Antigravity CLI (agy -p)...${SEM_COR}"
        echo -e "--------------------------------------------------"
        if agy -p "$PROMPT"; then
            return 0
        fi
        echo -e "${AMARELO}⚠️  O Antigravity CLI falhou. Tentando fallback offline via Ollama local...${SEM_COR}"
    else
        echo -e "${AMARELO}⚠️  Sem conexão com a internet (ou agy indisponível). Usando fallback offline via Ollama local...${SEM_COR}"
    fi

    if command -v ollama >/dev/null 2>&1; then
        local MODELO_OLLAMA
        MODELO_OLLAMA=$(obter_modelo_ollama)
        echo -e "${CYAN}🧠 Executando análise offline com Ollama (${MODELO_OLLAMA})...${SEM_COR}"
        echo -e "--------------------------------------------------"
        printf '%s\n' "$PROMPT" | ollama run "$MODELO_OLLAMA"
        return $?
    fi

    echo -e "${VERMELHO}❌ Ollama não encontrado para fallback offline.${SEM_COR}"
    return 1
}

diagnostico_logs_agy() {
    echo -e "${CYAN}🔍 Coletando telemetria e logs recentes do sistema...${SEM_COR}"
    local ERROS_JOURNAL SERVICOS_FALHA MEM_STATUS ZRAM_STATUS DISCO_STATUS TEMP_CPU
    ERROS_JOURNAL=$(journalctl -p 3 -n 30 --no-pager 2>/dev/null)
    [ -z "$ERROS_JOURNAL" ] && ERROS_JOURNAL="Sem erros registrados ou sem permissão para journalctl."

    SERVICOS_FALHA=$(systemctl --failed --no-legend --no-pager 2>/dev/null)
    [ -z "$SERVICOS_FALHA" ] && SERVICOS_FALHA="Nenhum serviço com falha."

    MEM_STATUS=$(free -h 2>/dev/null)
    ZRAM_STATUS=$(zramctl 2>/dev/null || echo "N/A")
    DISCO_STATUS=$(df -h / 2>/dev/null)
    TEMP_CPU=$(obter_temp_cpu)

    local PROMPT_DIAG
    PROMPT_DIAG=$(cat <<EOF
Você é um especialista em Linux (Zorin OS / Ubuntu). Analise os dados coletados agora desta máquina e faça um diagnóstico direto em português:
1. Destaque se há algo crítico nos logs ou serviços com falha.
2. Avalie memória RAM, ZRAM, disco e temperatura (${TEMP_CPU}).
3. Liste ações práticas e comandos exatos de correção (somente se houver problema real).

--- SERVIÇOS COM FALHA ---
${SERVICOS_FALHA}

--- MEMÓRIA RAM ---
${MEM_STATUS}

--- ZRAM ---
${ZRAM_STATUS}

--- DISCO (/) ---
${DISCO_STATUS}

--- ÚLTIMOS ERROS DO JOURNALCTL (prioridade err+) ---
${ERROS_JOURNAL}
EOF
)

    if ! executar_prompt_com_fallback "$PROMPT_DIAG"; then
        echo ""
        echo -e "${AMARELO}📋 Exibindo resumo bruto coletado (modo offline sem IA):${SEM_COR}"
        echo -e "--------------------------------------------------"
        echo -e "${CYAN}Serviços com falha:${SEM_COR}\n${SERVICOS_FALHA}"
        echo -e "${CYAN}Temperatura CPU:${SEM_COR} ${TEMP_CPU}"
        echo -e "${CYAN}Memória:${SEM_COR}\n${MEM_STATUS}"
        echo -e "${CYAN}ZRAM:${SEM_COR}\n${ZRAM_STATUS}"
    fi
}

modulo_antigravity_cli() {
    while true; do
        clear
        echo -e "${CYAN}=== 🚀 ANTIGRAVITY CLI (agy) ===${SEM_COR}"
        if command -v agy >/dev/null 2>&1; then
            echo -e "${VERDE}● Status:${SEM_COR} agy disponível em $(command -v agy)"
        else
            echo -e "${VERMELHO}● Status:${SEM_COR} agy não encontrado no PATH"
        fi
        if command -v ollama >/dev/null 2>&1; then
            echo -e "${CYAN}● Offline:${SEM_COR} fallback automático via Ollama ativo nas opções 3 e 4"
        fi
        echo -e "--------------------------------------------------"
        echo -e "${VERDE}1)${SEM_COR} Iniciar Chat Interativo (agy)"
        echo -e "${VERDE}2)${SEM_COR} Continuar Última Conversa (agy -c)"
        echo -e "${CYAN}3)${SEM_COR} Diagnóstico Automático de Logs e Sistema (agy / fallback Ollama)"
        echo -e "${CYAN}4)${SEM_COR} Pergunta Rápida no Terminal (agy / fallback Ollama)"
        echo -e "${AMARELO}5)${SEM_COR} Consultar Uso / Cota da Conta (agy usage)"
        echo -e "${AMARELO}6)${SEM_COR} Listar Conversas Salvas (agy conversations list)"
        echo -e "${AMARELO}7)${SEM_COR} Status do Remote Control (agy remote-control status)"
        echo -e "${VERMELHO}0)${SEM_COR} Voltar ao Menu Principal"
        echo -e "--------------------------------------------------"
        read -p "Selecione uma opção do Antigravity: " AGY_OP

        case $AGY_OP in
            1)
                verificar_agy && agy
                ;;
            2)
                verificar_agy && agy -c
                ;;
            3)
                diagnostico_logs_agy
                ;;
            4)
                read -p "Digite sua pergunta para a IA: " PERGUNTA_AGY
                if [ -n "$PERGUNTA_AGY" ]; then
                    executar_prompt_com_fallback "$PERGUNTA_AGY"
                else
                    echo -e "${AMARELO}Pergunta vazia. Operação cancelada.${SEM_COR}"
                fi
                ;;
            5)
                verificar_agy && agy usage
                ;;
            6)
                verificar_agy && agy conversations list
                ;;
            7)
                verificar_agy && agy remote-control status
                ;;
            0)
                return
                ;;
            *)
                echo -e "${VERMELHO}Opção inválida.${SEM_COR}"
                sleep 1
                continue
                ;;
        esac

        echo ""
        read -p "Pressione Enter para continuar..."
    done
}
