#!/bin/bash
# Módulo: Estudos, Projetos/Ambiente Dev (venv/Git) e GitHub CLI

iniciar_ambiente() {
    local DATA PASTA
    DATA=$(date +%Y-%m-%d)
    PASTA="$HOME/Documentos/Estudos/$DATA"
    mkdir -p "$PASTA"
    echo -e "${CYAN}🚀 Abrindo ambiente em: ${PASTA}${SEM_COR}"
    if command -v code >/dev/null 2>&1; then
        code "$PASTA" >/dev/null 2>&1 &
    else
        echo -e "${AMARELO}⚠️  VS Code ('code') não encontrado.${SEM_COR}"
    fi
    if command -v brave-browser >/dev/null 2>&1; then
        brave-browser >/dev/null 2>&1 &
    fi
    sleep 2
}

executar_modulo_ads() {
    if ! command -v python3 >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Comando 'python3' não encontrado.${SEM_COR}"
        read -p "Pressione Enter para voltar."
        return 1
    fi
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

# --- ATALHO DE PROJETOS & AMBIENTE DEV (PYTHON VENV / REPOSITÓRIOS) ---

gerenciar_venv_python() {
    clear
    echo -e "${CYAN}=== 🐍 GERENCIADOR DE AMBIENTES VIRTUAIS (venv) ===${SEM_COR}"
    echo -e "${AMARELO}Ambientes virtuais encontrados em ~/.scripts e ~/Documentos/Estudos:${SEM_COR}"
    local ENCONTRADOS
    ENCONTRADOS=$(find "$HOME/.scripts" "$HOME/Documentos/Estudos" -maxdepth 4 -type f -path '*/bin/activate' 2>/dev/null)
    if [ -n "$ENCONTRADOS" ]; then
        while IFS= read -r ACT; do
            local VDIR
            VDIR=$(dirname "$(dirname "$ACT")")
            echo -e "   ${VERDE}•${SEM_COR} ${VDIR}"
            echo -e "     Ativar: ${CYAN}source \"${ACT}\"${SEM_COR}"
        done <<< "$ENCONTRADOS"
    else
        echo -e "   ${AMARELO}Nenhum venv encontrado ainda.${SEM_COR}"
    fi
    echo ""
    read -p "Deseja criar um novo ambiente virtual em ~/.scripts/projeto_ads/.venv? [s/N]: " CRIAR_VENV
    if [ "$CRIAR_VENV" = "s" ] || [ "$CRIAR_VENV" = "S" ]; then
        if ! command -v python3 >/dev/null 2>&1; then
            echo -e "${VERMELHO}❌ python3 não encontrado.${SEM_COR}"
            return 1
        fi
        local DEST_VENV="$HOME/.scripts/projeto_ads/.venv"
        echo -e "${CYAN}⚙️  Criando ${DEST_VENV}...${SEM_COR}"
        if python3 -m venv "$DEST_VENV"; then
            echo -e "${VERDE}✅ Ambiente virtual criado com sucesso!${SEM_COR}"
            echo -e "   Para ativar no terminal: ${CYAN}source \"${DEST_VENV}/bin/activate\"${SEM_COR}"
        else
            echo -e "${VERMELHO}❌ Falha ao criar venv. Talvez seja necessário: sudo apt install python3-venv${SEM_COR}"
        fi
    fi
}

abrir_repositorio_recente() {
    local -a REPO_ITENS=()
    local R_GIT R_DIR
    while IFS= read -r R_GIT; do
        [ -z "$R_GIT" ] && continue
        R_DIR=$(dirname "$R_GIT")
        REPO_ITENS+=("${R_DIR}|📁 ${R_DIR}")
    done < <(find "$HOME/.scripts" "$HOME/Documentos" "$HOME/Projetos" -maxdepth 3 -name ".git" -type d 2>/dev/null | sort -u)

    if [ "${#REPO_ITENS[@]}" -eq 0 ]; then
        clear
        echo -e "${AMARELO}Nenhum repositório Git encontrado em ~/.scripts, ~/Documentos ou ~/Projetos.${SEM_COR}"
        return 0
    fi
    REPO_ITENS+=("voltar|⬅️  Voltar")

    _cabecalho_repos() {
        echo -e "${CYAN}=== 📂 ABRIR REPOSITÓRIO GIT NO VS CODE ===${SEM_COR}"
        echo -e "------------------------------------------------------------"
    }

    selecionar_menu_setas "_cabecalho_repos" REPO_ITENS 0
    if [ "$MENU_ESCOLHA" != "voltar" ] && [ -n "$MENU_ESCOLHA" ]; then
        clear
        if command -v code >/dev/null 2>&1; then
            echo -e "${VERDE}🚀 Abrindo ${MENU_ESCOLHA} no VS Code...${SEM_COR}"
            code "$MENU_ESCOLHA" >/dev/null 2>&1 &
            sleep 1
        else
            echo -e "${AMARELO}VS Code não encontrado. Caminho do repositório: ${MENU_ESCOLHA}${SEM_COR}"
        fi
    fi
}

_cabecalho_dev() {
    echo -e "${CYAN}=== 💻 ATALHO DE PROJETOS & AMBIENTE DEV ===${SEM_COR}"
    echo -e "${AMARELO}Pasta de Estudos do Dia:${SEM_COR} ~/Documentos/Estudos/$(date +%Y-%m-%d)"
    echo -e "------------------------------------------------------------"
}

modulo_projetos_dev() {
    local -a ITENS=(
        "estudos|🚀 Iniciar Ambiente Diário (VS Code + Brave)"
        "ads_code|📂 Abrir Projeto ADS no VS Code (~/.scripts/projeto_ads)"
        "ads_run|🐍 Executar Módulo ADS (main.py)"
        "venv|🧪 Gerenciar Ambientes Virtuais Python (venv)"
        "repos|📁 Abrir Repositórios Git Recentes no VS Code"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_dev" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        clear
        case "$MENU_ESCOLHA" in
            estudos)
                iniciar_ambiente
                continue
                ;;
            ads_code)
                if command -v code >/dev/null 2>&1; then
                    echo -e "${VERDE}🚀 Abrindo ~/.scripts/projeto_ads no VS Code...${SEM_COR}"
                    code "$HOME/.scripts/projeto_ads" >/dev/null 2>&1 &
                    sleep 1
                else
                    echo -e "${VERMELHO}❌ VS Code ('code') não encontrado.${SEM_COR}"
                fi
                ;;
            ads_run)
                executar_modulo_ads
                continue
                ;;
            venv)
                gerenciar_venv_python
                ;;
            repos)
                abrir_repositorio_recente
                ;;
            voltar|"") return ;;
        esac
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}

