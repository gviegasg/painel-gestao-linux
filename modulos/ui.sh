#!/bin/bash
# Módulo: Interface (Navegação por Setas) e Auditoria/Log

LOG_DIR="${SCRIPT_DIR}/logs"
LOG_ARQUIVO="${LOG_DIR}/gestao.log"

registrar_log() {
    local NIVEL="$1"
    shift
    local MENSAGEM="$*"
    mkdir -p "$LOG_DIR" 2>/dev/null || return 0
    printf '[%s] [%s] (%s) %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$NIVEL" "${USER:-usuario}" "$MENSAGEM" >> "$LOG_ARQUIVO" 2>/dev/null || true
}

mostrar_log_acoes() {
    clear
    echo -e "${CYAN}=== 📜 LOG DE AÇÕES ADMINISTRATIVAS ===${SEM_COR}"
    echo -e "${AMARELO}Arquivo: ${LOG_ARQUIVO}${SEM_COR}"
    echo -e "------------------------------------------------------------"
    if [ -r "$LOG_ARQUIVO" ] && [ -s "$LOG_ARQUIVO" ]; then
        tail -n 30 "$LOG_ARQUIVO"
    else
        echo -e "${AMARELO}Nenhum registro de ação encontrado ainda.${SEM_COR}"
    fi
    echo -e "------------------------------------------------------------"
    read -p "Pressione Enter para voltar."
}

