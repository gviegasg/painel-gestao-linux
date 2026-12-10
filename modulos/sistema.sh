#!/bin/bash
# Módulo: Sistema, Hardware, ZRAM e Ficha Técnica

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

manutencao_sistema() {
    local MODO_CLI="$1"
    echo "🧹 Executando manutenção..."
    sudo apt update && sudo apt upgrade -y && sudo apt autoremove -y
    if [ "$MODO_CLI" != "--no-prompt" ]; then
        read -p "Concluído. Pressione Enter para voltar."
    fi
}

saude_hardware() {
    local MODO_CLI="$1"
    echo "🛡️ Relatório de Hardware:"
    echo "🌡️ Temperatura CPU: $(obter_temp_cpu)"
    if command -v upower >/dev/null 2>&1; then
        local BAT_UPOWER
        BAT_UPOWER=$(upower -e 2>/dev/null | grep 'BAT' | head -n 1)
        [ -n "$BAT_UPOWER" ] && upower -i "$BAT_UPOWER" | grep -E "percentage|capacity"
    fi
    free -h
    if [ "$MODO_CLI" != "--no-prompt" ]; then
        read -p "Pressione Enter para voltar."
    fi
}

status_rede() {
    echo "🌐 Status de Rede:"
    ping -c 3 google.com
    echo "IP Local: $(hostname -I)"
    read -p "Pressione Enter para voltar."
}

monitor_processos() {
    if ! command -v htop >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Comando 'htop' não está instalado.${SEM_COR}"
        read -p "Pressione Enter para voltar."
        return 1
    fi
    echo "📊 Abrindo htop (Pressione 'q' para sair)..."
    sleep 1
    htop
    read -p "Pressione Enter para voltar."
}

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
        return 1
    fi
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

        aplicar_zram "$TAMANHO_GB"
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}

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