# --- CENTRAL GITHUB CLI ---

_cabecalho_github() {
    echo -e "${CYAN}=== 🐙 CENTRAL GITHUB CLI (gh) ===${SEM_COR}"
    echo -e "------------------------------------------------------------"
}

modulo_github_cli() {
    if ! command -v gh >/dev/null 2>&1; then
        clear
        echo -e "${VERMELHO}❌ GitHub CLI ('gh') não está instalado.${SEM_COR}"
        read -p "Pressione Enter para voltar ao painel."
        return 1
    fi

    local -a ITENS=(
        "status|Status da Conta (gh auth status)"
        "repos|Listar Meus Repositórios (gh repo list)"
        "criar|Criar Novo Repositório Remoto"
        "issues|Visualizar Issues / Tarefas Abertas"
        "voltar|⬅️  Voltar ao Menu Principal"
    )
    local POS=0

    while true; do
        selecionar_menu_setas "_cabecalho_github" ITENS "$POS"
        POS="$MENU_ULTIMO_IDX"
        clear
        case "$MENU_ESCOLHA" in
            status) gh auth status ;;
            repos)  gh repo list --limit 10 ;;
            criar)
                read -p "Nome do novo repositório: " NOME_REPO
                read -p "Público ou Privado? (public/private): " TIPO_REPO
                if [ -n "$NOME_REPO" ] && [ -n "$TIPO_REPO" ]; then
                    gh repo create "$NOME_REPO" --"$TIPO_REPO" --confirm
                fi
                ;;
            issues) gh issue list ;;
            voltar|"") return ;;
        esac
        echo ""
        read -p "Pressione Enter para continuar..."
    done
}
