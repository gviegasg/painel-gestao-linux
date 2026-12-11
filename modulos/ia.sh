#!/bin/bash
# Módulo: Inteligência Artificial Local (Ollama e Seek and Fix)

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
    if ! command -v python3 >/dev/null 2>&1; then
        echo -e "${VERMELHO}❌ Comando 'python3' não encontrado.${SEM_COR}"
        read -p "Pressione Enter para voltar ao menu."
        return 1
    fi
    python3 ~/.scripts/projeto_ads/seek_and_fix.py
    read -p "Pressione Enter para voltar ao menu."
}
