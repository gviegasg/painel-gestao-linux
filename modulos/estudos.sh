#!/bin/bash
# Módulo: Estudos, Desenvolvimento e GitHub CLI

iniciar_ambiente() {
    local DATA PASTA
    DATA=$(date +%Y-%m-%d)
    PASTA="$HOME/Documentos/Estudos/$DATA"
    mkdir -p "$PASTA"
    echo "🚀 Abrindo ambiente em: $PASTA"
    code "$PASTA" & brave-browser &
    sleep 2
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
