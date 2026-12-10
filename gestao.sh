#!/bin/bash

# --- CONFIGURAÇÕES DE CORES ---
AZUL='\033[0;34m'
VERDE='\033[0;32m'
AMARELO='\033[1;33m'
VERMELHO='\033[0;31m'
CYAN='\033[0;36m'
SEM_COR='\033[0m'

# --- MÓDULOS / FUNÇÕES ---

iniciar_ambiente() {
    DATA=$(date +%Y-%m-%d)
    PASTA=~/Documentos/Estudos/$DATA
    mkdir -p "$PASTA"
    echo "🚀 Abrindo ambiente em: $PASTA"
    code "$PASTA" & brave-browser &
    sleep 2
}

manutencao_sistema() {
    echo "🧹 Executando manutenção..."
    sudo apt update && sudo apt upgrade -y && sudo apt autoremove -y
    read -p "Concluído. Pressione Enter para voltar."
}

saude_hardware() {
    echo "🛡️ Relatório de Hardware:"
    TEMP=$(cat /sys/class/thermal/thermal_zone0/temp)
    echo "🌡️ Temperatura CPU: $((TEMP/1000))°C"
    upower -i $(upower -e | grep 'BAT') | grep -E "percentage|capacity"
    free -h
    read -p "Pressione Enter para voltar."
}

perfil_energia() {
    echo "🔋 1.Performance | 2.Equilibrado | 3.Economia"
    read -p "Escolha: " MOD
    if [ "$MOD" == "1" ]; then powerprofilesctl set performance
    elif [ "$MOD" == "2" ]; then powerprofilesctl set balanced
    elif [ "$MOD" == "3" ]; then powerprofilesctl set power-saver
    fi
}

status_rede() {
    echo "🌐 Status de Rede:"
    ping -c 3 google.com
    echo "IP Local: $(hostname -I)"
    read -p "Pressione Enter para voltar."
}

monitor_processos() {
    echo "📊 Abrindo htop (Pressione 'q' para sair)..."
    sleep 1
    htop
    read -p "Pressione Enter para voltar."
}

executar_modulo_ads() {
    echo "🐍 Executando Módulo ADS (Python + SQL)..."
    python3 ~/.scripts/projeto_ads/main.py
    read -p "Pressione Enter para voltar."
}

guia_atalhos() {
    clear
    echo -e "${AMARELO}=== GUIA DE ATALHOS RÁPIDOS ===${SEM_COR}"
    echo -e "${VERDE}ls${SEM_COR}      : Lista arquivos da pasta atual."
    echo -e "${VERDE}cd [dir]${SEM_COR}: Entra em uma pasta."
    echo -e "${VERDE}pwd${SEM_COR}     : Mostra o caminho da pasta atual."
    echo -e "${VERDE}mkdir${SEM_COR}   : Cria uma pasta nova."
    echo -e "${VERDE}rm [arq]${SEM_COR}: Deleta um arquivo."
    echo -e "----------------------------------"
    read -p "Pressione Enter para voltar ao menu."
}

chat_ollama() {
    echo "🧠 Iniciando LLM Local via Ollama..."
    echo "💡 Dica: Digite /bye para encerrar o chat e voltar ao menu."
    echo "---------------------------------------------------------"
    ollama run llama3.2:1b
    read -p "Pressione Enter para voltar ao menu."
}

jogar_terminal_linux() {
    bash ~/.scripts/jogo_linux.sh
}

jogar_arena_dev() {
    python3 ~/.scripts/projeto_ads/jogo_dev.py
}

editar_proprio_script() {
    echo "📝 Abrindo o script no editor Nano..."
    sleep 1
    nano ~/.scripts/gestao.sh
}

iniciar_seek_and_fix() {
    python3 ~/.scripts/projeto_ads/seek_and_fix.py
    read -p "Pressione Enter para voltar ao menu."
}

