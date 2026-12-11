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

# --- RESTAURAÇÃO SEGURA DO CURSOR ---
trap 'tput cnorm 2>/dev/null || true' EXIT INT TERM

# --- CARREGAMENTO DOS MÓDULOS ---
for MODULO in ui.sh energia.sh sistema.sh ia.sh estudos.sh jogos.sh; do
    if [ -r "${SCRIPT_DIR}/modulos/${MODULO}" ]; then
        # shellcheck source=/dev/null
        source "${SCRIPT_DIR}/modulos/${MODULO}"
    else
        echo -e "${VERMELHO}❌ Erro: módulo não encontrado: ${SCRIPT_DIR}/modulos/${MODULO}${SEM_COR}" >&2
        exit 1
    fi
done

_cabecalho_editor() {
    echo -e "${CYAN}=== 📝 EDITAR SCRIPT / MÓDULOS (NANO) ===${SEM_COR}"
    echo -e "------------------------------------------------------------"
}

editar_proprio_script() {
    if ! command -v nano >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Editor 'nano' não encontrado.${SEM_COR}"
        read -p "Pressione Enter para voltar."
        return 1
    fi

    local -a ITENS=(
        "main|Menu Principal (gestao.sh)"
        "ui|Módulo UI / Setas / Log (modulos/ui.sh)"
        "sistema|Módulo Sistema / ZRAM / Backup / Ficha (modulos/sistema.sh)"
        "energia|Módulo Energia / Bateria (modulos/energia.sh)"
        "ia|Módulo IA Local (modulos/ia.sh)"
        "estudos|Módulo Estudos / Dev / GitHub (modulos/estudos.sh)"
        "jogos|Módulo Jogos (modulos/jogos.sh)"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_editor" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        case "$MENU_ESCOLHA" in
            main)    nano "${SCRIPT_DIR}/gestao.sh" ;;
            ui)      nano "${SCRIPT_DIR}/modulos/ui.sh" ;;
            sistema) nano "${SCRIPT_DIR}/modulos/sistema.sh" ;;
            energia) nano "${SCRIPT_DIR}/modulos/energia.sh" ;;
            ia)      nano "${SCRIPT_DIR}/modulos/ia.sh" ;;
            estudos) nano "${SCRIPT_DIR}/modulos/estudos.sh" ;;
            jogos)   nano "${SCRIPT_DIR}/modulos/jogos.sh" ;;
            voltar|"") return ;;
        esac
    done
}

# --- INTERFACE DE LINHA DE COMANDO (MODO CLI DIRETO) ---
exibir_ajuda_cli() {
    echo -e "${CYAN}Uso:${SEM_COR} $(basename "$0") [comando] [opções]"
    echo ""
    echo -e "${AMARELO}Sem argumentos:${SEM_COR} abre o painel interativo (navegação por setas ↑/↓)."
    echo ""
    echo -e "${AMARELO}Comandos diretos (CLI):${SEM_COR}"
    echo -e "  ${VERDE}status${SEM_COR}                          Mostra telemetria rápida (CPU, RAM, ZRAM, Bateria)"
    echo -e "  ${VERDE}zram${SEM_COR} [2|4|6|8|12|status]        Exibe status ou altera o tamanho do ZRAM (zstd)"
    echo -e "  ${VERDE}bateria${SEM_COR} [tomada|equilibrado|viagem|status]"
    echo -e "                                  Exibe saúde ou aplica limite de carga da bateria"
    echo -e "  ${VERDE}perfil${SEM_COR} [performance|equilibrado|eco|status]"
    echo -e "                                  Exibe ou altera o perfil de energia (powerprofilesctl)"
    echo -e "  ${VERDE}ficha${SEM_COR} [--salvar]                Exibe a ficha técnica para venda (e salva se --salvar)"
    echo -e "  ${VERDE}manutencao${SEM_COR}                      Executa apt update + upgrade + autoremove"
    echo -e "  ${VERDE}limpeza${SEM_COR}                         Executa limpeza profunda (APT/Flatpak/Journalctl/pip)"
    echo -e "  ${VERDE}servicos${SEM_COR} [falhas|erros]         Lista serviços com falha ou erros do boot"
    echo -e "  ${VERDE}rede${SEM_COR} [resumo|portas]            Exibe resumo de rede ou portas em escuta (ss)"
    echo -e "  ${VERDE}backup${SEM_COR}                          Cria backup compactado em backups_emergencia/"
    echo -e "  ${VERDE}log${SEM_COR}                             Exibe últimas ações registradas em logs/gestao.log"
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
        manutencao|update)
            manutencao_sistema --no-prompt
            ;;
        limpeza)
            manutencao_sistema --limpeza
            ;;
        servicos|systemd)
            if [ "${1,,}" = "erros" ]; then
                modulo_servicos_logs --erros
            else
                modulo_servicos_logs --falhas
            fi
            ;;
        rede)
            if [ "${1,,}" = "portas" ]; then
                status_rede --portas
            else
                status_rede --resumo
            fi
            ;;
        backup)
            modulo_backup_sync --local
            ;;
        log|logs)
            if [ -r "$LOG_ARQUIVO" ] && [ -s "$LOG_ARQUIVO" ]; then
                tail -n 30 "$LOG_ARQUIVO"
            else
                echo "Nenhum registro encontrado em ${LOG_ARQUIVO}."
            fi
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

# --- CABEÇALHOS E SUBMENUS POR MÓDULO ---
_cabecalho_principal() {
    echo -e "${AZUL}============================================================"
    echo -e "              PAINEL DE GESTÃO - ZORIN OS                   "
    echo -e "                 Analista: gviegasg                         "
    echo -e "============================================================${SEM_COR}"
    exibir_mini_dashboard
    echo -e "${AZUL}------------------------------------------------------------${SEM_COR}"
    echo -e "${AMARELO}Selecione um módulo:${SEM_COR}"
}

