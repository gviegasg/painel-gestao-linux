#!/bin/bash

# --- DIRETÓRIO BASE ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- CONFIGURAÇÕES DE CORES ---
AZUL='\033[0;34m'
VERDE='\033[0;32m'
AMARELO='\033[1;33m'
VERMELHO='\033[0;31m'
CYAN='\033[0;36m'
SEM_COR='\033[0m'

# --- CARREGAMENTO DOS MÓDULOS ---
for MODULO in energia.sh sistema.sh ia.sh estudos.sh jogos.sh; do
    if [ -r "${SCRIPT_DIR}/modulos/${MODULO}" ]; then
        # shellcheck source=/dev/null
        source "${SCRIPT_DIR}/modulos/${MODULO}"
    else
        echo -e "${VERMELHO}❌ Erro: módulo não encontrado: ${SCRIPT_DIR}/modulos/${MODULO}${SEM_COR}" >&2
        exit 1
    fi
done

editar_proprio_script() {
    clear
    echo -e "${CYAN}=== 📝 EDITAR SCRIPT / MÓDULOS (NANO) ===${SEM_COR}"
    echo -e "${VERDE}1)${SEM_COR} Menu Principal (gestao.sh)"
    echo -e "${VERDE}2)${SEM_COR} Módulo Sistema / ZRAM / Ficha (modulos/sistema.sh)"
    echo -e "${VERDE}3)${SEM_COR} Módulo Energia / Bateria (modulos/energia.sh)"
    echo -e "${VERDE}4)${SEM_COR} Módulo IA / Antigravity (modulos/ia.sh)"
    echo -e "${VERDE}5)${SEM_COR} Módulo Estudos / GitHub (modulos/estudos.sh)"
    echo -e "${VERDE}6)${SEM_COR} Módulo Jogos (modulos/jogos.sh)"
    echo -e "${VERMELHO}0)${SEM_COR} Voltar ao Menu Principal"
    echo -e "------------------------------------------"
    read -p "Qual arquivo deseja editar? " ED_OP

    case $ED_OP in
        1) nano "${SCRIPT_DIR}/gestao.sh" ;;
        2) nano "${SCRIPT_DIR}/modulos/sistema.sh" ;;
        3) nano "${SCRIPT_DIR}/modulos/energia.sh" ;;
        4) nano "${SCRIPT_DIR}/modulos/ia.sh" ;;
        5) nano "${SCRIPT_DIR}/modulos/estudos.sh" ;;
        6) nano "${SCRIPT_DIR}/modulos/jogos.sh" ;;
        0) return ;;
        *) echo -e "${VERMELHO}Opção inválida.${SEM_COR}"; sleep 1 ;;
    esac
}

# --- INTERFACE DE LINHA DE COMANDO (MODO CLI DIRETO) ---
exibir_ajuda_cli() {
    echo -e "${CYAN}Uso:${SEM_COR} $(basename "$0") [comando] [opções]"
    echo ""
    echo -e "${AMARELO}Sem argumentos:${SEM_COR} abre o painel interativo completo."
    echo ""
    echo -e "${AMARELO}Comandos diretos (CLI):${SEM_COR}"
    echo -e "  ${VERDE}status${SEM_COR}                          Mostra telemetria rápida (CPU, RAM, ZRAM, Bateria)"
    echo -e "  ${VERDE}zram${SEM_COR} [2|4|6|8|12|status]        Exibe status ou altera o tamanho do ZRAM (zstd)"
    echo -e "  ${VERDE}bateria${SEM_COR} [tomada|equilibrado|viagem|status]"
    echo -e "                                  Exibe saúde ou aplica limite de carga da bateria"
    echo -e "  ${VERDE}perfil${SEM_COR} [performance|equilibrado|eco|status]"
    echo -e "                                  Exibe ou altera o perfil de energia (powerprofilesctl)"
    echo -e "  ${VERDE}ficha${SEM_COR} [--salvar]                Exibe a ficha técnica para venda (e salva se --salvar)"
    echo -e "  ${VERDE}agy${SEM_COR} [diagnostico|chat|continue|usage|<pergunta>]"
    echo -e "                                  Atalho direto para o Antigravity CLI"
    echo -e "  ${VERDE}manutencao${SEM_COR}                      Executa apt update + upgrade + autoremove"
    echo -e "  ${VERDE}help${SEM_COR}                            Exibe esta ajuda"
}

