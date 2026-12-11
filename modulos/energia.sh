#!/bin/bash
# Módulo: Energia, Perfil de Desempenho e Limite/Saúde Avançada da Bateria

detectar_bateria() {
    local BAT_DIR=""
    local DIR
    for DIR in /sys/class/power_supply/BAT*; do
        if [ -d "$DIR" ]; then
            BAT_DIR="$DIR"
            if [ -f "$DIR/charge_control_start_threshold" ] && [ -f "$DIR/charge_control_end_threshold" ]; then
                break
            fi
        fi
    done
    echo "$BAT_DIR"
}

exibir_status_bateria_detalhado() {
    local BAT_DIR="$1"

    local PERFIL_ATUAL="Indisponível"
    if command -v powerprofilesctl >/dev/null 2>&1; then
        local PERFIL_SAIDA
        PERFIL_SAIDA=$(powerprofilesctl get 2>/dev/null)
        [ -n "$PERFIL_SAIDA" ] && PERFIL_ATUAL="$PERFIL_SAIDA"
    fi

    local BAT_NOME="Não detectada"
    local BAT_CAP="N/A"
    local BAT_STATUS="N/A"
    local BAT_START="N/A"
    local BAT_END="N/A"
    local BAT_CICLOS="N/A"
    local BAT_SAUDE="N/A"
    local BAT_POTENCIA="N/A"

    if [ -n "$BAT_DIR" ]; then
        BAT_NOME=$(basename "$BAT_DIR")
        [ -r "$BAT_DIR/capacity" ] && BAT_CAP="$(cat "$BAT_DIR/capacity" 2>/dev/null)%"
        [ -r "$BAT_DIR/status" ] && BAT_STATUS=$(cat "$BAT_DIR/status" 2>/dev/null)
        [ -r "$BAT_DIR/charge_control_start_threshold" ] && BAT_START="$(cat "$BAT_DIR/charge_control_start_threshold" 2>/dev/null)%"
        [ -r "$BAT_DIR/charge_control_end_threshold" ] && BAT_END="$(cat "$BAT_DIR/charge_control_end_threshold" 2>/dev/null)%"
        [ -r "$BAT_DIR/cycle_count" ] && BAT_CICLOS="$(cat "$BAT_DIR/cycle_count" 2>/dev/null) ciclos"

        local E_FULL E_DES C_FULL C_DES P_NOW V_NOW I_NOW
        E_FULL=$(cat "$BAT_DIR/energy_full" 2>/dev/null)
        E_DES=$(cat "$BAT_DIR/energy_full_design" 2>/dev/null)
        C_FULL=$(cat "$BAT_DIR/charge_full" 2>/dev/null)
        C_DES=$(cat "$BAT_DIR/charge_full_design" 2>/dev/null)

        if [ -n "$E_FULL" ] && [ -n "$E_DES" ] && [ "$E_DES" -gt 0 ] 2>/dev/null; then
            BAT_SAUDE=$(LC_ALL=C awk "BEGIN {printf \"%.1f%% (%.2f Wh / %.2f Wh originais)\", ($E_FULL / $E_DES) * 100, $E_FULL / 1000000, $E_DES / 1000000}")
        elif [ -n "$C_FULL" ] && [ -n "$C_DES" ] && [ "$C_DES" -gt 0 ] 2>/dev/null; then
            BAT_SAUDE=$(LC_ALL=C awk "BEGIN {printf \"%.1f%%\", ($C_FULL / $C_DES) * 100}")
        fi

        P_NOW=$(cat "$BAT_DIR/power_now" 2>/dev/null)
        V_NOW=$(cat "$BAT_DIR/voltage_now" 2>/dev/null)
        I_NOW=$(cat "$BAT_DIR/current_now" 2>/dev/null)
        if [ -n "$P_NOW" ] && [ "$P_NOW" -gt 0 ] 2>/dev/null; then
            BAT_POTENCIA=$(LC_ALL=C awk "BEGIN {printf \"%.2f W\", $P_NOW / 1000000}")
        elif [ -n "$V_NOW" ] && [ -n "$I_NOW" ] && [ "$I_NOW" -gt 0 ] 2>/dev/null; then
            BAT_POTENCIA=$(LC_ALL=C awk "BEGIN {printf \"%.2f W\", ($V_NOW * $I_NOW) / 1000000000000}")
        elif [ "$P_NOW" = "0" ] || [ "$I_NOW" = "0" ]; then
            BAT_POTENCIA="0.00 W (em repouso / tomada)"
        fi
    fi

    echo -e "${AMARELO}📊 Status Atual:${SEM_COR}"
    echo -e "   Perfil de Energia : ${CYAN}${PERFIL_ATUAL}${SEM_COR}"
    echo -e "   Bateria (${BAT_NOME})    : ${VERDE}${BAT_CAP}${SEM_COR} (${BAT_STATUS})"
    echo -e "   Saúde Real        : ${VERDE}${BAT_SAUDE}${SEM_COR}"
    echo -e "   Ciclos / Consumo  : ${AMARELO}${BAT_CICLOS}${SEM_COR} | ⚡ ${CYAN}${BAT_POTENCIA}${SEM_COR}"
    echo -e "   Início de Carga   : ${AMARELO}${BAT_START}${SEM_COR} (charge_control_start_threshold)"
    echo -e "   Limite de Carga   : ${AMARELO}${BAT_END}${SEM_COR} (charge_control_end_threshold)"
}