_cabecalho_mod_sistema() {
    echo -e "${CYAN}=== 🖥️  MÓDULO: SISTEMA & HARDWARE ===${SEM_COR}"
    exibir_mini_dashboard
    echo -e "${AZUL}------------------------------------------------------------${SEM_COR}"
}

menu_sistema_hardware() {
    local -a ITENS=(
        "manutencao|🧹 Manutenção, Limpeza Profunda & Disco"
        "saude|🛡️  Saúde do Sistema (CPU, Bateria, RAM)"
        "energia|🔋 Energia e Bateria (Perfil / Limite 80% / Saúde)"
        "zram|💾 Gerenciar Tamanho do ZRAM (Swap)"
        "servicos|🛠️  Serviços e Erros do Sistema (systemd)"
        "rede|🌐 Diagnóstico de Rede, Portas & Velocidade"
        "htop|📊 Monitor de Processos (htop)"
        "backup|📦 Backup & Sync dos Scripts / Dotfiles"
        "ficha|📋 Ficha Técnica para Venda (Resumo Completo)"
        "voltar|⬅️  Voltar aos Módulos"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_mod_sistema" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        case "$MENU_ESCOLHA" in
            manutencao) manutencao_sistema ;;
            saude)      saude_hardware ;;
            energia)    perfil_energia ;;
            zram)       configurar_zram ;;
            servicos)   modulo_servicos_logs ;;
            rede)       status_rede ;;
            htop)       monitor_processos ;;
            backup)     modulo_backup_sync ;;
            ficha)      ficha_tecnica_venda ;;
            voltar|"")  return ;;
        esac
    done
}

_cabecalho_mod_estudos() {
    echo -e "${CYAN}=== 💻 MÓDULO: ESTUDOS & DESENVOLVIMENTO ===${SEM_COR}"
    echo -e "${AZUL}------------------------------------------------------------${SEM_COR}"
}

menu_estudos_dev() {
    local -a ITENS=(
        "projetos|💻 Projetos & Ambiente Dev (Estudos / venv / Git)"
        "ads|🐍 Módulo ADS (Python + SQL)"
        "github|🐙 GitHub CLI (Repositórios e Status)"
        "atalhos|📖 Guia de Atalhos Rápidos"
        "editar|📝 Editar este Menu / Módulos (Nano)"
        "voltar|⬅️  Voltar aos Módulos"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_mod_estudos" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        case "$MENU_ESCOLHA" in
            projetos)  modulo_projetos_dev ;;
            ads)       executar_modulo_ads ;;
            github)    modulo_github_cli ;;
            atalhos)   guia_atalhos ;;
            editar)    editar_proprio_script ;;
            voltar|"") return ;;
        esac
    done
}

_cabecalho_mod_ia() {
    echo -e "${CYAN}=== 🧠 MÓDULO: IA LOCAL & DIAGNÓSTICO ===${SEM_COR}"
    echo -e "${AZUL}------------------------------------------------------------${SEM_COR}"
}

menu_ia_local() {
    local -a ITENS=(
        "ollama|🧠 Chat com LLM Local (Ollama Llama 3.2)"
        "seek|🔧 Seek and Fix (Auto-Diagnóstico e Reparo IA)"
        "voltar|⬅️  Voltar aos Módulos"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_mod_ia" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        case "$MENU_ESCOLHA" in
            ollama)    chat_ollama ;;
            seek)      iniciar_seek_and_fix ;;
            voltar|"") return ;;
        esac
    done
}

_cabecalho_mod_jogos() {
    echo -e "${CYAN}=== 🎮 MÓDULO: JOGOS & TREINAMENTO ===${SEM_COR}"
    echo -e "${AZUL}------------------------------------------------------------${SEM_COR}"
}

menu_jogos() {
    local -a ITENS=(
        "rpg_linux|🎮 RPG: A Fortaleza dos Servidores (Linux)"
        "rpg_dev|🎲 RPG: O Oráculo dos Dados (Python/SQL)"
        "voltar|⬅️  Voltar aos Módulos"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_mod_jogos" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        case "$MENU_ESCOLHA" in
            rpg_linux) jogar_terminal_linux ;;
            rpg_dev)   jogar_arena_dev ;;
            voltar|"") return ;;
        esac
    done
}

# --- LOOP PRINCIPAL DO MENU INTERATIVO (SELEÇÃO DE MÓDULOS POR SETAS) ---
MENU_PRINCIPAL_ITENS=(
    "mod_sistema|🖥️  Sistema & Hardware (Manutenção, Bateria, ZRAM, Rede, Backup, Ficha)"
    "mod_estudos|💻 Estudos & Desenvolvimento (Projetos, ADS, GitHub, Atalhos, Editor)"
    "mod_ia|🧠 IA Local & Diagnóstico (Ollama Llama 3.2, Seek and Fix)"
    "mod_jogos|🎮 Jogos & Treinamento (RPG Linux, Arena Dev Python/SQL)"
    "sair|🚪 Sair"
)

POS_PRINCIPAL=0
while true; do
    selecionar_menu_setas "_cabecalho_principal" MENU_PRINCIPAL_ITENS "$POS_PRINCIPAL"
    POS_PRINCIPAL="$MENU_ULTIMO_IDX"

    case "$MENU_ESCOLHA" in
        mod_sistema) menu_sistema_hardware ;;
        mod_estudos) menu_estudos_dev ;;
        mod_ia)      menu_ia_local ;;
        mod_jogos)   menu_jogos ;;
        sair|"")
            clear
            echo "Encerrando painel..."
            exit 0
            ;;
    esac
done