executar_cli() {
    local CMD="${1,,}"
    shift

    case "$CMD" in
        status)
            echo -e "${AZUL}============================================================${SEM_COR}"
            exibir_mini_dashboard
            echo -e "${AZUL}============================================================${SEM_COR}"
            ;;
        zram)
            if [ -z "$1" ] || [ "${1,,}" = "status" ]; then
                zramctl 2>/dev/null || echo "Nenhum dispositivo ZRAM ativo."
            else
                aplicar_zram "$1"
            fi
            ;;
        bateria|bat)
            aplicar_limite_bateria_cli "${1:-status}"
            ;;
        perfil|energia)
            if [ -z "$1" ] || [ "${1,,}" = "status" ]; then
                if command -v powerprofilesctl >/dev/null 2>&1; then
                    echo "Perfil atual: $(powerprofilesctl get 2>/dev/null || echo 'Indisponível')"
                else
                    echo "powerprofilesctl não encontrado."
                fi
            else
                aplicar_perfil_energia "$1"
            fi
            ;;
        ficha|venda)
            if [ "$1" = "--salvar" ] || [ "$1" = "-s" ]; then
                ficha_tecnica_venda --salvar
            else
                ficha_tecnica_venda --no-prompt
            fi
            ;;
        agy|antigravity)
            case "${1,,}" in
                ""|chat)
                    verificar_agy && agy
                    ;;
                continue|c|-c)
                    verificar_agy && agy -c
                    ;;
                diagnostico|diag|logs)
                    diagnostico_logs_agy
                    ;;
                usage|cota)
                    verificar_agy && agy usage
                    ;;
                *)
                    executar_prompt_com_fallback "$*"
                    ;;
            esac
            ;;
        manutencao|update)
            manutencao_sistema --no-prompt
            ;;
        help|-h|--help)
            exibir_ajuda_cli
            ;;
        *)
            echo -e "${VERMELHO}❌ Comando desconhecido: '${CMD}'${SEM_COR}"
            echo ""
            exibir_ajuda_cli
            return 1
            ;;
    esac
}

if [ $# -gt 0 ]; then
    executar_cli "$@"
    exit $?
fi

# --- LOOP PRINCIPAL DO MENU INTERATIVO ---
while true; do
    clear
    echo -e "${AZUL}============================================================"
    echo -e "              PAINEL DE GESTÃO - ZORIN OS                   "
    echo -e "                 Analista: gviegasg                         "
    echo -e "============================================================${SEM_COR}"
    exibir_mini_dashboard
    echo -e "${AZUL}------------------------------------------------------------${SEM_COR}"
    echo -e "${AMARELO}[ Sistema & Hardware ]${SEM_COR}"
    echo -e " ${VERDE}2)${SEM_COR}  Manutenção (Update + Limpeza)"
    echo -e " ${VERDE}3)${SEM_COR}  Saúde do Sistema (CPU, Bateria, RAM)"
    echo -e " ${VERDE}4)${SEM_COR}  Energia e Bateria (Perfil / Limite 80% / Saúde)"
    echo -e " ${VERDE}5)${SEM_COR}  Status de Rede e IP"
    echo -e " ${VERDE}6)${SEM_COR}  Monitor de Processos (htop)"
    echo -e " ${VERDE}15)${SEM_COR} Gerenciar Tamanho do ZRAM (Swap)"
    echo -e " ${CYAN}16)${SEM_COR} Ficha Técnica para Venda (Resumo Completo)"
    echo -e "${AMARELO}[ Estudos & Desenvolvimento ]${SEM_COR}"
    echo -e " ${VERDE}1)${SEM_COR}  Iniciar Ambiente (Brave + VS Code)"
    echo -e " ${CYAN}7)${SEM_COR}  Módulo ADS (Python + SQL)"
    echo -e " ${AMARELO}8)${SEM_COR}  Guia de Atalhos Rápidos"
    echo -e " ${CYAN}12)${SEM_COR} Editar este Menu / Módulos (Nano)"
    echo -e " ${VERDE}13)${SEM_COR} GitHub CLI (Repositórios e Status)"
    echo -e "${AMARELO}[ IA & Automação ]${SEM_COR}"
    echo -e " ${CYAN}9)${SEM_COR}  Chat com LLM Local (Ollama Llama 3.2)"
    echo -e " ${AMARELO}14)${SEM_COR} Seek and Fix (Auto-Diagnóstico e Reparo IA)"
    echo -e " ${CYAN}17)${SEM_COR} Antigravity CLI (agy - Chat & Diagnóstico de Logs)"
    echo -e "${AMARELO}[ Jogos & Treinamento ]${SEM_COR}"
    echo -e " ${AMARELO}10)${SEM_COR} RPG: A Fortaleza dos Servidores (Linux)"
    echo -e " ${AMARELO}11)${SEM_COR} RPG: O Oráculo dos Dados (Python/SQL)"
    echo -e "${AZUL}------------------------------------------------------------${SEM_COR}"
    echo -e " ${VERMELHO}0)${SEM_COR}  Sair"
    echo -e "${AZUL}============================================================${SEM_COR}"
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
        16) ficha_tecnica_venda ;;
        17) modulo_antigravity_cli ;;
        0) echo "Encerrando painel..."; exit 0 ;;
        *) echo "Opção inválida."; sleep 1 ;;
    esac
done