aplicar_perfil_energia() {
    local MODO="$1"
    if ! command -v powerprofilesctl >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Comando 'powerprofilesctl' não encontrado.${SEM_COR}"
        return 1
    fi

    case "${MODO,,}" in
        1|performance|desempenho)
            if powerprofilesctl set performance; then
                registrar_log "ENERGIA" "Perfil de energia definido para performance"
                echo -e "${VERDE}✅ Perfil alterado para Performance.${SEM_COR}"
            else
                echo -e "${VERMELHO}❌ Falha ao definir o perfil Performance.${SEM_COR}"
                return 1
            fi
            ;;
        2|equilibrado|balanced)
            if powerprofilesctl set balanced; then
                registrar_log "ENERGIA" "Perfil de energia definido para balanced"
                echo -e "${VERDE}✅ Perfil alterado para Equilibrado.${SEM_COR}"
            else
                echo -e "${VERMELHO}❌ Falha ao definir o perfil Equilibrado.${SEM_COR}"
                return 1
            fi
            ;;
        3|eco|economia|power-saver)
            if powerprofilesctl set power-saver; then
                registrar_log "ENERGIA" "Perfil de energia definido para power-saver"
                echo -e "${VERDE}✅ Perfil alterado para Economia de Energia.${SEM_COR}"
            else
                echo -e "${VERMELHO}❌ Falha ao definir o perfil Economia de Energia.${SEM_COR}"
                return 1
            fi
            ;;
        *)
            echo -e "${VERMELHO}❌ Perfil inválido: '${MODO}'. Use: performance, equilibrado ou eco.${SEM_COR}"
            return 1
            ;;
    esac
}