modulo_github_cli() {
    clear
    echo -e "${CYAN}=== 🐙 CENTRAL GITHUB CLI (gh) ===${SEM_COR}"
    echo -e "${VERDE}1)${SEM_COR} Status da Conta (gh auth status)"
    echo -e "${VERDE}2)${SEM_COR} Listar Meus Repositórios (gh repo list)"
    echo -e "${VERDE}3)${SEM_COR} Criar Novo Repositório Remoto"
    echo -e "${VERDE}4)${SEM_COR} Visualizar Issues / Tarefas Abertas"
    echo -e "${VERMELHO}0)${SEM_COR} Voltar ao Menu Principal"
    echo -e "-----------------------------------"
    read -p "Selecione uma opção do GitHub: " GH_OP

    case $GH_OP in
        1)
            gh auth status
            ;;
        2)
            gh repo list --limit 10
            ;;
        3)
            read -p "Nome do novo repositório: " NOME_REPO
            read -p "Público ou Privado? (public/private): " TIPO_REPO
            gh repo create "$NOME_REPO" --"$TIPO_REPO" --confirm
            ;;
        4)
            gh issue list
            ;;
        0)
            return
            ;;
        *)
            echo "Opção inválida."
            ;;
    esac
    echo ""
    read -p "Pressione Enter para voltar ao painel."
}

configurar_zram() {
    while true; do
        clear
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
        echo -e "-------------------------------------------"
        echo -e "${VERDE}1)${SEM_COR} Definir ZRAM para 2 GB (zstd)"
        echo -e "${VERDE}2)${SEM_COR} Definir ZRAM para 4 GB (zstd)"
        echo -e "${VERDE}3)${SEM_COR} Definir ZRAM para 6 GB (zstd)"
        echo -e "${VERDE}4)${SEM_COR} Definir ZRAM para 8 GB (zstd)"
        echo -e "${VERDE}5)${SEM_COR} Definir ZRAM para 12 GB (zstd)"
        echo -e "${VERMELHO}0)${SEM_COR} Voltar ao Menu Principal"
        echo -e "-------------------------------------------"
        read -p "Selecione o tamanho desejado para o ZRAM: " ZRAM_OP

        local TAMANHO_GB=""
        case $ZRAM_OP in
            1) TAMANHO_GB=2 ;;
            2) TAMANHO_GB=4 ;;
            3) TAMANHO_GB=6 ;;
            4) TAMANHO_GB=8 ;;
            5) TAMANHO_GB=12 ;;
            0) return ;;
            *)
                echo -e "${VERMELHO}Opção inválida.${SEM_COR}"
                sleep 1
                continue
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

        if [ "$MODO_ZRAM" = "zram-start" ]; then
            local ARQ_ZRAM="/usr/local/bin/zram-start.sh"
            local BACKUP="${ARQ_ZRAM}.bak.${DATA_BKP}"

            echo -e "${CYAN}🔍 Detectado: script customizado (${ARQ_ZRAM})${SEM_COR}"
            if ! sudo cp "$ARQ_ZRAM" "$BACKUP"; then
                echo -e "${VERMELHO}❌ Erro ao criar backup de ${ARQ_ZRAM}. Operação cancelada.${SEM_COR}"
                echo ""
                read -p "Pressione Enter para continuar..."
                continue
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
                echo ""
                read -p "Pressione Enter para continuar..."
                continue
            fi
            sudo chmod +x "$ARQ_ZRAM"

            echo -e "${CYAN}🔄 Tentando reiniciar o ZRAM a quente para ${TAMANHO_GB} GB (zstd)...${SEM_COR}"
            if sudo swapoff /dev/zram0 2>/dev/null && echo 1 | sudo tee /sys/block/zram0/reset >/dev/null 2>&1 && sudo "$ARQ_ZRAM" >/dev/null 2>&1; then
                echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
            else
                if ! swapon --show=NAME --noheadings 2>/dev/null | grep -q '/dev/zram0'; then
                    sudo swapon /dev/zram0 -p 100 2>/dev/null || true
                fi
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
                echo ""
                read -p "Pressione Enter para continuar..."
                continue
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
                echo ""
                read -p "Pressione Enter para continuar..."
                continue
            fi
            sudo chmod +x "$ARQ_ZRAM"

            echo -e "${CYAN}🔄 Tentando reiniciar o ZRAM a quente para ${TAMANHO_GB} GB (zstd)...${SEM_COR}"
            if sudo systemctl restart zram-config 2>/dev/null; then
                echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
            elif sudo swapoff /dev/zram0 2>/dev/null && echo 1 | sudo tee /sys/block/zram0/reset >/dev/null 2>&1 && sudo "$ARQ_ZRAM" >/dev/null 2>&1; then
                echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
            else
                if ! swapon --show=NAME --noheadings 2>/dev/null | grep -q '/dev/zram0'; then
                    sudo swapon -p 5 /dev/zram0 2>/dev/null || true
                fi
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
                    echo ""
                    read -p "Pressione Enter para continuar..."
                    continue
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
                echo ""
                read -p "Pressione Enter para continuar..."
                continue
            fi

            echo -e "${CYAN}🔄 Tentando reiniciar o ZRAM a quente para ${TAMANHO_GB} GB (zstd)...${SEM_COR}"
            sudo systemctl daemon-reload 2>/dev/null
            if sudo systemctl stop dev-zram0.swap 2>/dev/null && sudo systemctl restart systemd-zram-setup@zram0.service 2>/dev/null && sudo systemctl start dev-zram0.swap 2>/dev/null; then
                echo -e "${VERDE}✅ ZRAM atualizado para ${TAMANHO_GB} GB (zstd) com sucesso!${SEM_COR}"
            else
                if ! swapon --show=NAME --noheadings 2>/dev/null | grep -q '/dev/zram0'; then
                    sudo systemctl start dev-zram0.swap 2>/dev/null || sudo swapon /dev/zram0 2>/dev/null || true
                fi
                echo -e "${AMARELO}⚠️  O dispositivo ZRAM está ocupado no momento e não pôde ser reiniciado a quente.${SEM_COR}"
                echo -e "${CYAN}ℹ️  A alteração para ${TAMANHO_GB} GB (zstd) foi salva e será aplicada automaticamente no próximo boot.${SEM_COR}"
            fi

        else
            echo -e "${VERMELHO}❌ Nenhum serviço ZRAM compatível foi detectado no sistema.${SEM_COR}"
            echo -e "${AMARELO}Arquivos verificados: /usr/local/bin/zram-start.sh, /usr/bin/init-zram-swapping e /etc/systemd/zram-generator.conf${SEM_COR}"
        fi

        echo ""
        read -p "Pressione Enter para continuar..."
    done
}