# Navegador interativo por setas (↑/↓ + Enter + q/ESC), sem flicker.
# Uso:
#   ITENS=("HDR:[ Categoria ]" "chave1|Rótulo 1" "chave2|Rótulo 2" "voltar|Voltar")
#   selecionar_menu_setas "funcao_cabecalho" ITENS [indice_inicial]
# Resultado retornado em:
#   MENU_ESCOLHA  -> chave selecionada
#   MENU_ULTIMO_IDX -> posição do cursor (para restaurar ao voltar)
selecionar_menu_setas() {
    local CABECALHO_FN="$1"
    local -n _LISTA_ITENS="$2"
    local IDX_INICIAL="${3:-0}"

    local -a KEYS=()
    local -a LABELS=()
    local -a IS_HDR=()
    local -a VALID_IDX=()

    local ITEM i=0
    for ITEM in "${_LISTA_ITENS[@]}"; do
        if [[ "$ITEM" == HDR:* ]]; then
            KEYS+=("")
            LABELS+=("${ITEM#HDR:}")
            IS_HDR+=(1)
        else
            KEYS+=("${ITEM%%|*}")
            LABELS+=("${ITEM#*|}")
            IS_HDR+=(0)
            VALID_IDX+=("$i")
        fi
        ((i++))
    done

    local TOTAL_VALID=${#VALID_IDX[@]}
    if [ "$TOTAL_VALID" -eq 0 ]; then
        MENU_ESCOLHA=""
        return 1
    fi

    local SEL_POS="$IDX_INICIAL"
    if [ "$SEL_POS" -lt 0 ] || [ "$SEL_POS" -ge "$TOTAL_VALID" ]; then
        SEL_POS=0
    fi

    # Captura cabeçalho uma vez por abertura para evitar flicker/atraso nas setas
    local CABECALHO_TEXTO=""
    if [ -n "$CABECALHO_FN" ] && declare -F "$CABECALHO_FN" >/dev/null 2>&1; then
        CABECALHO_TEXTO=$("$CABECALHO_FN")
    fi

    # Modo fallback quando não há TTY interativo (ex.: entrada via pipe/testes)
    if [ ! -t 0 ]; then
        [ -n "$CABECALHO_TEXTO" ] && printf '%b\n' "$CABECALHO_TEXTO"
        local n=1
        for ((i = 0; i < ${#LABELS[@]}; i++)); do
            if [ "${IS_HDR[$i]}" -eq 1 ]; then
                printf '%b\n' "${AMARELO}${LABELS[$i]}${SEM_COR}"
            else
                printf ' %2d) %s\n' "$n" "${LABELS[$i]}"
                ((n++))
            fi
        done
        local ENTRADA
        IFS= read -r ENTRADA || {
            MENU_ESCOLHA="${KEYS[${VALID_IDX[$((TOTAL_VALID - 1))]}]}"
            return 0
        }
        if [ "$ENTRADA" = "0" ] || [ "${ENTRADA,,}" = "q" ]; then
            MENU_ESCOLHA="${KEYS[${VALID_IDX[$((TOTAL_VALID - 1))]}]}"
            MENU_ULTIMO_IDX=$((TOTAL_VALID - 1))
            return 0
        fi
        if [[ "$ENTRADA" =~ ^[0-9]+$ ]] && [ "$ENTRADA" -ge 1 ] && [ "$ENTRADA" -le "$TOTAL_VALID" ]; then
            SEL_POS=$((ENTRADA - 1))
            MENU_ESCOLHA="${KEYS[${VALID_IDX[$SEL_POS]}]}"
            MENU_ULTIMO_IDX="$SEL_POS"
            return 0
        fi
        # Permite também selecionar diretamente pela chave textual
        local k
        for ((k = 0; k < TOTAL_VALID; k++)); do
            if [ "${KEYS[${VALID_IDX[$k]}]}" = "$ENTRADA" ]; then
                MENU_ESCOLHA="$ENTRADA"
                MENU_ULTIMO_IDX="$k"
                return 0
            fi
        done
        MENU_ESCOLHA="${KEYS[${VALID_IDX[$((TOTAL_VALID - 1))]}]}"
        return 0
    fi

    # Modo interativo real com setas (↑/↓)
    tput civis 2>/dev/null || true
    trap 'tput cnorm 2>/dev/null || true' RETURN

    clear
    local TECLA SEQ
    while true; do
        tput cup 0 0 2>/dev/null || printf '\033[H'
        if [ -n "$CABECALHO_TEXTO" ]; then
            while IFS= read -r LINHA_CAB; do
                printf '%b\033[K\n' "$LINHA_CAB"
            done <<< "$CABECALHO_TEXTO"
        fi

        local ATIVO_IDX="${VALID_IDX[$SEL_POS]}"
        for ((i = 0; i < ${#LABELS[@]}; i++)); do
            if [ "${IS_HDR[$i]}" -eq 1 ]; then
                printf '%b\033[K\n' "${AMARELO}${LABELS[$i]}${SEM_COR}"
            elif [ "$i" -eq "$ATIVO_IDX" ]; then
                if [ "${KEYS[$i]}" = "sair" ] || [ "${KEYS[$i]}" = "voltar" ]; then
                    printf '%b\033[K\n' " ${VERMELHO}❯ \033[1;7m ${LABELS[$i]} ${SEM_COR}"
                else
                    printf '%b\033[K\n' " ${CYAN}❯ \033[1;7m ${LABELS[$i]} ${SEM_COR}"
                fi
            else
                if [ "${KEYS[$i]}" = "sair" ] || [ "${KEYS[$i]}" = "voltar" ]; then
                    printf '%b\033[K\n' "   ${VERMELHO}${LABELS[$i]}${SEM_COR}"
                else
                    printf '%b\033[K\n' "   ${LABELS[$i]}"
                fi
            fi
        done

        printf '%b\033[K\n' "${AZUL}------------------------------------------------------------${SEM_COR}"
        printf '%b\033[K\n' " ${CYAN}↑/↓${SEM_COR} Navegar  •  ${VERDE}Enter${SEM_COR} Selecionar  •  ${VERMELHO}q / ESC${SEM_COR} Voltar/Sair"
        printf '\033[J'

        IFS= read -rsn1 TECLA
        if [ "$TECLA" = $'\x1b' ]; then
            IFS= read -rsn2 -t 0.05 SEQ
            case "$SEQ" in
                "[A")
                    SEL_POS=$(( (SEL_POS - 1 + TOTAL_VALID) % TOTAL_VALID ))
                    ;;
                "[B")
                    SEL_POS=$(( (SEL_POS + 1) % TOTAL_VALID ))
                    ;;
                "[H"|"[1")
                    [ "$SEQ" = "[1" ] && IFS= read -rsn1 -t 0.02 _
                    SEL_POS=0
                    ;;
                "[F"|"[4")
                    [ "$SEQ" = "[4" ] && IFS= read -rsn1 -t 0.02 _
                    SEL_POS=$((TOTAL_VALID - 1))
                    ;;
                "")
                    MENU_ESCOLHA="${KEYS[${VALID_IDX[$((TOTAL_VALID - 1))]}]}"
                    MENU_ULTIMO_IDX=$((TOTAL_VALID - 1))
                    tput cnorm 2>/dev/null || true
                    return 0
                    ;;
            esac
        elif [ "$TECLA" = "k" ] || [ "$TECLA" = "K" ]; then
            SEL_POS=$(( (SEL_POS - 1 + TOTAL_VALID) % TOTAL_VALID ))
        elif [ "$TECLA" = "j" ] || [ "$TECLA" = "J" ]; then
            SEL_POS=$(( (SEL_POS + 1) % TOTAL_VALID ))
        elif [ "$TECLA" = "q" ] || [ "$TECLA" = "Q" ]; then
            MENU_ESCOLHA="${KEYS[${VALID_IDX[$((TOTAL_VALID - 1))]}]}"
            MENU_ULTIMO_IDX=$((TOTAL_VALID - 1))
            tput cnorm 2>/dev/null || true
            return 0
        elif [ -z "$TECLA" ]; then
            MENU_ESCOLHA="${KEYS[${VALID_IDX[$SEL_POS]}]}"
            MENU_ULTIMO_IDX="$SEL_POS"
            tput cnorm 2>/dev/null || true
            return 0
        fi
    done
}