configurar_bateria() {
    local BAT_DIR="$1"
    local START_VAL="$2"
    local END_VAL="$3"
    local PERFIL_NOME="$4"

    if [ -z "$BAT_DIR" ]; then
        echo -e "${VERMELHO}❌ Nenhuma bateria encontrada em /sys/class/power_supply/BAT*.${SEM_COR}"
        return 1
    fi

    local BAT_NOME
    BAT_NOME=$(basename "$BAT_DIR")

    if [ ! -f "$BAT_DIR/charge_control_start_threshold" ] || [ ! -f "$BAT_DIR/charge_control_end_threshold" ]; then
        echo -e "${VERMELHO}❌ A bateria ${BAT_NOME} não suporta controle de limite de carga via sysfs.${SEM_COR}"
        return 1
    fi

    registrar_log "ADMIN" "Aplicando limite de bateria em ${BAT_NOME}: ${START_VAL}%-${END_VAL}% (${PERFIL_NOME})"
    echo -e "${CYAN}🔋 Aplicando ${PERFIL_NOME} em ${BAT_NOME}...${SEM_COR}"
    if ! (echo 0 | sudo tee "$BAT_DIR/charge_control_start_threshold" > /dev/null \
        && echo "$END_VAL" | sudo tee "$BAT_DIR/charge_control_end_threshold" > /dev/null \
        && echo "$START_VAL" | sudo tee "$BAT_DIR/charge_control_start_threshold" > /dev/null); then
        registrar_log "ERRO" "Falha ao gravar limites de carga em ${BAT_NOME}"
        echo -e "${VERMELHO}❌ Falha ao gravar os limites de carga. Verifique suas permissões sudo.${SEM_COR}"
        return 1
    fi
    echo -e "${VERDE}✅ Limites aplicados: inicia em ${START_VAL}%, para em ${END_VAL}%.${SEM_COR}"

    local ARQ_SERVICO="/etc/systemd/system/thinkpad-battery-limit.service"
    echo -e "${CYAN}⚙️  Configurando serviço de persistência (${ARQ_SERVICO})...${SEM_COR}"
    if ! printf '%s\n' \
        '[Unit]' \
        'Description=ThinkPad Battery Charge Limit (gestao.sh)' \
        'After=multi-user.target' \
        '' \
        '[Service]' \
        'Type=oneshot' \
        "ExecStart=/bin/sh -c 'echo 0 > ${BAT_DIR}/charge_control_start_threshold && echo ${END_VAL} > ${BAT_DIR}/charge_control_end_threshold && echo ${START_VAL} > ${BAT_DIR}/charge_control_start_threshold'" \
        'RemainAfterExit=yes' \
        '' \
        '[Install]' \
        'WantedBy=multi-user.target' \
        | sudo tee "$ARQ_SERVICO" > /dev/null; then
        registrar_log "ERRO" "Falha ao criar ${ARQ_SERVICO}"
        echo -e "${VERMELHO}❌ Falha ao gravar ${ARQ_SERVICO}.${SEM_COR}"
        return 1
    fi

    if sudo systemctl daemon-reload 2>/dev/null && sudo systemctl enable thinkpad-battery-limit.service >/dev/null 2>&1; then
        registrar_log "OK" "Limite ${START_VAL}%-${END_VAL}% persistido em thinkpad-battery-limit.service"
        echo -e "${VERDE}✅ Serviço thinkpad-battery-limit.service criado e habilitado para o próximo boot!${SEM_COR}"
    else
        echo -e "${AMARELO}⚠️  O arquivo do serviço foi salvo, mas houve erro ao habilitá-lo via systemctl.${SEM_COR}"
    fi
}

aplicar_limite_bateria_cli() {
    local PERFIL="$1"
    local BAT_DIR
    BAT_DIR=$(detectar_bateria)

    case "${PERFIL,,}" in
        tomada|80)
            configurar_bateria "$BAT_DIR" 75 80 "Modo Tomada (75% - 80%)"
            ;;
        equilibrado|85)
            configurar_bateria "$BAT_DIR" 80 85 "Modo Equilibrado (80% - 85%)"
            ;;
        viagem|100)
            configurar_bateria "$BAT_DIR" 95 100 "Modo Viagem (95% - 100%)"
            ;;
        status|"")
            exibir_status_bateria_detalhado "$BAT_DIR"
            ;;
        *)
            echo -e "${VERMELHO}❌ Perfil de bateria inválido: '${PERFIL}'. Use: tomada, equilibrado, viagem ou status.${SEM_COR}"
            return 1
            ;;
    esac
}

_cabecalho_energia() {
    local BAT_DIR
    BAT_DIR=$(detectar_bateria)
    echo -e "${CYAN}=== 🔋 ENERGIA E BATERIA ===${SEM_COR}"
    exibir_status_bateria_detalhado "$BAT_DIR"
    echo -e "------------------------------------------------------------"
}

perfil_energia() {
    local BAT_DIR
    BAT_DIR=$(detectar_bateria)

    local -a ITENS=(
        "HDR:⚡ Perfil de Energia (powerprofilesctl):"
        "perf|Performance"
        "bal|Equilibrado"
        "eco|Economia de Energia"
        "HDR:🔌 Limite de Carga da Bateria (80% Tomada):"
        "tomada|Modo Tomada (inicia em 75%, para em 80%)"
        "eq_bat|Modo Equilibrado (inicia em 80%, para em 85%)"
        "viagem|Modo Viagem (inicia em 95%, para em 100%)"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_energia" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        clear
        case "$MENU_ESCOLHA" in
            perf)   aplicar_perfil_energia performance ;;
            bal)    aplicar_perfil_energia equilibrado ;;
            eco)    aplicar_perfil_energia eco ;;
            tomada) configurar_bateria "$BAT_DIR" 75 80 "Modo Tomada (75% - 80%)" ;;
            eq_bat) configurar_bateria "$BAT_DIR" 80 85 "Modo Equilibrado (80% - 85%)" ;;
            viagem) configurar_bateria "$BAT_DIR" 95 100 "Modo Viagem (95% - 100%)" ;;
            voltar|"") return ;;
        esac
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}