# --- LOOP PRINCIPAL DO MENU ---

while true; do
    clear
    echo -e "${AZUL}=========================================="
    echo -e "       PAINEL DE GESTÃO - ZORIN OS        "
    echo -e "          Analista: gviegasg              "
    echo -e "==========================================${SEM_COR}"
    echo -e "${VERDE}1)${SEM_COR} Iniciar Ambiente (Brave + VS Code)"
    echo -e "${VERDE}2)${SEM_COR} Manutenção (Update + Limpeza)"
    echo -e "${VERDE}3)${SEM_COR} Saúde do Sistema (CPU, Bateria, RAM)"
    echo -e "${VERDE}4)${SEM_COR} Perfil de Energia (Performance/Eco)"
    echo -e "${VERDE}5)${SEM_COR} Status de Rede e IP"
    echo -e "${VERDE}6)${SEM_COR} Monitor de Processos (htop)"
    echo -e "${CYAN}7)${SEM_COR} Módulo ADS (Python + SQL)"
    echo -e "${AMARELO}8)${SEM_COR} Guia de Atalhos Rápidos"
    echo -e "${CYAN}9)${SEM_COR} Chat com LLM Local (Ollama Llama 3.2)"
    echo -e "${AMARELO}10)${SEM_COR} RPG: A Fortaleza dos Servidores (Linux)"
    echo -e "${AMARELO}11)${SEM_COR} RPG: O Oráculo dos Dados (Python/SQL)"
    echo -e "${CYAN}12)${SEM_COR} Editar este Menu (Nano)"
    echo -e "${VERDE}13)${SEM_COR} GitHub CLI (Repositórios e Status)"
    echo -e "${AMARELO}14)${SEM_COR} Seek and Fix (Auto-Diagnóstico e Reparo IA)"
    echo -e "${VERDE}15)${SEM_COR} Gerenciar Tamanho do ZRAM (Swap)"
    echo -e "${VERMELHO}0)${SEM_COR} Sair"
    echo -e "${AZUL}==========================================${SEM_COR}"
    read -p "Selecione uma opção: " OPCAO

    case $OPCAO in
        1) iniciar_ambiente ;;
        2) manutencao_sistema ;;
        3) saude_hardware ;;
        4) perfil_energia ;;
        5) status_rede ;;
        6) monitor_processos ;;
        7) executar_modulo_ads ;;
        8) guia_atalhos ;;
        9) chat_ollama ;;
        10) jogar_terminal_linux ;;
        11) jogar_arena_dev ;;
        12) editar_proprio_script ;;
        13) modulo_github_cli ;;
	14) iniciar_seek_and_fix ;;
        15) configurar_zram ;;
        0) echo "Encerrando painel..."; exit 0 ;;
        *) echo "Opção inválida."; sleep 1 ;;
    esac
done
